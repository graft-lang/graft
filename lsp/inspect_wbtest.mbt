///|
/// Whitebox tests for Graft inspection endpoints (`graft/viewGeneratedMbt`,
/// `graft/viewSyntaxTree`, `graft/inspectCambium`), `extract_item_generated_code`,
/// VS Code wire schema parity, and empty/malformed panic-safety.

///|
test "inspect: handle_view_generated_mbt in Pretty & Compact across item, selection & file scopes with exact wire schema" {
  let src =
    #|/// Adds a NamedTuple's fields.
    #|pub fn sum_pair(p : #(x : Int, y : Int)) -> Int {
    #|  p.x + p.y
    #|}
    #|
    #|pub fn double_x(p : #(x : Int, y : Int)) -> Int {
    #|  p.x * 2
    #|}
    #|
  let fx_pretty = compile_fixture(
    src,
    style=@emit.EmitStyle::pretty(max_width=100),
  )
  let fx_compact = compile_fixture(src, style=@emit.EmitStyle::compact())
  let st_compact = fx_compact.db.get_by_uri(fx_compact.active_uri).unwrap()
  fx_pretty.db.set_alt_output(
    fx_pretty.active_uri,
    @emit.EmitStyle::compact(),
    st_compact.out_text,
    st_compact.segment_map,
  )

  // `scope="item"` at `sum_pair` (line 2, col 4) in Pretty style
  let item_pretty = handle_view_generated_mbt(
    fx_pretty.db,
    fx_pretty.active_uri,
    scope="item",
    position=(2, 4),
    style="pretty",
  )
  guard item_pretty is Object(ip) else {
    fail("expected JSON object from viewGeneratedMbt")
  }
  // Exact field match with `graft-lang/vscode-graft` (`wire/wire.gmbt` and `preview.gmbt`).
  assert_true(ip.get("outUri") is Some(String(_)))
  assert_eq(ip.get("scope"), Some(Json::string("item")))
  assert_eq(ip.get("style"), Some(Json::string("pretty")))
  assert_eq(ip.get("itemName"), Some(Json::string("sum_pair")))
  assert_true(ip.get("mappingCount") is Some(Number(_, ..)))
  assert_true(ip.get("synthesizedCount") is Some(Number(_, ..)))
  assert_true(ip.get("infoNotes") is Some(Array(_)))
  assert_true(ip.get("generatedRanges") is Some(Array(_)))
  guard ip.get("blockMappings") is Some(Array(bm)) else {
    fail("expected blockMappings array")
  }
  assert_true(bm.length() > 0)
  for m in bm {
    guard m is Object(mobj) else { fail("blockMapping entry must be object") }
    assert_true(mobj.get("kind") is Some(String(_)))
    assert_true(mobj.get("outRange") is Some(Object(_)))
  }
  guard ip.get("code") is Some(String(item_code)) else { fail("missing code") }
  assert_true(item_code.contains("sum_pair"))
  // Item scope excludes generated file banner AND unrelated `double_x`
  assert_false(item_code.contains("double_x"))

  // `scope="item"` switched to `style="compact"`
  let item_compact = handle_view_generated_mbt(
    fx_pretty.db,
    fx_pretty.active_uri,
    scope="item",
    position=(2, 4),
    style="compact",
  )
  guard item_compact is Object(ic) else { fail("expected object") }
  assert_eq(ic.get("style"), Some(Json::string("compact")))

  // `scope="selection"` covering `double_x` (lines 5..7)
  let sel_view = handle_view_generated_mbt(
    fx_pretty.db,
    fx_pretty.active_uri,
    scope="selection",
    range=(5, 0, 7, 1),
    style="pretty",
  )
  guard sel_view is Object(sv) &&
    sv.get("code") is Some(String(sel_code)) else {
    fail("expected selection code")
  }
  assert_eq(sv.get("scope"), Some(Json::string("selection")))
  assert_true(sel_code.contains("double_x"))

  // `scope="file"` includes both `sum_pair` and `double_x`
  let file_view = handle_view_generated_mbt(
    fx_pretty.db,
    fx_pretty.active_uri,
    scope="file",
    style="pretty",
  )
  guard file_view is Object(fv) &&
    fv.get("code") is Some(String(file_code)) else {
    fail("expected file code")
  }
  assert_eq(fv.get("scope"), Some(Json::string("file")))
  assert_true(file_code.contains("sum_pair"))
  assert_true(file_code.contains("double_x"))

  // Direct `extract_item_generated_code` matches `sum_pair`
  let st_p = fx_pretty.db.get_by_uri(fx_pretty.active_uri).unwrap()
  let extracted = extract_item_generated_code(
    src,
    st_p.out_text,
    st_p.segment_map,
    "sum_pair",
    src_path=fx_pretty.active_path,
  )
  assert_true(
    extracted.map(
      fn(c) { c.contains("sum_pair") && !c.contains("double_x") },
    ).unwrap_or(false),
  )
}

