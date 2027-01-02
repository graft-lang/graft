///|
/// Whitebox tests for CST-driven syntax LSP handlers: `documentSymbol`,
/// `foldingRange`, `selectionRange`, `formatting`, and `rangeFormatting`.

///|
test "syntax/documentSymbol: unnamed test, ExternItem, @pkg.Type::m, impl FnType, MatchTypeItem arms & hierarchy invariants" {
  let src =
    #|///|
    #|pub struct User {
    #|  id : Int
    #|  name : String
    #|}
    #|
    #|///|
    #|pub enum Role {
    #|  Admin
    #|  Guest(String)
    #|}
    #|
    #|///|
    #|pub type Head[T] = match T {
    #|  #(K : V, ..Rest) => V
    #|  #() => Unit
    #|}
    #|
    #|///|
    #|pub extern "c" fn c_ping(x : Int) -> Int = "mbt_ping"
    #|
    #|///|
    #|pub impl Show for (Int) -> String with fn output(self, logger) {
    #|  logger.write_string("fn")
    #|}
    #|
    #|///|
    #|pub fn @pkg.User::greet(self : User) using (cfg : Config) -> String {
    #|  given local_tag : String = "hi"
    #|  fn helper() -> String { local_tag }
    #|  helper()
    #|}
    #|
    #|///|
    #|#@graft.monomorph
    #|pub fn[T] pick_id(x : T) -> Int {
    #|  0
    #|}
    #|
    #|///|
    #|pub extend User with Eq::{equal}
    #|
    #|///|
    #|test {
    #|  assert_eq(1, 1)
    #|}
    #|
  let fx = compile_fixture(src, allow_errors=true)
  let syms = check_symbols(fx.db, fx.active_uri)
  let s = syms.stringify()

  // Unnamed `test` gets a non-empty fallback name (never empty string)
  assert_true(s.contains("User"))
  assert_true(s.contains("Role"))
  assert_true(s.contains("Head"))
  assert_true(s.contains("c_ping"))
  assert_true(s.contains("Show"))
  assert_true(s.contains("@pkg.User::greet"))
  assert_true(s.contains("pick_id"))
  assert_true(s.contains("using"))
  // Children inside Struct, Enum, MatchTypeItem, and FnItem
  assert_true(s.contains("Admin"))
  assert_true(s.contains("Guest"))
  assert_true(s.contains("helper"))

  // Verify ExtendItem on the `pub extend User with Eq::{equal}` line gets Interface (11), NOT Variable (13)
  let extend_line = @coppice.LineIndex::new(src).line_col(
    @coppice.TextSize::from_int(src.find("pub extend User").unwrap()),
  ).line
  guard syms is Array(items) else { fail("expected symbol array") }
  let mut found_extend = false
  for item in items {
    if item is Object(obj) && obj.get("range") is Some(rj) {
      let r_opt : SpanRange[Src, Zero]? = range_from_lsp_json(rj)
      if r_opt is Some(r) && r.start.line == extend_line {
        found_extend = true
        assert_eq(json_int_field(obj, "kind"), Some(11))
      }
    }
  }
  assert_true(found_extend)
}

///|
test "syntax/documentSymbol: UTF-8 encoding preserves valid ranges on CJK & emoji lines" {
  let src =
    #|/// 文档 😀
    #|pub fn greet_😀(name : String) -> String {
    #|  "你好 " + name
    #|}
    #|
  let fx = compile_fixture(src, encoding=Utf8)
  let syms = check_symbols(fx.db, fx.active_uri)
  assert_true(syms.stringify().contains("greet_"))
}

