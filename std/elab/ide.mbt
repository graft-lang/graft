///|
/// Cursor-time IDE query kind dispatched to `#graft.ide_elab`.
#derive(Eq, Debug)
pub(all) enum IdeQuery {
  Complete(trigger_char~ : String)
  Hover
  Definition
  SemanticTokens
  SpliceComplete(splice_idx~ : Int, trigger_char~ : String)
  SpliceHover(splice_idx~ : Int)
}

///|
pub extend IdeQuery with Eq::{equal, not_equal}

///|
pub extend IdeQuery with Debug::{to_repr}

///|
/// Cursor-time invocation site handed to `#graft.ide_elab`.
#derive(Eq, Debug)
pub(all) struct IdeSite {
  query : IdeQuery
  site_kind : String
  macro_alias : String
  name : String
  delim : String
  parts : Array[TextPart]
  splices : Array[Syntax]
  args : Array[Syntax]
  raw_body : String
  target_decl : DeclView?
  cursor_part_idx : Int
  cursor_offset : Int
  expected_ty : Ty?
  locals : Array[LocalBinding]
  span : Span
}

///|
pub extend IdeSite with Eq::{equal, not_equal}

///|
pub extend IdeSite with Debug::{to_repr}

///|
/// Output produced by `#graft.ide_elab`.
#derive(Eq, Debug)
pub(all) struct IdeOut {
  completions : Array[Completion]
  is_incomplete : Bool
  hovers : Array[HoverTip]
  symbol_refs : Array[SymbolRef]
  semantic_tokens : Array[SemanticToken]
  diagnostics : Array[Diag]
  splice_expected_tys : Array[(Int, Ty)]
  embedded_language : String?
}

///|
pub extend IdeOut with Eq::{equal, not_equal}

///|
pub extend IdeOut with Debug::{to_repr}

///|
/// Returns an empty `IdeOut`.
pub fn IdeOut::empty() -> IdeOut {
  {
    completions: [],
    is_incomplete: false,
    hovers: [],
    symbol_refs: [],
    semantic_tokens: [],
    diagnostics: [],
    splice_expected_tys: [],
    embedded_language: None,
  }
}

///|
/// Returns a copy of this `IdeOut` with `completions` and `is_incomplete` set.
pub fn IdeOut::with_completions(
  self : IdeOut,
  completions : Array[Completion],
  is_incomplete~ : Bool = false,
) -> IdeOut {
  { ..self, completions, is_incomplete, }
}

///|
/// Returns a copy of this `IdeOut` with `hovers` set.
pub fn IdeOut::with_hovers(self : IdeOut, hovers : Array[HoverTip]) -> IdeOut {
  { ..self, hovers, }
}

///|
/// Returns a copy of this `IdeOut` with `symbol_refs` set.
pub fn IdeOut::with_symbol_refs(
  self : IdeOut,
  symbol_refs : Array[SymbolRef],
) -> IdeOut {
  { ..self, symbol_refs, }
}

///|
/// Returns a copy of this `IdeOut` with `semantic_tokens` set.
pub fn IdeOut::with_semantic_tokens(
  self : IdeOut,
  semantic_tokens : Array[SemanticToken],
) -> IdeOut {
  { ..self, semantic_tokens, }
}

///|
/// Returns a copy of this `IdeOut` with `diagnostics` set.
pub fn IdeOut::with_diagnostics(
  self : IdeOut,
  diagnostics : Array[Diag],
) -> IdeOut {
  { ..self, diagnostics, }
}

///|
/// Returns a copy of this `IdeOut` with `splice_expected_tys` set.
pub fn IdeOut::with_splice_expected_tys(
  self : IdeOut,
  splice_expected_tys : Array[(Int, Ty)],
) -> IdeOut {
  { ..self, splice_expected_tys, }
}

///|
/// Returns a copy of this `IdeOut` with `embedded_language` set.
pub fn IdeOut::with_embedded_language(
  self : IdeOut,
  embedded_language : String,
) -> IdeOut {
  { ..self, embedded_language: Some(embedded_language), }
}

///|
/// Read-only capability context handed to `#graft.ide_elab` on the LSP fast
/// path.
struct IdeCtx {
  query_view : QueryView
}

///|
/// Returns the underlying `QueryView`.
pub fn IdeCtx::query(self : IdeCtx) -> QueryView {
  self.query_view
}

///|
pub fn IdeCtx::pkg_name(self : IdeCtx) -> String {
  self.query_view.pkg_name()
}

///|
pub fn IdeCtx::lookup_decl(
  self : IdeCtx,
  name : String,
  pkg~ : String = "",
) -> DeclView? {
  self.query_view.lookup_decl(name, pkg~)
}

///|
pub fn IdeCtx::pkg_decls(
  self : IdeCtx,
  attr~ : String = "",
) -> Array[DeclView] {
  self.query_view.pkg_decls(attr~)
}

