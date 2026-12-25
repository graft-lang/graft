///|
extern "js" fn js_make_mock_lsp_client() -> RawLspClient =
  #| () => ({
  #|   sendRequest: async (method, params) => {
  #|     if (params == null || typeof params !== "object" || Object.getPrototypeOf(params) !== Object.prototype) {
  #|       throw new Error("expected plain JS object params, got " + typeof params);
  #|     }
  #|     if (method === "graft/viewGeneratedMbt") {
  #|       return {
  #|         scope: params.scope || "file",
  #|         style: params.style || "pretty",
  #|         itemName: "mock_fn",
  #|         mappingCount: 1,
  #|         synthesizedCount: 0,
  #|         infoNotes: ["uri=" + params.uri],
  #|         code: "pub fn mock_fn() -> Int { 42 }",
  #|       };
  #|     }
  #|     if (method === "graft/viewSyntaxTree") {
  #|       return { kind: "Root", errorCount: 0, tree: "Root@0..3(" + params.uri + ")\n" };
  #|     }
  #|     return null;
  #|   },
  #|   stop: () => Promise.resolve(),
  #| })

///|
extern "js" fn js_verify_plain_server_and_client_options(
  server_opts : @ffi_js.JsVal,
  client_opts : @ffi_js.JsVal,
) -> Bool =
  #| (s, c) => {
  #|   return (
  #|     Object.getPrototypeOf(s) === Object.prototype &&
  #|     s.command === "/bin/graft" &&
  #|     Array.isArray(s.args) && s.args.length === 1 && s.args[0] === "lsp" &&
  #|     s.transport === 0 &&
  #|     Object.getPrototypeOf(c) === Object.prototype &&
  #|     Array.isArray(c.documentSelector) &&
  #|     c.documentSelector[0].scheme === "file" &&
  #|     c.documentSelector[0].language === "gmbt" &&
  #|     c.initializationOptions.emitStyle === "compact" &&
  #|     c.synchronize.configurationSection === "graft" &&
  #|     typeof c.middleware.executeCommand === "function"
  #|   );
  #| }

///|
extern "js" fn js_invoke_middleware(
  middleware : @ffi_js.JsVal,
  command : String,
  arg : @ffi_js.JsVal,
) -> @js_async.Promise[String] =
  #| async (mw, cmd, arg) => {
  #|   let nextCalled = false;
  #|   await mw.executeCommand(cmd, [arg], async () => {
  #|     nextCalled = true;
  #|     return "forwarded";
  #|   });
  #|   return nextCalled ? "forwarded" : "handled";
  #| }

///|
extern "js" fn js_resolve_bool(v : Bool) -> @js_async.Promise[Bool] =
  #| (v) => Promise.resolve(v)

///|
extern "js" fn js_is_thenable(p : @js_async.Promise[Unit]) -> Bool =
  #| (p) => p != null && typeof p.then === "function"

///|
async test "LspClient zero-JSON send_request marshals plain JS objects end-to-end under Node.js" {
  let client : LspClient = { raw: js_make_mock_lsp_client(), }
  let params = build_file_mbt_params("file:///repo/app.gmbt", style="compact")
  let res = client.send_request("graft/viewGeneratedMbt", params)
  assert_eq(
    render_mbt_preview(decode_mbt_preview(res)),
    "// Graft generated .mbt (file: mock_fn; style=compact; mappings=1, synthesized=0)\n// Info: uri=file:///repo/app.gmbt\n\npub fn mock_fn() -> Int { 42 }\n",
  )

  let cst_params = @wire.build_uri_request("file:///repo/app.gmbt")
  let cst_res = client.send_request("graft/viewSyntaxTree", cst_params)
  assert_eq(cst_res.get_prop("kind").as_string(), Some("Root"))
  assert_eq(cst_res.get_prop("errorCount").as_i32(), Some(0))
  assert_eq(
    cst_res.get_prop("tree").as_string(),
    Some("Root@0..3(file:///repo/app.gmbt)\n"),
  )

  // Null LSP response safely normalizes to empty preview without crashing.
  let null_res = client.send_request("graft/unknown", params)
  assert_true(null_res.is_null())
  assert_eq(
    render_mbt_preview(decode_mbt_preview(null_res)),
    "// Graft generated .mbt (file; style=pretty; mappings=0, synthesized=0)\n// (no generated .mbt output for this range)\n",
  )

  // stop_promise and deactivate return real JS Promises (Thenable<void>).
  let stop_p = client.stop_promise()
  assert_true(js_is_thenable(stop_p))
  @js_async.Promise::wait(stop_p)
  let deact_p = deactivate()
  assert_true(js_is_thenable(deact_p))
  @js_async.Promise::wait(deact_p)
}

///|
async test "wire ServerOptions/ClientOptions and executeCommand middleware run zero-JSON under Node.js" {
  let handled_uris : Array[String] = []
  let mw = js_make_execute_command_middleware(
    fn(cmd, arg) {
      if cmd == "graft.viewGeneratedMbt" {
        match normalize_command_arg(arg, GeneratedMbt) {
          Some(hit) => {
            handled_uris.push(hit.0)
            js_resolve_bool(true)
          }
          None => js_resolve_bool(false)
        }
      } else {
        js_resolve_bool(false)
      }
    },
    fn(_err) { () },
  )
  let server_opts = @wire.build_server_options(
    "/bin/graft",
    @ffi_js.JsVal::from_i32(0),
  )
  let client_opts = @wire.build_client_options(
    "compact",
    @ffi_js.JsVal::new_object(),
    mw,
  )
  assert_true(
    js_verify_plain_server_and_client_options(server_opts, client_opts),
  )

  // Matching command with direct JsVal object arg is handled without JSON roundtrip.
  let arg_obj = @wire.build_file_mbt_request("file:///ws/a.gmbt", "pretty")
  let r1 = @js_async.Promise::wait(
    js_invoke_middleware(mw, "graft.viewGeneratedMbt", arg_obj),
  )
  assert_eq(r1, "handled")
  assert_eq(handled_uris, ["file:///ws/a.gmbt"])

  // Non-matching command forwards directly to next().
  let r2 = @js_async.Promise::wait(
    js_invoke_middleware(mw, "other.command", arg_obj),
  )
  assert_eq(r2, "forwarded")
}

///|
extern "js" fn js_reject_bool(msg : String) -> @js_async.Promise[Bool] =
  #| (msg) => Promise.reject(new Error(msg))

///|
async test "executeCommand middleware routes rejections to on_execute_command_error only" {
  let cmd_errors : Array[String] = []
  let mw = js_make_execute_command_middleware(
    fn(_cmd, _arg) { js_reject_bool("boom") },
    fn(err) { cmd_errors.push(err) },
  )
  let arg_obj = @wire.build_file_mbt_request("file:///ws/err.gmbt", "pretty")
  let outcome = @js_async.Promise::wait(
    js_invoke_middleware(mw, "graft.viewGeneratedMbt", arg_obj),
  )
  assert_eq(outcome, "handled")
  assert_eq(cmd_errors, ["boom"])
}