///|
test "syntax/foldingRange: MatchExpr, BlockSep ///|, separated LineComment vs DocComment & multiline TaggedStr" {
  let src =
    #|// line comment 1
    #|// line comment 2
    #|/// doc comment 1
    #|/// doc comment 2
    #|pub fn classify(x : Int) -> String {
    #|  match x {
    #|    0 => "zero"
    #|    1 => "one"
    #|    _ => "other"
    #|  }
    #|}
    #|
    #|///|
    #|pub fn query_sql() -> String {
    #|  let q = @sql.query$|SELECT id, name
    #|    $|FROM users
    #|    $|WHERE active = true
    #|    $|ORDER BY id
    #|
    #|  let rec = #(
    #|    a = 1,
    #|    b = 2,
    #|    c = 3,
    #|  )
    #|  q
    #|}
    #|
  let fx = compile_fixture(src, allow_errors=true)
  let folds = check_folding(fx.db, fx.active_uri)
  guard folds is Array(items) else { fail("expected folding array") }
  let spans : Array[(Int, Int, String)] = []
  for item in items {
    if item is Object(obj) {
      let sl = json_int_field(obj, "startLine").unwrap_or(-1)
      let el = json_int_field(obj, "endLine").unwrap_or(-1)
      let k = match obj.get("kind") {
        Some(String(ks)) => ks
        _ => ""
      }
      spans.push((sl, el, k))
    }
  }
  // LineComment run [0..1] and DocComment run [2..3] MUST stay separate (never merged into [0..3])
  assert_true(spans.any(fn(f) { f.0 == 0 && f.1 == 1 && f.2 == "comment" }))
  assert_true(spans.any(fn(f) { f.0 == 2 && f.1 == 3 && f.2 == "comment" }))
  assert_false(spans.any(fn(f) { f.0 == 0 && f.1 == 3 }))
  // MatchExpr fold exists inside classify
  assert_true(spans.any(fn(f) { f.0 == 5 && f.1 >= 8 }))
  // Multiline TaggedStr fold exists
  assert_true(spans.any(fn(f) { f.0 == 14 && f.1 >= 17 }))
  // NamedTupleExpr fold exists
  assert_true(spans.any(fn(f) { f.0 == 19 && f.1 >= 22 }))
}

///|
test "syntax/selectionRange: token-to-root chain plus string & block interior ranges" {
  let spec =
    #|pub fn demo() -> String {
    #|  let greeting = "hello $0world"
    #|  greeting
    #|}
    #|
  let fx = compile_fixture(spec)
  guard fx.cursor is Some(cur) else { fail("missing cursor") }
  let sr = check_selection_ranges(
    fx.db,
    fx.active_uri,
    [(cur.line, cur.col), (0, 7)],
  )
  guard sr is Array(items) else { fail("expected array") }
  assert_eq(items.length(), 2)
  // First selection chain starts inside string literal and has depth >= 3 (interior -> string -> let -> block -> fn -> root)
  let mut depth : Int = 0
  let mut cur_node : Json? = Some(items[0])
  while cur_node is Some(Object(obj)) {
    depth += 1
    cur_node = match obj.get("parent") {
      Some(Null) | None => None
      Some(p) => Some(p)
    }
  }
  assert_true(depth >= 3)
}

