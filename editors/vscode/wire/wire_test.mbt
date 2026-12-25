///|
test "wire: ServerOptions and ClientOptions marshal directly to plain JS objects" {
  let transport = @ffi_js.JsVal::from_i32(0)
  let server_opts = @wire.build_server_options(
    "/usr/local/bin/graft",
    transport,
  )
  assert_true(server_opts.is_object())
  assert_eq(
    server_opts.get_prop("command").as_string(),
    Some("/usr/local/bin/graft"),
  )
  let args = server_opts.get_prop("args")
  assert_true(args.is_array())
  assert_eq(args.array_len(), 1)
  assert_eq(args.array_get(0).as_string(), Some("lsp"))
  assert_eq(server_opts.get_prop("transport").as_i32(), Some(0))

  let watcher = @ffi_js.JsVal::new_object()
  watcher.set_prop("marker", @ffi_js.JsVal::from_string("watcher"))
  let middleware = @ffi_js.JsVal::new_object()
  middleware.set_prop("kind", @ffi_js.JsVal::from_string("exec"))
  let client_opts = @wire.build_client_options("compact", watcher, middleware)
  assert_true(client_opts.is_object())

  let selectors = client_opts.get_prop("documentSelector")
  assert_true(selectors.is_array())
  assert_eq(selectors.array_len(), 2)
  let sel0 = selectors.array_get(0)
  assert_eq(sel0.get_prop("scheme").as_string(), Some("file"))
  assert_eq(sel0.get_prop("language").as_string(), Some("gmbt"))
  let sel1 = selectors.array_get(1)
  assert_eq(sel1.get_prop("scheme").as_string(), Some("untitled"))
  assert_eq(sel1.get_prop("language").as_string(), Some("gmbt"))

  let init_opts = client_opts.get_prop("initializationOptions")
  assert_eq(init_opts.get_prop("emitStyle").as_string(), Some("compact"))

  let sync = client_opts.get_prop("synchronize")
  assert_eq(sync.get_prop("configurationSection").as_string(), Some("graft"))
  assert_true(sync.get_prop("fileEvents").strict_eq(watcher))
  assert_true(client_opts.get_prop("middleware").strict_eq(middleware))
}

///|
test "wire: LspPosition and LspRange roundtrip without JSON" {
  let range : @wire.LspRange = {
    start: { line: 4, character: 2, },
    end: { line: 9, character: 15, },
  }
  let js_range = @ffi_js.JsCodec::to_js(range)
  assert_eq(js_range.get_prop("start").get_prop("line").as_i32(), Some(4))
  assert_eq(js_range.get_prop("end").get_prop("character").as_i32(), Some(15))
  let decoded = @wire.decode_lsp_range(js_range)
  assert_eq(decoded, range)

  // Nullish input raises FfiError::NullPointer
  let got_null = try {
    ignore(@wire.decode_lsp_range(@ffi_js.JsVal::null()))
    false
  } catch {
    @ffi.NullPointer(_) => true
    _ => false
  }
  assert_true(got_null)

  // Type mismatch raises FfiError::TypeMismatch
  let bad = @ffi_js.JsVal::new_object()
  bad.set_prop("start", @ffi_js.JsVal::from_string("bad"))
  bad.set_prop("end", @ffi_js.JsVal::new_object())
  let got_mismatch = try {
    ignore(@wire.decode_lsp_range(bad))
    false
  } catch {
    @ffi.TypeMismatch(_) => true
    _ => false
  }
  assert_true(got_mismatch)
}

///|
test "wire: custom LSP request builders produce exact JS shapes" {
  let item = @wire.build_item_mbt_request("file:///a.gmbt", "pretty", 3, 4)
  assert_eq(
    item.to_json(),
    "{\"uri\":\"file:///a.gmbt\",\"style\":\"pretty\",\"scope\":\"item\",\"position\":{\"line\":3,\"character\":4}}",
  )
  let sel = @wire.build_selection_mbt_request(
    "file:///a.gmbt",
    "compact",
    3,
    4,
    5,
    1,
  )
  assert_eq(
    sel.to_json(),
    "{\"uri\":\"file:///a.gmbt\",\"style\":\"compact\",\"scope\":\"auto\",\"range\":{\"start\":{\"line\":3,\"character\":4},\"end\":{\"line\":5,\"character\":1}}}",
  )
  let file_req = @wire.build_file_mbt_request("file:///a.gmbt", "pretty")
  assert_eq(
    file_req.to_json(),
    "{\"uri\":\"file:///a.gmbt\",\"scope\":\"file\",\"style\":\"pretty\"}",
  )
  let auto_req = @wire.build_auto_mbt_request("file:///a.gmbt")
  assert_eq(
    auto_req.to_json(),
    "{\"uri\":\"file:///a.gmbt\",\"scope\":\"auto\"}",
  )
  let cst_range = @wire.build_syntax_tree_range_request(
    "file:///a.gmbt",
    1,
    0,
    2,
    0,
  )
  assert_eq(
    cst_range.to_json(),
    "{\"uri\":\"file:///a.gmbt\",\"range\":{\"start\":{\"line\":1,\"character\":0},\"end\":{\"line\":2,\"character\":0}}}",
  )
  let uri_only = @wire.build_uri_request("file:///a.gmbt")
  assert_eq(uri_only.to_json(), "{\"uri\":\"file:///a.gmbt\"}")
}