///|
test "inspect: handle_view_syntax_tree & handle_inspect_cambium wire schemas and range scoping" {
  let src =
    #|pub struct Item { id : Int }
    #|
    #|pub fn make(id : Int) -> Item {
    #|  { id }
    #|}
    #|
  let fx = compile_fixture(src)

  // Full CST tree
  let full_tree = handle_view_syntax_tree(fx.db, fx.active_uri)
  guard full_tree is Object(ft) else { fail("expected syntax tree object") }
  assert_eq(ft.get("errorCount"), Some(Json::number(0.0)))
  guard ft.get("tree") is Some(String(tree_text)) else {
    fail("missing tree string")
  }
  assert_true(tree_text.contains("StructItem"))
  assert_true(tree_text.contains("FnItem"))

  // Range-scoped CST tree covering ONLY `make`
  let sub_tree = handle_view_syntax_tree(
    fx.db,
    fx.active_uri,
    range=(2, 0, 4, 1),
  )
  guard sub_tree is Object(st_obj) &&
    st_obj.get("tree") is Some(String(sub_text)) else {
    fail("expected ranged syntax tree")
  }
  assert_true(sub_text.contains("FnItem"))

  // Cambium incremental state inspection
  let cambium = handle_inspect_cambium(fx.db, fx.active_uri)
  guard cambium is Object(cb) else { fail("expected inspectCambium object") }
  assert_true(cb.get("pkgDir") is Some(String(_)))
  assert_true(cb.get("stats") is Some(Object(_)))
  assert_true(cb.get("item_tree") is Some(Object(_)))
  assert_true(cb.get("pkg_skeleton") is Some(Object(_)))

  // `graft_inspect_code_actions` stays off the default lightbulb (`None`) and honors explicit `context_only`
  let none_filter = graft_inspect_code_actions(
    fx.db,
    fx.active_uri,
    src_range_zero(2, 0, 4, 1),
    None,
  )
  assert_eq(none_filter.length(), 0)
  let qf_only = graft_inspect_code_actions(
    fx.db,
    fx.active_uri,
    src_range_zero(2, 0, 4, 1),
    Some(["quickfix"]),
  )
  assert_eq(qf_only.length(), 0)
  let src_only = graft_inspect_code_actions(
    fx.db,
    fx.active_uri,
    src_range_zero(2, 0, 4, 1),
    Some(["source.graft"]),
  )
  assert_true(src_only.length() > 0)
  let inspect_only = graft_inspect_code_actions(
    fx.db,
    fx.active_uri,
    src_range_zero(2, 0, 4, 1),
    Some(["source.inspect"]),
  )
  assert_true(inspect_only.length() > 0)
  let refactor_only = graft_inspect_code_actions(
    fx.db,
    fx.active_uri,
    src_range_zero(2, 0, 4, 1),
    Some(["refactor"]),
  )
  assert_true(refactor_only.length() > 0)
}