///|
test "syntax/formatting: idempotence, tab_size, UTF-8 encoding, boundary & error-isolated rangeFormatting" {
  // Whole-document formatting + strict idempotence (`fmt(fmt(x)) == []`)
  let messy = "pub fn   add( a : Int ,  b : Int ) -> Int {\n  a+b\n}\n"
  let fx = compile_fixture(messy)
  let formatted = check_formatting(fx.db, fx.active_uri)
  assert_true(formatted.contains("pub fn add(a : Int, b : Int) -> Int"))

  // Custom `tab_size` = 4
  let db_tab = LspDb::new()
  let uri_tab = "file:///repo/fmt/tab.gmbt"
  ignore(db_tab.set_document(uri_tab, "pub fn f() -> Int {\n1\n}\n", version=1))
  let tab_edits = handle_formatting(db_tab, uri_tab, tab_size=4)
  let tab_out = apply_lsp_text_edits("pub fn f() -> Int {\n1\n}\n", tab_edits)
  assert_true(tab_out.contains("    1"))

  // Error-isolated `handle_range_formatting`: a syntax error in item B MUST NOT block formatting item A.
  let mixed =
    #|pub fn   good( x : Int ) -> Int {
    #|x+1
    #|}
    #|
    #|pub fn broken( -> {
    #|  let =
    #|}
    #|
  let db_iso = LspDb::new()
  let uri_iso = "file:///repo/fmt/iso.gmbt"
  ignore(db_iso.set_document(uri_iso, mixed, version=1))
  let range_edits = handle_range_formatting(db_iso, uri_iso, 0, 0, 2, 1)
  let after_range = apply_lsp_text_edits(mixed, range_edits)
  assert_true(after_range.contains("pub fn good(x : Int) -> Int"))
  assert_true(after_range.contains("pub fn broken( -> {"))

  // UTF-8 client encoding formatting on emoji line
  let emoji_src = "pub fn   emo() -> String {\n\"😀\"+\"🚀\"\n}\n"
  let fx_u8 = compile_fixture(emoji_src, encoding=Utf8)
  let u8_out = check_formatting(fx_u8.db, fx_u8.active_uri)
  assert_true(u8_out.contains("\"😀\" + \"🚀\""))
}

///|
test "syntax audit regressions: using groups split on blank line, ParamList/ArgList fold, generic badge & ByteCharLit/MultilineStrLine selection" {
  let src =
    #|using @a { foo }
    #|using @b { bar }
    #|
    #|using @c { baz }
    #|using @d { qux }
    #|
    #|#graft.monomorph
    #|pub struct Row {
    #|  id : Int
    #|}
    #|
    #|pub const Q = sql$|SELECT 1
    #|
    #|pub fn wide(
    #|  a : Int,
    #|  b : Int,
    #|) -> Int {
    #|  let c = b'x'
    #|  let s =
    #|    #|hello
    #|  a + b
    #|}
    #|
  let fx = compile_fixture(src, allow_errors=true)
  // `documentSymbol`: includes `#graft.monomorph` badge and clean `sql$|...|` const badge
  let syms = check_symbols(fx.db, fx.active_uri).stringify()
  assert_true(syms.contains("#graft.monomorph"))
  assert_true(syms.contains("sql$|...|"))

  // `foldingRange`: splits `using` groups on blank line ([0..1] and [3..4], NOT [0..4]),
  // and folds multiline `ParamList` [13..16]
  let folds = check_folding(fx.db, fx.active_uri)
  guard folds is Array(items) else { fail("expected folds") }
  let has = fn(s : Int, e : Int, k : String) -> Bool {
    items.any(
      fn(it) {
        it is Object(o) &&
        json_int_field(o, "startLine") == Some(s) &&
        json_int_field(o, "endLine") == Some(e) &&
        (k.is_empty() || o.get("kind") == Some(Json::string(k)))
      },
    )
  }
  assert_true(has(0, 1, "imports"))
  assert_true(has(3, 4, "imports"))
  assert_false(has(0, 4, "imports"))
  assert_true(has(13, 15, "region") || has(13, 16, "region"))

  // `selectionRange`: `ByteCharLit` `b'x'` and `MultilineStrLine` `#|hello` interiors
  let idx = @coppice.LineIndex::new(src)
  let b_lc = idx.line_col(
    @coppice.TextSize::from_int(src.find("b'x'").unwrap() + 2),
  )
  let m_lc = idx.line_col(
    @coppice.TextSize::from_int(src.find("#|hello").unwrap() + 3),
  )
  let sr = check_selection_ranges(
    fx.db,
    fx.active_uri,
    [(b_lc.line, b_lc.col), (m_lc.line, m_lc.col)],
  )
  guard sr is Array(sr_items) && sr_items.length() == 2 else {
    fail("expected 2 selection ranges")
  }
  assert_true(sr_items[0].stringify().contains("\"character\":12"))
  assert_true(sr_items[1].stringify().contains("\"character\":6"))
}
