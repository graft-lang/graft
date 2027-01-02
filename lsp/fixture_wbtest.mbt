///|
/// Fixture and assertion DSL for `graft/lsp` tests.
///
/// Provides `$0` cursor / `$0...$0` range / `//- /path/file.gmbt` workspace parsing,
/// real `@cst -> @elab -> @lower` compilation into `LspDb`, and `using (db : LspDb)`
/// assertion helpers (`check_*`). Protocol validators live in `invariants_wbtest.gmbt`.

///|
#warnings("-unused_field")
priv struct CursorPos {
  line : Int
  col : Int
  offset : Int
}

///|
#warnings("-unused_field")
priv struct RangeCoords {
  start_line : Int
  start_col : Int
  end_line : Int
  end_col : Int
}

///|
#warnings("-unused_field")
priv struct ParsedCursor {
  text : String
  line : Int
  col : Int
  offset : Int
}

///|
#warnings("-unused_field")
priv struct ParsedRange {
  text : String
  start_line : Int
  start_col : Int
  end_line : Int
  end_col : Int
  start_off : Int
  end_off : Int
}

///|
#warnings("-unused_field")
priv struct FixtureFile {
  path : String
  uri : String
  text : String
  cursor : CursorPos?
  range : RangeCoords?
}

///|
#warnings("-unused_field")
priv struct CompiledFixture {
  db : LspDb
  files : Array[FixtureFile]
  active_uri : String
  active_path : String
  active_text : String
  cursor : CursorPos?
  range : RangeCoords?
}

