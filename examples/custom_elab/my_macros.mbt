///|
/// Compiles pure MoonBit `#graft.term_elab` plugins into immutable `graft/vm`
/// `ModuleSnapshot`s and returns a unified `@elab.MacroExpander`.
///
/// Handles:
/// - `@http.route$"/users/\{id}/posts/\{slug}"` — bidirectional route builder using `TermCtx::elab_expr` -> `ExprId`
/// - `@units.dur!(5, "s")` — compile-time constant duration folded to `Int64` milliseconds
pub fn build_my_vm_expander() -> @elab.MacroExpander raise @vm.VmError {
  let shared_abi =
    #|pub(all) enum SpanOrigin {
    #|  Empty
    #|  File(Int)
    #|  VirtualPart(site_id~ : Int, part_idx~ : Int)
    #|}
    #|
    #|pub(all) struct Span {
    #|  origin : SpanOrigin
    #|  start : Int
    #|  end : Int
    #|}
    #|
    #|pub(all) struct ScopeId {
    #|  raw : Int
    #|}
    #|
    #|pub(all) struct Ident {
    #|  name : String
    #|  pkg : String?
    #|  scope : ScopeId
    #|  span : Span
    #|}
    #|
    #|pub(all) enum DiagSeverity {
    #|  Error
    #|  Warning
    #|  Info
    #|  Hint
    #|}
    #|
    #|pub(all) enum SuggestionApplicability {
    #|  MachineApplicable
    #|  MaybeIncorrect
    #|  HasPlaceholders
    #|}
    #|
    #|pub(all) struct Suggestion {
    #|  message : String
    #|  replacement : String
    #|  span : Span
    #|  applicability : SuggestionApplicability
    #|}
    #|
    #|pub(all) struct Diag {
    #|  severity : DiagSeverity
    #|  message : String
    #|  span : Span
    #|  notes : Array[String]
    #|  suggestions : Array[Suggestion]
    #|}
    #|
    #|pub(all) suberror ElabFail {
    #|  Failed(Diag)
    #|}
    #|
    #|pub(all) enum Lit {
    #|  StrLit(String)
    #|  IntLit(Int)
    #|  Int64Lit(Int64)
    #|}
    #|
    #|pub(all) enum QuoteNode {
    #|  Tokens(String)
    #|  Ident(Ident)
    #|  SpliceExpr(ExprId)
    #|  Lit(Lit)
    #|}
    #|
    #|pub(all) struct Quote {
    #|  nodes : Array[QuoteNode]
    #|}
    #|
    #|pub(all) enum TermOut {
    #|  Expr(ExprId)
    #|  Quoted(quote~ : Quote, ty~ : Ty?, detail~ : String, embedded_language~ : String?)
    #|}
    #|
    #|fn fail_diag(message : String, span : Span) -> ElabFail {
    #|  ElabFail::Failed({ severity: Error, message, span, notes: [], suggestions: [] })
    #|}
    #|
  let http_body =
    #|#graft.term_elab("route")
    #|pub fn macro_route(ctx, site) raise ElabFail {
    #|  match site {
    #|    Tag(parts~, splices~, span~, ..) => {
    #|      if parts.is_empty() || !parts[0].text.has_prefix("/") {
    #|        raise fail_diag("@http.route must start with '/'", span)
    #|      }
    #|      let pattern = StringBuilder()
    #|      let seen_names : Array[String] = []
    #|      let nodes : Array[QuoteNode] = []
    #|      match (ctx.expected_ty_fn)() {
    #|        Some(Named(tr, _)) =>
    #|          if !tr.name.is_empty() {
    #|            let pkg_opt : String? = if tr.pkg.is_empty() { None } else { Some(tr.pkg) }
    #|            nodes.push(
    #|              Ident({
    #|                name: tr.name,
    #|                pkg: pkg_opt,
    #|                scope: { raw: 0 },
    #|                span: { origin: Empty, start: 0, end: 0 },
    #|              }),
    #|            )
    #|            nodes.push(Tokens("::"))
    #|          }
    #|        _ => ()
    #|      }
    #|      let param_nodes : Array[Array[QuoteNode]] = []
    #|      for i = 0; i < parts.length(); i = i + 1 {
    #|        pattern.write_string(parts[i].text)
    #|        if i < splices.length() {
    #|          let sp = splices[i]
    #|          let raw_name = sp.raw.trim().to_owned()
    #|          let pname = if !raw_name.is_empty() && !raw_name.contains(" ") {
    #|            raw_name
    #|          } else {
    #|            "p" + i.to_string()
    #|          }
    #|          if seen_names.contains(pname) {
    #|            raise fail_diag("duplicate route parameter '" + pname + "' in @http.route", sp.span)
    #|          }
    #|          seen_names.push(pname)
    #|          pattern.write_string(":" + pname)
    #|          let el = (ctx.elab_expr_fn)(sp, None)
    #|          let pn : Array[QuoteNode] = []
    #|          match el.ty {
    #|            Prim(String) => pn.push(SpliceExpr(el.id))
    #|            _ => {
    #|              pn.push(Tokens("("))
    #|              pn.push(SpliceExpr(el.id))
    #|              pn.push(Tokens(").to_string()"))
    #|            }
    #|          }
    #|          param_nodes.push(pn)
    #|        }
    #|      }
    #|      nodes.push(Tokens("{ pattern: "))
    #|      nodes.push(Lit(StrLit(pattern.to_string())))
    #|      nodes.push(Tokens(", params: ["))
    #|      for i = 0; i < param_nodes.length(); i = i + 1 {
    #|        if i > 0 {
    #|          nodes.push(Tokens(", "))
    #|        }
    #|        for n in param_nodes[i] {
    #|          nodes.push(n)
    #|        }
    #|      }
    #|      nodes.push(Tokens("], }"))
    #|      Quoted(quote={ nodes, }, ty=(ctx.expected_ty_fn)(), detail="", embedded_language=None)
    #|    }
    #|    _ => raise fail_diag("@http.route expects tagged string", { origin: Empty, start: 0, end: 0 })
    #|  }
    #|}
    #|
  let http_src = shared_abi + http_body
  let units_body =
    #|fn parse_int_digits(s : String) -> Int64? {
    #|  let t = s.trim().to_owned()
    #|  if t.is_empty() {
    #|    return None
    #|  }
    #|  let mut n = 0L
    #|  for i = 0; i < t.length(); i = i + 1 {
    #|    let c = t.code_unit_at(i).to_int()
    #|    if c >= 48 && c <= 57 {
    #|      n = n * 10L + (c - 48).to_int64()
    #|    } else if c != 95 {
    #|      return None
    #|    }
    #|  }
    #|  Some(n)
    #|}
    #|
    #|fn strip_quotes(s : String) -> String? {
    #|  let t = s.trim().to_owned()
    #|  if t.length() >= 2 && t.code_unit_at(0) == 34 && t.code_unit_at(t.length() - 1) == 34 {
    #|    Some(t.clamped_view(start=1, end=t.length() - 1).to_owned())
    #|  } else {
    #|    None
    #|  }
    #|}
    #|
    #|#graft.term_elab("dur")
    #|pub fn macro_dur(_ctx, site) raise ElabFail {
    #|  match site {
    #|    Expr(args~, span~, ..) => {
    #|      if args.length() != 2 {
    #|        raise fail_diag("@units.dur! expects (int_lit, unit_lit)", span)
    #|      }
    #|      let n = match parse_int_digits(args[0].raw) {
    #|        Some(v) => v
    #|        None => raise fail_diag("@units.dur! first argument must be a compile-time integer literal", args[0].span)
    #|      }
    #|      let unit = match strip_quotes(args[1].raw) {
    #|        Some(u) => u
    #|        None => raise fail_diag("@units.dur! second argument must be a string literal unit (ms, s, m, h)", args[1].span)
    #|      }
    #|      let mult = if unit == "ms" {
    #|        1L
    #|      } else if unit == "s" {
    #|        1000L
    #|      } else if unit == "m" {
    #|        60000L
    #|      } else if unit == "h" {
    #|        3600000L
    #|      } else {
    #|        raise fail_diag("unknown duration unit '" + unit + "' in @units.dur! (expected ms, s, m, h)", args[1].span)
    #|      }
    #|      let total = n * mult
    #|      Quoted(quote={ nodes: [Lit(Int64Lit(total))] }, ty=None, detail="", embedded_language=None)
    #|    }
    #|    _ => raise fail_diag("@units.dur! expects expression call", { origin: Empty, start: 0, end: 0 })
    #|  }
    #|}
    #|
  let units_src = shared_abi + units_body
  let http_mod = @vm.compile_single(http_src, path="http_plugin.mbt")
  let units_mod = @vm.compile_single(units_src, path="units_plugin.mbt")
  @elab.MacroExpander::from_vm_snapshots(
    Map([
      ("http", @vm.ModuleSnapshot::build(http_mod)),
      ("units", @vm.ModuleSnapshot::build(units_mod)),
    ]),
  )
}