///|
pub fn IdeCtx::resolve_type(self : IdeCtx, stx : Syntax) -> Ty {
  self.query_view.resolve_type(stx)
}

///|
pub fn IdeCtx::inspect_adt(self : IdeCtx, ty : Ty) -> AdtView {
  self.query_view.inspect_adt(ty)
}

///|
/// Looks up a schema-level nominal ADT definition without requiring type arguments.
pub fn IdeCtx::lookup_adt_def(self : IdeCtx, tr : TypeRef) -> AdtView {
  self.query_view.lookup_adt_def(tr)
}

///|
/// Looks up a compile-time metadata entry by `ns` (namespace) and `key` in `pkg`
/// (`""` queries the current package; an alias or full package path queries dependencies).
pub fn IdeCtx::get_meta(
  self : IdeCtx,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
) -> String? {
  self.query_view.get_meta(ns~, key~, pkg~)
}

///|
/// Constructs a pure in-memory `IdeCtx` for `moon test` unit tests.
pub fn IdeCtx::mock(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[DeclView] = [],
  meta~ : Array[(String, String, String, String)] = [],
  query? : QueryView,
) -> IdeCtx {
  let qv = match query {
    Some(q) => q
    None => QueryView::mock(pkg_name~, decls~, meta~)
  }
  { query_view: qv, }
}

///|
/// UTF-16 code-unit slice `[start, end)` paired with its exact substring.
#derive(Eq, Debug)
pub(all) struct TextSlice {
  start : Int
  end : Int
  text : String
}

///|
pub extend TextSlice with Eq::{equal, not_equal}

///|
pub extend TextSlice with Debug::{to_repr}

///|
/// Returns all `hovers` whose span covers `offset` (inclusive on both bounds),
/// optionally filtered to spans matching `origin` when provided.
pub fn filter_hovers_at(
  hovers : Array[HoverTip],
  offset : Int,
  origin? : SpanOrigin,
) -> Array[HoverTip] {
  let hits : Array[HoverTip] = []
  for h in hovers {
    let origin_ok = match origin {
      Some(o) => h.span.origin == o
      None => true
    }
    if origin_ok && h.span.contains_offset(offset) {
      hits.push(h)
    }
  }
  hits
}

///|
fn lower_ascii_str(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    let cp = ch.to_int()
    if cp >= 0x41 && cp <= 0x5a {
      buf.write_char((cp + 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Ranks how well `label` matches completion `partial` (ASCII case-insensitive):
/// - `Some(0)`: empty partial or exact match
/// - `Some(1)`: prefix match
/// - `Some(2)`: substring match
/// - `None`: no match
pub fn prefix_match_rank(label : String, partial : String) -> Int? {
  if partial.is_empty() {
    return Some(0)
  }
  let ll = lower_ascii_str(label)
  let pl = lower_ascii_str(partial)
  if ll == pl {
    Some(0)
  } else if ll.has_prefix(pl) {
    Some(1)
  } else if ll.contains(pl) { Some(2) } else { None }
}

///|
fn is_ident_cont_cu(cu : Int) -> Bool {
  (cu >= 0x61 && cu <= 0x7a) ||
  (cu >= 0x41 && cu <= 0x5a) ||
  (cu >= 0x30 && cu <= 0x39) ||
  cu == 0x5f
}

///|
/// Extracts the ASCII identifier prefix immediately preceding UTF-16 `offset`
/// in `s`, clamping `offset` into `[0, s.length()]`.
pub fn ident_prefix_at(s : String, offset : Int) -> TextSlice {
  let len = s.length()
  let end = if offset < 0 {
    0
  } else if offset > len { len } else { offset }
  let mut start = end
  while start > 0 && is_ident_cont_cu(s.code_unit_at(start - 1).to_int()) {
    start = start - 1
  }
  { start, end, text: s.clamped_view(start~, end~).to_owned(), }
}

///|
/// Finds the first closed double-quoted string literal (`"..."`) in `raw`,
/// skipping single-quoted character literals and respecting backslash escapes.
/// Returns the inner unquoted UTF-16 span `[start, end)` and exact raw slice.
pub fn first_quoted_arg_span(raw : String) -> TextSlice? {
  let len = raw.length()
  let mut i : Int = 0
  while i < len {
    let cu = raw.code_unit_at(i).to_int()
    if cu == 0x27 {
      i = scan_quoted(raw, i, 0x27, allow_interp=false)
      continue
    }
    if cu == 0x22 {
      let inner_start = i + 1
      let mut j = inner_start
      while j < len {
        let jc = raw.code_unit_at(j).to_int()
        if jc == 0x5c {
          if j + 1 >= len {
            return None
          }
          j = j + 2
        } else if jc == 0x22 {
          return Some(
            {
              start: inner_start,
              end: j,
              text: raw.clamped_view(start=inner_start, end=j).to_owned(),
            },
          )
        } else {
          j = j + 1
        }
      }
      return None
    }
    i = i + 1
  }
  None
}