///|
fn find_marker(s : String, start_from : Int) -> Int? {
  let len = s.length()
  let mut i = start_from
  while i + 1 < len {
    if s.code_unit_at(i) == 0x24 && s.code_unit_at(i + 1) == 0x30 {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
fn parse_cursor(
  marked : String,
  encoding~ : PositionEncoding = Utf16,
) -> ParsedCursor raise {
  guard find_marker(marked, 0) is Some(pos) else {
    fail("parse_cursor: missing `$0` marker in fixture")
  }
  if find_marker(marked, pos + 2) is Some(_) {
    fail("parse_cursor: expected single `$0` marker, found multiple")
  }
  let text = marked.clamped_view(start=0, end=pos).to_owned() +
    marked.clamped_view(start=pos + 2, end=marked.length()).to_owned()
  let idx = @coppice.LineIndex::new(text)
  let lc = idx.line_col(@coppice.TextSize::from_int(pos))
  let col = col_utf16_to_client(text, idx, lc.line, lc.col, encoding)
  { text, line: lc.line, col, offset: pos, }
}

///|
fn parse_range(
  marked : String,
  encoding~ : PositionEncoding = Utf16,
) -> ParsedRange raise {
  guard find_marker(marked, 0) is Some(p1) else {
    fail("parse_range: missing opening `$0` marker")
  }
  guard find_marker(marked, p1 + 2) is Some(p2) else {
    fail("parse_range: missing closing `$0` marker")
  }
  if find_marker(marked, p2 + 2) is Some(_) {
    fail("parse_range: expected exactly two `$0` markers")
  }
  let text = marked.clamped_view(start=0, end=p1).to_owned() +
    marked.clamped_view(start=p1 + 2, end=p2).to_owned() +
    marked.clamped_view(start=p2 + 2, end=marked.length()).to_owned()
  let end_off = p2 - 2
  let idx = @coppice.LineIndex::new(text)
  let s_lc = idx.line_col(@coppice.TextSize::from_int(p1))
  let e_lc = idx.line_col(@coppice.TextSize::from_int(end_off))
  {
    text,
    start_line: s_lc.line,
    start_col: col_utf16_to_client(text, idx, s_lc.line, s_lc.col, encoding),
    end_line: e_lc.line,
    end_col: col_utf16_to_client(text, idx, e_lc.line, e_lc.col, encoding),
    start_off: p1,
    end_off,
  }
}

///|
fn parse_fixture_file(
  path : String,
  raw_body : String,
  encoding : PositionEncoding,
) -> FixtureFile raise {
  let uri = path_to_uri(path)
  match find_marker(raw_body, 0) {
    None => { path, uri, text: raw_body, cursor: None, range: None, }
    Some(p1) =>
      match find_marker(raw_body, p1 + 2) {
        None => {
          let c = parse_cursor(raw_body, encoding~)
          {
            path,
            uri,
            text: c.text,
            cursor: Some({ line: c.line, col: c.col, offset: c.offset, }),
            range: None,
          }
        }
        Some(_) => {
          let r = parse_range(raw_body, encoding~)
          {
            path,
            uri,
            text: r.text,
            cursor: None,
            range: Some(
              {
                start_line: r.start_line,
                start_col: r.start_col,
                end_line: r.end_line,
                end_col: r.end_col,
              },
            ),
          }
        }
      }
  }
}

///|
/// Parses a single-file or `//- /path/file.gmbt` multi-file virtual workspace.
fn parse_fixture(
  spec : String,
  default_path~ : String = "/repo/pkg/main.gmbt",
  encoding~ : PositionEncoding = Utf16,
) -> Array[FixtureFile] raise {
  let files : Array[FixtureFile] = []
  let mut cur_path : String? = None
  let buf = StringBuilder()
  let mut has_header = false
  for raw_line in spec.split("\n") {
    let line = raw_line.to_owned()
    if line.has_prefix("//- ") {
      has_header = true
      if cur_path is Some(prev) {
        files.push(parse_fixture_file(prev, buf.to_string(), encoding))
        buf.reset()
      }
      cur_path = Some(
        line.clamped_view(start=4, end=line.length()).trim().to_owned(),
      )
    } else if has_header {
      buf.write_string(line)
      buf.write_char('\n')
    }
  }
  if has_header {
    if cur_path is Some(last_path) {
      let body = buf.to_string()
      let trimmed_body = if body.has_suffix("\n\n") {
        body.clamped_view(start=0, end=body.length() - 1).to_owned()
      } else {
        body
      }
      files.push(parse_fixture_file(last_path, trimmed_body, encoding))
    }
    return files
  }
  [parse_fixture_file(default_path, spec, encoding)]
}

///|
fn LspDb::set_macro_semantics(
  self : LspDb,
  uri : String,
  highlights : Array[MacroHighlight],
  hovers : Array[MacroHoverTip],
) -> Unit {
  if self.docs_by_uri.get(normalize_uri(uri)) is Some(st) {
    st.macro_highlights = highlights
    st.macro_highlight_index = build_macro_highlight_index(highlights)
    st.macro_hovers = hovers
    st.macro_hover_index = build_macro_hover_index(hovers)
  }
}

///|
fn make_meta(
  uri : String,
  line : Int,
  col : Int,
  is_gmbt~ : Bool = true,
  orig_range? : SpanRange[Src, Zero],
  context_only? : Array[String],
) -> RewriteMeta {
  {
    is_gmbt,
    orig_uri: uri,
    orig_line: line,
    orig_col: col,
    orig_end_line: match orig_range {
      Some(r) => r.end.line
      None => line
    },
    orig_range,
    context_only,
    orig_prev_result_id: "",
  }
}

///|
fn build_compiled_fixture(
  db : LspDb,
  files : Array[FixtureFile],
) -> CompiledFixture {
  let mut active = files[0]
  for f in files {
    if f.cursor is Some(_) || f.range is Some(_) {
      active = f
      break
    }
  }
  {
    db,
    files,
    active_uri: active.uri,
    active_path: active.path,
    active_text: active.text,
    cursor: active.cursor,
    range: active.range,
  }
}

///|
/// Compiles a virtual `.gmbt` fixture through the real `@cst -> @elab -> @lower`
/// pipeline into a fresh `LspDb`, wiring `SegmentMap`, `InfoTree`,
/// `RangedInfoEntry`, CST diagnostics, and elaboration diagnostics.
fn compile_fixture(
  spec : String,
  pkg_name~ : String = "demo/pkg",
  style~ : @emit.EmitStyle = @emit.EmitStyle::pretty(max_width=100),
  encoding~ : PositionEncoding = Utf16,
  tolerant~ : Bool = true,
  with_recovery~ : Bool = false,
  allow_errors~ : Bool = false,
) -> CompiledFixture raise {
  let files = parse_fixture(spec, encoding~)
  let db = LspDb::new()
  db.set_client_encoding(encoding)
  let gmbt_inputs : Array[(String, String)] = []
  let plain_inputs : Array[(String, String)] = []
  let recovery_by_path : Map[String, (
    @coppice.LineIndex,
    @coppice.LineIndex,
    Array[@coppice.TextEdit],
  )] = Map([])
  for f in files {
    if is_gmbt_uri(f.uri) {
      ignore(db.set_document(f.uri, f.text, version=1))
      let parsed = db.cst_of(f.uri)
      db.set_cst_diagnostics(
        f.uri,
        cst_errors_to_diagnostics(parsed, encoding~),
      )
      if with_recovery && !parsed.errors.is_empty() {
        let rec = @cst.recover_for_compile_mapped(parsed)
        recovery_by_path[f.path] = (
          @coppice.LineIndex::new(rec.text),
          parsed.line_index,
          rec.edits,
        )
        gmbt_inputs.push((f.path, rec.text))
      } else {
        gmbt_inputs.push((f.path, f.text))
      }
    } else {
      db.set_plain_document(f.uri, f.text)
      plain_inputs.push((f.path, f.text))
    }
  }
  if !gmbt_inputs.is_empty() {
    let elab_res = @elab.elaborate_gmbt_package(
      pkg_name~,
      files=gmbt_inputs,
      sibling_mbt=plain_inputs,
      tolerant~,
    ) catch {
      err =>
        if allow_errors {
          return build_compiled_fixture(db, files)
        } else {
          fail("compile_fixture: elaborate_gmbt_package failed: \{err}")
        }
    }
    let lowered = @lower.lower_gmbt_package(
      elab_res,
      style~,
      validate=false,
      tolerant~,
    ) catch {
      err =>
        if allow_errors {
          return build_compiled_fixture(db, files)
        } else {
          fail("compile_fixture: lower_gmbt_package failed: \{err}")
        }
    }
    let raw_entries = elab_res.info_entries()
    let raw_ranged = elab_res.ranged_info_entries()
    for lf in lowered.files {
      let uri = path_to_uri(lf.path)
      let combined_raw = raw_entries.copy()
      for le in lf.info_entries {
        combined_raw.push(le)
      }
      let (seg_map, entries, ranged, rec_edits) = match recovery_by_path.get(
        lf.path,
      ) {
        Some((rec_idx, orig_idx, edits)) =>
          (
            lf.segment_map.remap_source_edits(edits, src_file=lf.path),
            combined_raw.map(
              fn(e) {
                e.remap_source_edits(
                  recovered_index=rec_idx,
                  orig_index=orig_idx,
                  edits,
                  file=lf.path,
                )
              },
            ),
            raw_ranged.map(
              fn(e) {
                e.remap_source_edits(
                  recovered_index=rec_idx,
                  orig_index=orig_idx,
                  edits,
                  file=lf.path,
                )
              },
            ),
            edits,
          )
        None => (lf.segment_map, combined_raw, raw_ranged, [])
      }
      let graft_diags : Array[Json] = []
      let src_text = db.get_doc_text(uri).unwrap_or("")
      for ds in [elab_res.diagnostics, lf.diagnostics] {
        for d in ds {
          if d.span.file == lf.path || d.span.file.is_empty() {
            let remapped_d : @elab.Diagnostic = match recovery_by_path.get(
              lf.path,
            ) {
              Some((rec_idx, orig_idx, edits)) => {
                let probe : @elab.InfoEntry = {
                  span: d.span,
                  kind: TermTy(Prim(Unit)),
                }
                let remapped_sp = probe.remap_source_edits(
                  recovered_index=rec_idx,
                  orig_index=orig_idx,
                  edits,
                  file=lf.path,
                ).span
                { ..d, span: remapped_sp, }
              }
              None => d
            }
            graft_diags.push(
              elab_diagnostic_to_lsp(
                remapped_d,
                uri,
                encoding~,
                src_text~,
                db~,
              ),
            )
          }
        }
      }
      db.update_analysis(
        uri,
        seg_map,
        entries,
        graft_diags,
        out_text=lf.code,
        emit_style=style,
        ranged_info_tree=ranged,
        recovery_edits=rec_edits,
      )
    }
  }
  build_compiled_fixture(db, files)
}

///|
fn check_hover(
  db : LspDb,
  uri : String,
  line : Int,
  col : Int,
  expect_contains : Array[String],
  forbid~ : Array[String] = [],
) -> Json raise {
  let res = handle_native_hover(db, uri, line, col)
  assert_no_internal_leaks(res)
  if res is Object(obj) && obj.get("range") is Some(rj) {
    let text = db.get_doc_text(uri).unwrap_or("")
    ignore(assert_valid_range(text, db.client_encoding(), rj))
  }
  let s = res.stringify()
  for needle in expect_contains {
    if !s.contains(needle) {
      fail("check_hover: expected `\{needle}` in \{s}")
    }
  }
  for bad in forbid {
    if s.contains(bad) {
      fail("check_hover: forbidden `\{bad}` in \{s}")
    }
  }
  res
}

///|
fn check_goto_def(
  db : LspDb,
  uri : String,
  line : Int,
  col : Int,
  expect_uri_suffix~ : String = "",
  expect_line? : Int,
) -> Json raise {
  guard handle_native_definition(db, uri, line, col) is Some(res) else {
    fail("check_goto_def: expected definition at (\{line}, \{col}), got None")
  }
  assert_no_internal_leaks(res)
  let hits = extract_def_hits(res)
  if hits.is_empty() {
    fail(
      "check_goto_def: no parsed Location/LocationLink in \{res.stringify()}",
    )
  }
  let matched = hits.any(
    fn(h) {
      let uri_ok = expect_uri_suffix.is_empty() ||
        h.uri.has_suffix(expect_uri_suffix)
      let line_ok = match expect_line {
        Some(l) => h.start_line == l
        None => true
      }
      uri_ok && line_ok
    },
  )
  if !matched {
    let line_str = match expect_line {
      Some(l) => "\{l}"
      None => "None"
    }
    fail(
      "check_goto_def: no hit matched suffix=`\{expect_uri_suffix}` line=`\{line_str}` in \{res.stringify()}",
    )
  }
  res
}

///|
fn check_completions(
  db : LspDb,
  uri : String,
  line : Int,
  col : Int,
  expect_labels : Array[String],
  forbid_labels~ : Array[String] = [],
  upstream~ : Json = Json::array([]),
) -> Json raise {
  let meta = make_meta(uri, line, col)
  let res = rewrite_server_response(
    db,
    "textDocument/completion",
    meta,
    upstream,
  )
  assert_no_internal_leaks(res)
  let s = res.stringify()
  for lbl in expect_labels {
    if !s.contains("\"label\":\"\{lbl}\"") {
      fail("check_completions: missing label `\{lbl}` in \{s}")
    }
  }
  for bad in forbid_labels {
    if s.contains("\"label\":\"\{bad}\"") {
      fail("check_completions: forbidden label `\{bad}` in \{s}")
    }
  }
  res
}

///|
fn check_semantic_tokens(
  db : LspDb,
  uri : String,
  line_range? : (Int, Int),
  legend_len~ : Int = 24,
) -> Array[DecodedSemTok] raise {
  let res = handle_native_semantic_tokens(db, uri, line_range?)
  assert_no_internal_leaks(res)
  let text = db.get_doc_text(uri).unwrap_or("")
  assert_valid_semantic_tokens(text, db.client_encoding(), legend_len, res)
}

///|
fn check_inlay_hints(
  db : LspDb,
  uri : String,
  orig_range? : SpanRange[Src, Zero],
  upstream~ : Json = Json::array([]),
  expect_contains~ : Array[String] = [],
) -> Json raise {
  let meta = make_meta(uri, 0, 0, orig_range?)
  let res = rewrite_server_response(
    db,
    "textDocument/inlayHint",
    meta,
    upstream,
  )
  assert_no_internal_leaks(res)
  let s = res.stringify()
  for needle in expect_contains {
    if !s.contains(needle) {
      fail("check_inlay_hints: expected `\{needle}` in \{s}")
    }
  }
  res
}

///|
fn check_diagnostics(db : LspDb, uri : String) -> Array[Json] raise {
  let diags = db.merged_diagnostics(uri)
  let text = db.get_doc_text(uri).unwrap_or("")
  let enc = db.client_encoding()
  for d in diags {
    assert_no_internal_leaks(d)
    if d is Object(obj) && obj.get("range") is Some(rj) {
      ignore(assert_valid_range(text, enc, rj))
    }
  }
  diags
}

///|
fn check_symbols(db : LspDb, uri : String) -> Json raise {
  let res = handle_document_symbol(db, uri)
  assert_no_internal_leaks(res)
  assert_valid_document_symbols(
    db.get_doc_text(uri).unwrap_or(""),
    db.client_encoding(),
    res,
  )
  res
}

///|
fn check_folding(db : LspDb, uri : String) -> Json raise {
  let res = handle_folding_range(db, uri)
  let idx = @coppice.LineIndex::new(db.get_doc_text(uri).unwrap_or(""))
  assert_valid_folding_ranges(idx.line_count(), res)
  res
}

///|
fn check_selection_ranges(
  db : LspDb,
  uri : String,
  positions : Array[(Int, Int)],
) -> Json raise {
  let res = handle_selection_range(db, uri, positions)
  assert_valid_selection_ranges(
    db.get_doc_text(uri).unwrap_or(""),
    db.client_encoding(),
    positions,
    res,
  )
  res
}

///|
/// Verifies formatting edits are non-overlapping, produce `expected` when given,
/// AND satisfy strict idempotence (`fmt(fmt(x)) == []`).
fn check_formatting(
  db : LspDb,
  uri : String,
  expected? : String,
  tab_size? : Int,
) -> String raise {
  let text = db.get_doc_text(uri).unwrap_or("")
  let enc = db.client_encoding()
  let edits = handle_formatting(db, uri, tab_size?)
  let formatted = apply_lsp_text_edits(text, edits, enc~)
  if expected is Some(exp) {
    assert_eq(formatted, exp)
  }
  let db2 = LspDb::new()
  db2.set_client_encoding(enc)
  ignore(db2.set_document(uri, formatted, version=2))
  let second_edits = handle_formatting(db2, uri, tab_size?)
  assert_eq(second_edits, Json::array([]))
  formatted
}

///|
test "fixture DSL: $0 cursor, $0...$0 range, and multi-file virtual workspace" {
  let c = parse_cursor("pub fn f() -> Int {\n  let x = $01\n}\n")
  assert_eq(c.line, 1)
  assert_eq(c.col, 10)
  assert_true(c.text.contains("let x = 1"))

  let r = parse_range("let msg = \"😀\" + $0foo$0\n", encoding=Utf8)
  assert_eq(r.start_line, 0)
  assert_eq(r.end_line, 0)
  // `"let msg = \"😀\" + "` = 11 ASCII + 4 UTF-8 emoji bytes + 4 ASCII = 19 bytes
  assert_eq(r.start_col, 19)
  assert_eq(r.end_col, 22)

  let spec =
    #|//- /repo/pkg/a.gmbt
    #|pub type Pair = #(x : Int, y : Int)
    #|//- /repo/pkg/b.gmbt
    #|pub fn get_x(p : Pair) -> Int {
    #|  p.$0x
    #|}
  let fx = compile_fixture(spec)
  assert_eq(fx.files.length(), 2)
  assert_eq(fx.active_path, "/repo/pkg/b.gmbt")
  guard fx.cursor is Some(cur) else { fail("expected cursor in b.gmbt") }
  assert_eq(cur.line, 1)
  assert_eq(cur.col, 4)
  assert_eq(check_diagnostics(fx.db, fx.active_uri).length(), 0)
}