///|
test "inspect: empty, unopened & malformed documents never panic (zero .unwrap() crashes)" {
  let db = LspDb::new()
  let missing_uri = "file:///repo/none/missing.gmbt"
  ignore(handle_view_generated_mbt(db, missing_uri))
  ignore(handle_view_syntax_tree(db, missing_uri))
  ignore(handle_inspect_cambium(db, missing_uri))

  let empty_uri = "file:///repo/none/empty.gmbt"
  ignore(db.set_document(empty_uri, "", version=1))
  ignore(
    handle_view_generated_mbt(db, empty_uri, scope="item", position=(0, 0)),
  )
  ignore(
    handle_view_generated_mbt(
      db,
      empty_uri,
      scope="selection",
      range=(0, 0, 0, 0),
    ),
  )
  ignore(handle_view_generated_mbt(db, empty_uri, scope="file"))
  ignore(handle_view_syntax_tree(db, empty_uri, range=(0, 0, 5, 5)))
  ignore(handle_inspect_cambium(db, empty_uri))

  let corrupt_uri = "file:///repo/none/corrupt.gmbt"
  ignore(
    db.set_document(
      corrupt_uri,
      "pub fn ((( #(\n  @sql.raw$|unterminated\n",
      version=1,
    ),
  )
  let bad_tree = handle_view_syntax_tree(db, corrupt_uri)
  guard bad_tree is Object(bt) &&
    json_int_field(bt, "errorCount") is Some(ec) else {
    fail("expected errorCount on malformed document")
  }
  assert_true(ec > 0)
  ignore(
    handle_view_generated_mbt(db, corrupt_uri, scope="item", position=(99, 99)),
  )
  ignore(handle_inspect_cambium(db, corrupt_uri))
}

///|
test "inspect: compact infoNotes, omitted null itemName/itemKind & header extraction >512 chars with '{' in attr" {
  let db = LspDb::new()
  let uri = "file:///repo/insp/notes.gmbt"
  let src = "pub fn compute(x : Int) -> Int {\n  x + 1\n}\n"
  ignore(db.set_document(uri, src, version=1))
  let entries : Array[@elab.InfoEntry] = [
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 1),
      kind: TermTy(Prim(Int32)),
    },
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 2),
      kind: ExtensionEmit(ext="a", detail="d1"),
    },
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 3),
      kind: ExtensionEmit(ext="b", detail="d2"),
    },
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 4),
      kind: ExtensionEmit(ext="c", detail="d3"),
    },
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 5),
      kind: ExtensionEmit(ext="d", detail="d4"),
    },
    {
      span: @syn.Span::point("/repo/insp/notes.gmbt", 1, 6),
      kind: ExtensionEmit(ext="e", detail="d5"),
    },
  ]
  db.update_analysis(uri, @lower.SegmentMap::empty(), entries, [], out_text=src)

  // File scope omits `itemName`/`itemKind` instead of emitting explicit `null`,
  // skips low-signal `TermTy`, and caps `infoNotes` to top 3 + summary line.
  let fv = handle_view_generated_mbt(db, uri, scope="file")
  guard fv is Object(fobj) else { fail("expected object") }
  assert_false(fobj.contains("itemName"))
  assert_false(fobj.contains("itemKind"))
  guard fobj.get("infoNotes") is Some(Array(notes)) else {
    fail("expected infoNotes array")
  }
  assert_eq(notes.length(), 4)
  assert_eq(notes[3], Json::string("+ 2 more notes"))

  // `extract_block_header_name` skips `{` inside attributes and has no 512-char cap.
  let pad = String::make(600, ' ')
  let long_block = "#@demo.meta(cfg = \"{brace}\")\npub fn long_header_fn(a : Int,\{pad}b : Int) -> Int {\n  a + b\n}\n"
  assert_eq(extract_block_header_name(long_block), Some("long_header_fn"))
}
