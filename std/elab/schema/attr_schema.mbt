///|
/// Raw attribute argument parsed from attribute syntax, preserving exact
/// provenance-anchored spans. Bare identifiers and literals emit `Pos`;
/// `AttrSchema::parse` resolves whether a `Pos` matches a flag or positional slot.
#derive(Eq, Debug)
pub(all) enum AttrArg {
  Pos(raw~ : String, span~ : @elab.Span)
  Kv(key~ : String, key_span~ : @elab.Span, val~ : String, val_span~ : @elab.Span)
}

///|
pub extend AttrArg with Eq::{equal, not_equal}

///|
pub extend AttrArg with Debug::{to_repr}

///|
/// Expected value kind for an attribute positional slot or named key.
#derive(Eq, Debug)
pub(all) enum AttrValueKind {
  Str
  Bool
  PosInt
  NonNegInt
  SignedInt
  Enum(choices~ : Array[String])
  FieldRef
  CsvList
}

///|
pub extend AttrValueKind with Eq::{equal, not_equal}

///|
pub extend AttrValueKind with Debug::{to_repr}

///|
/// Schema specification for a single positional slot, bare flag, or named key.
#derive(Eq, Debug)
pub(all) struct AttrKeySpec {
  name : String
  kind : AttrValueKind
  required : Bool
  repeatable : Bool
  aliases : Array[String]
  doc : String
}

///|
pub extend AttrKeySpec with Eq::{equal, not_equal}

///|
pub extend AttrKeySpec with Debug::{to_repr}

///|
/// Constructs an `AttrKeySpec` with sensible defaults.
pub fn AttrKeySpec::new(
  name : String,
  kind : AttrValueKind,
  required~ : Bool = false,
  repeatable~ : Bool = false,
  aliases~ : Array[String] = [],
  doc~ : String = "",
) -> AttrKeySpec {
  { name, kind, required, repeatable, aliases, doc, }
}

///|
/// Declarative schema for a `#@pkg.attr(...)` attribute's argument list.
#derive(Eq, Debug)
pub(all) struct AttrSchema {
  name : String
  pos : Array[AttrKeySpec]
  flags : Array[AttrKeySpec]
  keys : Array[AttrKeySpec]
  allow_extra : Bool
}

///|
pub extend AttrSchema with Eq::{equal, not_equal}

///|
pub extend AttrSchema with Debug::{to_repr}

///|
/// Constructs an `AttrSchema` with optional positional slots, bare flags,
/// named key specs, and `allow_extra` passthrough for dynamic keys.
pub fn AttrSchema::new(
  name : String,
  pos~ : Array[AttrKeySpec] = [],
  flags~ : Array[AttrKeySpec] = [],
  keys~ : Array[AttrKeySpec] = [],
  allow_extra~ : Bool = false,
) -> AttrSchema {
  { name, pos, flags, keys, allow_extra, }
}

///|
priv struct ParsedAttrEntry {
  spec : AttrKeySpec
  raw_val : String
  decoded_val : String
  val_span : @elab.Span
  inner_span : @elab.Span
  key_span : @elab.Span?
  is_pos : Bool
}

///|
priv struct ParsedAttrFlag {
  spec : AttrKeySpec
  span : @elab.Span
}

///|
/// Validated attribute arguments produced by `AttrSchema::parse`, preserving
/// provenance-anchored spans for diagnostics, hovers, symbol refs, and semantic
/// tokens.
struct ParsedAttr {
  schema : AttrSchema
  entries : Array[ParsedAttrEntry]
  flags : Array[ParsedAttrFlag]
  extras : Array[AttrArg]
}

///|
fn is_attr_ws_cu(cu : Int) -> Bool {
  cu == 0x20 || cu == 0x09 || cu == 0x0a || cu == 0x0d
}

///|
fn trim_span(raw : String, start : Int, end : Int) -> (Int, Int) {
  let mut s = start
  let mut e = end
  while s < e && is_attr_ws_cu(raw.code_unit_at(s).to_int()) {
    s = s + 1
  }
  while e > s && is_attr_ws_cu(raw.code_unit_at(e - 1).to_int()) {
    e = e - 1
  }
  (s, e)
}

///|
fn matching_close_cu(open_cu : Int) -> Int {
  match open_cu {
    0x28 => 0x29
    0x5b => 0x5d
    0x7b => 0x7d
    _ => 0
  }
}

///|
fn is_top_level_assign_eq(
  raw : String,
  seg_start : Int,
  seg_end : Int,
  i : Int,
) -> Bool {
  if raw.code_unit_at(i).to_int() != 0x3d {
    return false
  }
  if i > seg_start {
    let prev = raw.code_unit_at(i - 1).to_int()
    if prev == 0x3d || prev == 0x21 || prev == 0x3c || prev == 0x3e {
      return false
    }
  }
  if i + 1 < seg_end {
    let next = raw.code_unit_at(i + 1).to_int()
    if next == 0x3d || next == 0x3e {
      return false
    }
  }
  true
}

///|
fn find_top_level_eq_strict(raw : String, start : Int, end : Int) -> Int? {
  let mut depth : Int = 0
  let mut i = start
  while i < end {
    let cu = raw.code_unit_at(i).to_int()
    if cu == 0x22 || cu == 0x27 {
      let mut j = i + 1
      while j < end {
        let jc = raw.code_unit_at(j).to_int()
        if jc == 0x5c && j + 1 < end {
          j = j + 2
        } else if jc == cu {
          j = j + 1
          break
        } else {
          j = j + 1
        }
      }
      i = j
      continue
    }
    if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if depth == 0 && is_top_level_assign_eq(raw, start, end, i) {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
fn push_strict_attr_arg(
  out : Array[AttrArg],
  raw : String,
  base_span : @elab.Span,
  raw_start : Int,
  raw_end : Int,
) -> Unit raise @elab.ElabFail {
  let (s, e) = trim_span(raw, raw_start, raw_end)
  if s >= e {
    return
  }
  match find_top_level_eq_strict(raw, s, e) {
    Some(eq_idx) => {
      let (ks, ke) = trim_span(raw, s, eq_idx)
      if ks >= ke {
        raise @elab.ElabFail::error(
          "missing key before '='",
          span=base_span.subspan(s, eq_idx + 1),
        )
      }
      let key = raw.clamped_view(start=ks, end=ke).to_owned()
      let (vs, ve) = trim_span(raw, eq_idx + 1, e)
      if vs >= ve {
        raise @elab.ElabFail::error(
          "missing value after '=' for key '\{key}'",
          span=base_span.subspan(eq_idx, e),
        )
      }
      let val = raw.clamped_view(start=vs, end=ve).to_owned()
      out.push(
        Kv(
          key~,
          key_span=base_span.subspan(ks, ke),
          val~,
          val_span=base_span.subspan(vs, ve),
        ),
      )
    }
    None => {
      let slice = raw.clamped_view(start=s, end=e).to_owned()
      out.push(Pos(raw=slice, span=base_span.subspan(s, e)))
    }
  }
}

///|
/// Strictly parses comma-separated attribute arguments from `stx`, preserving
/// exact provenance-anchored UTF-16 spans, respecting `\"` and `\\` escapes,
/// and rejecting unbalanced delimiters and unterminated string/char literals.
pub fn parse_attr_args(stx : @elab.Syntax) -> Array[AttrArg] raise @elab.ElabFail {
  let raw = stx.raw
  let base_span = stx.span
  let out : Array[AttrArg] = []
  let len = raw.length()
  let stack : Array[(Int, Int)] = []
  let mut seg_start : Int = 0
  let mut i : Int = 0
  while i < len {
    let cu = raw.code_unit_at(i).to_int()
    if cu == 0x22 || cu == 0x27 {
      let quote_start = i
      let mut j = i + 1
      let mut closed = false
      while j < len {
        let jc = raw.code_unit_at(j).to_int()
        if jc == 0x5c {
          if j + 1 >= len {
            let what = if cu == 0x22 {
              "unterminated string literal"
            } else {
              "unterminated character literal"
            }
            raise @elab.ElabFail::error(
              what,
              span=base_span.subspan(quote_start, len),
            )
          }
          j = j + 2
        } else if jc == cu {
          j = j + 1
          closed = true
          break
        } else {
          j = j + 1
        }
      }
      if !closed {
        let what = if cu == 0x22 {
          "unterminated string literal"
        } else {
          "unterminated character literal"
        }
        raise @elab.ElabFail::error(what, span=base_span.subspan(quote_start, len))
      }
      i = j
      continue
    }
    if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      stack.push((matching_close_cu(cu), i))
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if stack.is_empty() {
        raise @elab.ElabFail::error(
          "unexpected closing delimiter",
          span=base_span.subspan(i, i + 1),
        )
      }
      let (expected, _) = stack.pop().unwrap()
      if expected != cu {
        raise @elab.ElabFail::error(
          "mismatched closing delimiter",
          span=base_span.subspan(i, i + 1),
        )
      }
    } else if cu == 0x2c && stack.is_empty() {
      push_strict_attr_arg(out, raw, base_span, seg_start, i)
      seg_start = i + 1
    }
    i = i + 1
  }
  if !stack.is_empty() {
    let (_, open_pos) = stack[stack.length() - 1]
    raise @elab.ElabFail::error(
      "unclosed delimiter",
      span=base_span.subspan(open_pos, open_pos + 1),
    )
  }
  push_strict_attr_arg(out, raw, base_span, seg_start, len)
  out
}

///|
fn spec_matches_name(spec : AttrKeySpec, name : String) -> Bool {
  if spec.name == name {
    return true
  }
  for a in spec.aliases {
    if a == name {
      return true
    }
  }
  false
}

///|
fn find_spec_in(specs : Array[AttrKeySpec], name : String) -> AttrKeySpec? {
  for s in specs {
    if spec_matches_name(s, name) {
      return Some(s)
    }
  }
  None
}

///|
fn canonical_spec_name(schema : AttrSchema, name : String) -> String {
  match find_spec_in(schema.keys, name) {
    Some(s) => s.name
    None =>
      match find_spec_in(schema.pos, name) {
        Some(s) => s.name
        None =>
          match find_spec_in(schema.flags, name) {
            Some(s) => s.name
            None => name
          }
      }
  }
}

///|
fn is_quoted_double(raw : String) -> Bool {
  raw.length() >= 2 &&
  raw.code_unit_at(0).to_int() == 0x22 &&
  raw.code_unit_at(raw.length() - 1).to_int() == 0x22
}

///|
fn shrink_quoted_span(span : @elab.Span) -> @elab.Span {
  if span.end - span.start >= 2 {
    { origin: span.origin, start: span.start + 1, end: span.end - 1, }
  } else {
    span
  }
}

///|
fn decode_str_value(val : String, val_span : @elab.Span, label : String) -> (
  String,
  @elab.Span,
) raise @elab.ElabFail {
  if val.length() >= 1 && val.code_unit_at(0).to_int() == 0x22 {
    match @elab.unescape_string_lit(val) {
      Some(s) => (s, shrink_quoted_span(val_span))
      None =>
        raise @elab.ElabFail::error(
          "invalid string literal for '\{label}'",
          span=val_span,
        )
    }
  } else {
    (val, val_span)
  }
}

///|
fn fields_from_decl(target : @elab.DeclView?) -> Array[@elab.FieldView] {
  match target {
    Some(Struct(s)) => s.fields
    _ => []
  }
}

///|
fn target_item_info(target : @elab.DeclView?) -> (String, String, Array[@elab.FieldView]) {
  match target {
    Some(Struct(s)) => (s.pkg, s.name, s.fields)
    Some(d) => (d.pkg(), d.name(), [])
    None => ("", "", [])
  }
}

///|
fn has_field_named(fields : Array[@elab.FieldView], name : String) -> Bool {
  for f in fields {
    if f.name == name {
      return true
    }
  }
  false
}

///|
fn find_field_named(fields : Array[@elab.FieldView], name : String) -> @elab.FieldView? {
  for f in fields {
    if f.name == name {
      return Some(f)
    }
  }
  None
}

///|
fn validate_attr_entry(
  spec : AttrKeySpec,
  val : String,
  val_span : @elab.Span,
  key_span : @elab.Span?,
  is_pos : Bool,
  fields : Array[@elab.FieldView],
) -> ParsedAttrEntry raise @elab.ElabFail {
  match spec.kind {
    Str | CsvList => {
      let (decoded, inner_span) = decode_str_value(val, val_span, spec.name)
      {
        spec,
        raw_val: val,
        decoded_val: decoded,
        val_span,
        inner_span,
        key_span,
        is_pos,
      }
    }
    Bool =>
      match @elab.parse_bool_lit(val) {
        Some(_) =>
          {
            spec,
            raw_val: val,
            decoded_val: val.trim().to_owned(),
            val_span,
            inner_span: val_span,
            key_span,
            is_pos,
          }
        None =>
          raise @elab.ElabFail::error(
            "expected 'true' or 'false' for '\{spec.name}', got '\{val}'",
            span=val_span,
          )
      }
    PosInt =>
      match @elab.parse_positive_int(val) {
        Some(_) =>
          {
            spec,
            raw_val: val,
            decoded_val: val.trim().to_owned(),
            val_span,
            inner_span: val_span,
            key_span,
            is_pos,
          }
        None =>
          raise @elab.ElabFail::error(
            "expected positive integer for '\{spec.name}', got '\{val}'",
            span=val_span,
          )
      }
    NonNegInt =>
      match @elab.parse_non_neg_int(val) {
        Some(_) =>
          {
            spec,
            raw_val: val,
            decoded_val: val.trim().to_owned(),
            val_span,
            inner_span: val_span,
            key_span,
            is_pos,
          }
        None =>
          raise @elab.ElabFail::error(
            "expected non-negative integer for '\{spec.name}', got '\{val}'",
            span=val_span,
          )
      }
    SignedInt =>
      match @elab.parse_signed_i32(val) {
        Some(_) =>
          {
            spec,
            raw_val: val,
            decoded_val: val.trim().to_owned(),
            val_span,
            inner_span: val_span,
            key_span,
            is_pos,
          }
        None =>
          raise @elab.ElabFail::error(
            "expected signed 32-bit integer for '\{spec.name}', got '\{val}'",
            span=val_span,
          )
      }
    Enum(choices~) => {
      let (decoded, inner_span) = decode_str_value(val, val_span, spec.name)
      if !choices.contains(decoded) {
        raise @elab.ElabFail::error(
          "invalid value '\{decoded}' for '\{spec.name}' (expected one of: \{choices.join(", ")})",
          span=val_span,
        )
      }
      {
        spec,
        raw_val: val,
        decoded_val: decoded,
        val_span,
        inner_span,
        key_span,
        is_pos,
      }
    }
    FieldRef => {
      let (decoded, inner_span) = decode_str_value(val, val_span, spec.name)
      if decoded.is_empty() {
        raise @elab.ElabFail::error(
          "field name for '\{spec.name}' cannot be empty",
          span=val_span,
        )
      }
      if !fields.is_empty() && !has_field_named(fields, decoded) {
        raise @elab.ElabFail::error(
          "unknown field '\{decoded}' for '\{spec.name}'",
          span=val_span,
        )
      }
      {
        spec,
        raw_val: val,
        decoded_val: decoded,
        val_span,
        inner_span,
        key_span,
        is_pos,
      }
    }
  }
}

///|
/// Parses and validates `stx` against this schema.
///
/// Span contract:
/// - `ParsedAttr::value_span` / `value_spans` and validation diagnostics report
///   the full value span (including surrounding quotes).
/// - `FieldRef` hovers, semantic tokens, and `SymbolRef` entries report the
///   inner unquoted span.
pub fn AttrSchema::parse(
  self : AttrSchema,
  stx : @elab.Syntax,
  target? : @elab.DeclView,
  fields~ : Array[@elab.FieldView] = [],
) -> ParsedAttr raise @elab.ElabFail {
  let eff_fields = if !fields.is_empty() {
    fields
  } else {
    fields_from_decl(target)
  }
  let args = parse_attr_args(stx)
  let entries : Array[ParsedAttrEntry] = []
  let flags : Array[ParsedAttrFlag] = []
  let extras : Array[AttrArg] = []
  let seen_keys : Map[String, Bool] = Map([])
  let seen_flags : Map[String, Bool] = Map([])
  let mut pos_idx : Int = 0
  for arg in args {
    match arg {
      Pos(raw=item_raw, span~) => {
        let is_quoted = is_quoted_double(item_raw)
        let unquoted = if is_quoted {
          match @elab.unescape_string_lit(item_raw) {
            Some(s) => s
            None => item_raw
          }
        } else {
          item_raw
        }
        let flag_match = if !is_quoted {
          find_spec_in(self.flags, item_raw)
        } else if pos_idx >= self.pos.length() {
          find_spec_in(self.flags, unquoted)
        } else {
          None
        }
        match flag_match {
          Some(fspec) => {
            if seen_flags.contains(fspec.name) && !fspec.repeatable {
              raise @elab.ElabFail::error(
                "duplicate flag '\{fspec.name}' in #@\{self.name}",
                span~,
              )
            }
            seen_flags[fspec.name] = true
            flags.push({ spec: fspec, span, })
          }
          None =>
            if pos_idx < self.pos.length() {
              let pspec = self.pos[pos_idx]
              pos_idx = pos_idx + 1
              let entry = validate_attr_entry(
                pspec,
                item_raw,
                span,
                None,
                true,
                eff_fields,
              )
              seen_keys[pspec.name] = true
              entries.push(entry)
            } else if self.allow_extra {
              extras.push(arg)
            } else {
              raise @elab.ElabFail::error(
                "unexpected positional argument '\{item_raw}' in #@\{self.name}",
                span~,
              )
            }
        }
      }
      Kv(key~, key_span~, val~, val_span~) =>
        match find_spec_in(self.keys, key) {
          Some(kspec) => {
            if !kspec.repeatable && seen_keys.contains(kspec.name) {
              raise @elab.ElabFail::error(
                "duplicate option '\{kspec.name}' in #@\{self.name}",
                span=key_span,
              )
            }
            let entry = validate_attr_entry(
              kspec,
              val,
              val_span,
              Some(key_span),
              false,
              eff_fields,
            )
            seen_keys[kspec.name] = true
            entries.push(entry)
          }
          None =>
            if self.allow_extra {
              extras.push(arg)
            } else {
              raise @elab.ElabFail::error(
                "unknown option '\{key}' in #@\{self.name}",
                span=key_span,
              )
            }
        }
    }
  }
  let full_span = stx.span.subspan(0, stx.raw.length())
  for pspec in self.pos {
    if pspec.required && !seen_keys.contains(pspec.name) {
      raise @elab.ElabFail::error(
        "missing required positional argument '\{pspec.name}' in #@\{self.name}",
        span=full_span,
      )
    }
  }
  for kspec in self.keys {
    if kspec.required && !seen_keys.contains(kspec.name) {
      raise @elab.ElabFail::error(
        "missing required option '\{kspec.name}' in #@\{self.name}",
        span=full_span,
      )
    }
  }
  { schema: self, entries, flags, extras, }
}

///|
/// Returns the first decoded string value for `key` (or any of its aliases).
pub fn ParsedAttr::get_str(self : ParsedAttr, key : String) -> String? {
  let canon = canonical_spec_name(self.schema, key)
  for e in self.entries {
    if e.spec.name == canon {
      return Some(e.decoded_val)
    }
  }
  None
}

///|
/// Returns all decoded string values for `key` (in source order; useful for
/// repeatable keys such as diagnostic `note`/`help`).
pub fn ParsedAttr::get_strs(self : ParsedAttr, key : String) -> Array[String] {
  let canon = canonical_spec_name(self.schema, key)
  let out : Array[String] = []
  for e in self.entries {
    if e.spec.name == canon {
      out.push(e.decoded_val)
    }
  }
  out
}

///|
/// Returns the parsed boolean value for `key`, if present and valid.
pub fn ParsedAttr::get_bool(self : ParsedAttr, key : String) -> Bool? {
  match self.get_str(key) {
    Some(s) => @elab.parse_bool_lit(s)
    None => None
  }
}

///|
/// Returns the parsed signed 32-bit integer value for `key`, if present and valid.
pub fn ParsedAttr::get_int(self : ParsedAttr, key : String) -> Int? {
  match self.get_str(key) {
    Some(s) => @elab.parse_signed_i32(s)
    None => None
  }
}

///|
fn split_csv_entry(raw_val : String, decoded_val : String) -> Array[String] {
  let trimmed_raw = raw_val.trim().to_owned()
  let source = if trimmed_raw.length() >= 2 &&
    trimmed_raw.code_unit_at(0).to_int() == 0x5b &&
    trimmed_raw.code_unit_at(trimmed_raw.length() - 1).to_int() == 0x5d {
    trimmed_raw.clamped_view(start=1, end=trimmed_raw.length() - 1).to_owned()
  } else {
    decoded_val
  }
  let out : Array[String] = []
  for item in @elab.split_csv_args(source) {
    if is_quoted_double(item) {
      match @elab.unescape_string_lit(item) {
        Some(s) => out.push(s)
        None => out.push(item)
      }
    } else {
      out.push(item)
    }
  }
  out
}

///|
/// Returns comma-separated items for `key`, supporting quoted strings,
/// bracketed lists `[a, b]`, and repeatable entries.
pub fn ParsedAttr::get_csv(self : ParsedAttr, key : String) -> Array[String] {
  let canon = canonical_spec_name(self.schema, key)
  let out : Array[String] = []
  for e in self.entries {
    if e.spec.name == canon {
      for item in split_csv_entry(e.raw_val, e.decoded_val) {
        out.push(item)
      }
    }
  }
  out
}

///|
/// Returns `true` when bare flag `name` (or any of its aliases) was present.
pub fn ParsedAttr::has_flag(self : ParsedAttr, name : String) -> Bool {
  let canon = canonical_spec_name(self.schema, name)
  for f in self.flags {
    if f.spec.name == canon {
      return true
    }
  }
  false
}

///|
/// Returns unparsed extra arguments preserved when `allow_extra` is `true`.
pub fn ParsedAttr::extras(self : ParsedAttr) -> Array[AttrArg] {
  self.extras.copy()
}

///|
/// Returns the full value span (including quotes) for the first occurrence of
/// `key`.
pub fn ParsedAttr::value_span(self : ParsedAttr, key : String) -> @elab.Span? {
  let canon = canonical_spec_name(self.schema, key)
  for e in self.entries {
    if e.spec.name == canon {
      return Some(e.val_span)
    }
  }
  None
}

///|
/// Returns full value spans (including quotes) for all occurrences of `key`
/// (in source order; useful for repeatable keys).
pub fn ParsedAttr::value_spans(self : ParsedAttr, key : String) -> Array[@elab.Span] {
  let canon = canonical_spec_name(self.schema, key)
  let out : Array[@elab.Span] = []
  for e in self.entries {
    if e.spec.name == canon {
      out.push(e.val_span)
    }
  }
  out
}

///|
fn attr_kind_label(kind : AttrValueKind) -> String {
  match kind {
    Str => "String"
    Bool => "Bool"
    PosInt => "Int (> 0)"
    NonNegInt => "Int (>= 0)"
    SignedInt => "Int32"
    Enum(choices~) => choices.join(" | ")
    FieldRef => "field name"
    CsvList => "comma-separated list"
  }
}

///|
fn entry_value_token(e : ParsedAttrEntry) -> @elab.SemanticToken {
  match e.spec.kind {
    Str | CsvList => @elab.SemanticToken::string(e.val_span)
    Bool => @elab.SemanticToken::keyword(e.val_span)
    PosInt | NonNegInt | SignedInt => @elab.SemanticToken::number(e.val_span)
    Enum(..) => @elab.SemanticToken::enum_member(e.val_span)
    FieldRef => @elab.SemanticToken::property(e.inner_span)
  }
}

///|
/// Emits LSP semantic tokens for all recognized flags, keys, and values.
pub fn ParsedAttr::semantic_tokens(self : ParsedAttr) -> Array[@elab.SemanticToken] {
  let out : Array[@elab.SemanticToken] = []
  for f in self.flags {
    out.push(@elab.SemanticToken::enum_member(f.span))
  }
  for e in self.entries {
    if !e.is_pos {
      if e.key_span is Some(ks) {
        out.push(@elab.SemanticToken::property(ks))
      }
    }
    out.push(entry_value_token(e))
  }
  out
}

///|
fn format_spec_hover(spec : AttrKeySpec, is_flag : Bool) -> String {
  let header = if is_flag {
    "**`\{spec.name}`** *(flag)*"
  } else {
    "**`\{spec.name}`** : `\{attr_kind_label(spec.kind)}`"
  }
  if spec.doc.is_empty() {
    header
  } else {
    "\{header}\n\n\{spec.doc}"
  }
}

///|
/// Emits LSP hover entries for flags, keys, and `FieldRef` values (using the
/// inner unquoted span for `FieldRef` values).
pub fn ParsedAttr::hovers(
  self : ParsedAttr,
  target? : @elab.DeclView,
  fields~ : Array[@elab.FieldView] = [],
) -> Array[@elab.HoverTip] {
  let eff_fields = if !fields.is_empty() {
    fields
  } else {
    fields_from_decl(target)
  }
  let out : Array[@elab.HoverTip] = []
  for f in self.flags {
    out.push(@elab.HoverTip::new(f.span, format_spec_hover(f.spec, true)))
  }
  for e in self.entries {
    if !e.is_pos {
      if e.key_span is Some(ks) {
        out.push(@elab.HoverTip::new(ks, format_spec_hover(e.spec, false)))
      }
    }
    match e.spec.kind {
      FieldRef =>
        match find_field_named(eff_fields, e.decoded_val) {
          Some(f) =>
            out.push(
              @elab.HoverTip::new(
                e.inner_span,
                "```moonbit\n\{f.name} : \{f.ty.to_source()}\n```",
              ),
            )
          None => ()
        }
      _ =>
        if e.is_pos && !e.spec.doc.is_empty() {
          out.push(
            @elab.HoverTip::new(e.inner_span, format_spec_hover(e.spec, false)),
          )
        }
    }
  }
  out
}

///|
/// Emits declarative `SymbolRef` entries for all `FieldRef` values using inner
/// unquoted spans.
pub fn ParsedAttr::symbol_refs(
  self : ParsedAttr,
  target? : @elab.DeclView,
  target_pkg~ : String = "",
  target_item~ : String = "",
  fields~ : Array[@elab.FieldView] = [],
) -> Array[@elab.SymbolRef] {
  let (t_pkg, t_item, t_fields) = target_item_info(target)
  let pkg = if !target_pkg.is_empty() { target_pkg } else { t_pkg }
  let item = if !target_item.is_empty() { target_item } else { t_item }
  let eff_fields = if !fields.is_empty() { fields } else { t_fields }
  let out : Array[@elab.SymbolRef] = []
  if item.is_empty() {
    return out
  }
  for e in self.entries {
    if e.spec.kind is FieldRef {
      if eff_fields.is_empty() || has_field_named(eff_fields, e.decoded_val) {
        out.push(
          @elab.SymbolRef::new(
            e.inner_span,
            item,
            target_pkg=pkg,
            target_member=e.decoded_val,
            kind="field",
          ),
        )
      }
    }
  }
  out
}

///|
/// Records all hovers, semantic tokens, and symbol refs derived from this
/// `ParsedAttr` into a `DeclCtx`.
pub fn ParsedAttr::record_ide(
  self : ParsedAttr,
  ctx : @elab.DeclCtx,
  target? : @elab.DeclView,
) -> Unit {
  for tok in self.semantic_tokens() {
    ctx.record_semtok(tok)
  }
  for tip in self.hovers(target?) {
    ctx.record_hover(tip)
  }
  for sym in self.symbol_refs(target?) {
    ctx.record_symref(sym)
  }
}

///|
/// Tolerant single-segment representation for cursor-time IDE recovery.
priv struct PartialAttrSeg {
  seg_start : Int
  seg_end : Int
  has_eq : Bool
  eq_pos : Int
  key : String
  key_start : Int
  key_end : Int
  val_start : Int
  val_end : Int
  val_in_quote : Bool
  val_inner_start : Int
  val_inner_end : Int
  val_raw_inner : String
}

///|
fn extract_partial_val_bounds(raw : String, vs : Int, ve : Int) -> (
  Bool,
  Int,
  Int,
  String,
) {
  let val_starts_quote = vs < ve && raw.code_unit_at(vs).to_int() == 0x22
  if val_starts_quote {
    let inner_start = vs + 1
    let mut inner_end = ve
    if ve > inner_start && raw.code_unit_at(ve - 1).to_int() == 0x22 {
      let mut backslashes = 0
      let mut k = ve - 2
      while k >= inner_start && raw.code_unit_at(k).to_int() == 0x5c {
        backslashes = backslashes + 1
        k = k - 1
      }
      if backslashes % 2 == 0 {
        inner_end = ve - 1
      }
    }
    let inner = if inner_start <= inner_end {
      raw.clamped_view(start=inner_start, end=inner_end).to_owned()
    } else {
      ""
    }
    (true, inner_start, inner_end, inner)
  } else {
    let inner = if vs <= ve {
      raw.clamped_view(start=vs, end=ve).to_owned()
    } else {
      ""
    }
    (false, vs, ve, inner)
  }
}

///|
fn parse_partial_attr_seg(
  raw : String,
  raw_start : Int,
  raw_end : Int,
) -> PartialAttrSeg {
  let (s, e) = trim_span(raw, raw_start, raw_end)
  match find_top_level_eq_strict(raw, s, e) {
    Some(eq_pos) => {
      let (ks, ke) = trim_span(raw, s, eq_pos)
      let key = if ks < ke {
        raw.clamped_view(start=ks, end=ke).to_owned()
      } else {
        ""
      }
      let (vs, ve) = trim_span(raw, eq_pos + 1, e)
      let (
        val_in_quote,
        val_inner_start,
        val_inner_end,
        val_raw_inner,
      ) = extract_partial_val_bounds(raw, vs, ve)
      {
        seg_start: raw_start,
        seg_end: raw_end,
        has_eq: true,
        eq_pos,
        key,
        key_start: ks,
        key_end: ke,
        val_start: vs,
        val_end: ve,
        val_in_quote,
        val_inner_start,
        val_inner_end,
        val_raw_inner,
      }
    }
    None => {
      let text = if s < e {
        raw.clamped_view(start=s, end=e).to_owned()
      } else {
        ""
      }
      let (
        val_in_quote,
        val_inner_start,
        val_inner_end,
        val_raw_inner,
      ) = extract_partial_val_bounds(raw, s, e)
      {
        seg_start: raw_start,
        seg_end: raw_end,
        has_eq: false,
        eq_pos: -1,
        key: text,
        key_start: s,
        key_end: e,
        val_start: s,
        val_end: e,
        val_in_quote,
        val_inner_start,
        val_inner_end,
        val_raw_inner,
      }
    }
  }
}

///|
fn scan_partial_attr_segs(raw : String) -> Array[PartialAttrSeg] {
  let out : Array[PartialAttrSeg] = []
  let len = raw.length()
  let mut depth : Int = 0
  let mut seg_start : Int = 0
  let mut i : Int = 0
  while i < len {
    let cu = raw.code_unit_at(i).to_int()
    if cu == 0x22 || cu == 0x27 {
      let mut j = i + 1
      while j < len {
        let jc = raw.code_unit_at(j).to_int()
        if jc == 0x5c && j + 1 < len {
          j = j + 2
        } else if jc == cu {
          j = j + 1
          break
        } else {
          j = j + 1
        }
      }
      i = j
      continue
    }
    if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if cu == 0x2c && depth == 0 {
      out.push(parse_partial_attr_seg(raw, seg_start, i))
      seg_start = i + 1
    }
    i = i + 1
  }
  out.push(parse_partial_attr_seg(raw, seg_start, len))
  out
}

///|
fn partial_value_completions(
  spec : AttrKeySpec,
  partial : String,
  fields : Array[@elab.FieldView],
  replace_span : @elab.Span,
) -> Array[@elab.Completion] {
  let out : Array[@elab.Completion] = []
  match spec.kind {
    Bool =>
      for choice in ["true", "false"] {
        if @elab.prefix_match_rank(choice, partial) is Some(rank) {
          out.push(
            @elab.Completion::new(
              choice,
              kind="keyword",
              detail="Bool",
              sort_priority=rank * 10,
              replace_span~,
            ),
          )
        }
      }
    Enum(choices~) =>
      for choice in choices {
        if @elab.prefix_match_rank(choice, partial) is Some(rank) {
          out.push(
            @elab.Completion::new(
              choice,
              kind="enum_member",
              detail=spec.name,
              sort_priority=rank * 10,
              replace_span~,
            ),
          )
        }
      }
    FieldRef =>
      for f in fields {
        if @elab.prefix_match_rank(f.name, partial) is Some(rank) {
          out.push(
            @elab.Completion::new(
              f.name,
              kind="field",
              detail=f.ty.to_source(),
              sort_priority=rank * 10,
              replace_span~,
            ),
          )
        }
      }
    _ => ()
  }
  out
}

///|
fn partial_key_flag_completions(
  schema : AttrSchema,
  partial : String,
  used_keys : Map[String, Bool],
  used_flags : Map[String, Bool],
  replace_span : @elab.Span,
) -> Array[@elab.Completion] {
  let out : Array[@elab.Completion] = []
  for kspec in schema.keys {
    if !kspec.repeatable && used_keys.contains(kspec.name) {
      continue
    }
    if @elab.prefix_match_rank(kspec.name, partial) is Some(rank) {
      out.push(
        @elab.Completion::new(
          kspec.name,
          kind="property",
          detail=attr_kind_label(kspec.kind),
          insert_text="\{kspec.name}=",
          documentation=kspec.doc,
          sort_priority=rank * 10,
          replace_span~,
        ),
      )
    }
  }
  for fspec in schema.flags {
    if !fspec.repeatable && used_flags.contains(fspec.name) {
      continue
    }
    if @elab.prefix_match_rank(fspec.name, partial) is Some(rank) {
      out.push(
        @elab.Completion::new(
          fspec.name,
          kind="enum_member",
          detail="flag",
          documentation=fspec.doc,
          sort_priority=rank * 10 + 5,
          replace_span~,
        ),
      )
    }
  }
  out
}

///|
fn partial_value_token(
  kind : AttrValueKind,
  seg : PartialAttrSeg,
  base_span : @elab.Span,
) -> @elab.SemanticToken {
  match kind {
    Str | CsvList =>
      @elab.SemanticToken::string(base_span.subspan(seg.val_start, seg.val_end))
    Bool =>
      @elab.SemanticToken::keyword(base_span.subspan(seg.val_start, seg.val_end))
    PosInt | NonNegInt | SignedInt =>
      @elab.SemanticToken::number(base_span.subspan(seg.val_start, seg.val_end))
    Enum(..) =>
      @elab.SemanticToken::enum_member(base_span.subspan(seg.val_start, seg.val_end))
    FieldRef =>
      @elab.SemanticToken::property(
        base_span.subspan(seg.val_inner_start, seg.val_inner_end),
      )
  }
}

///|
fn partial_match_flag(
  schema : AttrSchema,
  seg : PartialAttrSeg,
  pos_idx : Int,
) -> AttrKeySpec? {
  if !seg.val_in_quote {
    find_spec_in(schema.flags, seg.key)
  } else if pos_idx >= schema.pos.length() {
    find_spec_in(schema.flags, seg.val_raw_inner)
  } else {
    None
  }
}

///|
fn partial_ide_tokens(
  schema : AttrSchema,
  segs : Array[PartialAttrSeg],
  base_span : @elab.Span,
) -> Array[@elab.SemanticToken] {
  let out : Array[@elab.SemanticToken] = []
  let mut pos_idx : Int = 0
  for seg in segs {
    if seg.has_eq {
      if seg.key_start < seg.key_end &&
        find_spec_in(schema.keys, seg.key) is Some(kspec) {
        out.push(
          @elab.SemanticToken::property(
            base_span.subspan(seg.key_start, seg.key_end),
          ),
        )
        if seg.val_start < seg.val_end {
          out.push(partial_value_token(kspec.kind, seg, base_span))
        }
      }
    } else if seg.key_start < seg.key_end {
      if partial_match_flag(schema, seg, pos_idx) is Some(_) {
        out.push(
          @elab.SemanticToken::enum_member(
            base_span.subspan(seg.key_start, seg.key_end),
          ),
        )
      } else if pos_idx < schema.pos.length() {
        let pspec = schema.pos[pos_idx]
        pos_idx = pos_idx + 1
        out.push(partial_value_token(pspec.kind, seg, base_span))
      }
    }
  }
  out
}

///|
fn partial_ide_hovers(
  schema : AttrSchema,
  segs : Array[PartialAttrSeg],
  fields : Array[@elab.FieldView],
  base_span : @elab.Span,
) -> Array[@elab.HoverTip] {
  let out : Array[@elab.HoverTip] = []
  let mut pos_idx : Int = 0
  for seg in segs {
    if seg.has_eq {
      if seg.key_start < seg.key_end &&
        find_spec_in(schema.keys, seg.key) is Some(kspec) {
        out.push(
          @elab.HoverTip::new(
            base_span.subspan(seg.key_start, seg.key_end),
            format_spec_hover(kspec, false),
          ),
        )
        if kspec.kind is FieldRef &&
          seg.val_inner_start < seg.val_inner_end &&
          find_field_named(fields, seg.val_raw_inner) is Some(f) {
          out.push(
            @elab.HoverTip::new(
              base_span.subspan(seg.val_inner_start, seg.val_inner_end),
              "```moonbit\n\{f.name} : \{f.ty.to_source()}\n```",
            ),
          )
        }
      }
    } else if seg.key_start < seg.key_end {
      match partial_match_flag(schema, seg, pos_idx) {
        Some(fspec) =>
          out.push(
            @elab.HoverTip::new(
              base_span.subspan(seg.key_start, seg.key_end),
              format_spec_hover(fspec, true),
            ),
          )
        None =>
          if pos_idx < schema.pos.length() {
            let pspec = schema.pos[pos_idx]
            pos_idx = pos_idx + 1
            match pspec.kind {
              FieldRef =>
                if seg.val_inner_start < seg.val_inner_end &&
                  find_field_named(fields, seg.val_raw_inner) is Some(f) {
                  out.push(
                    @elab.HoverTip::new(
                      base_span.subspan(seg.val_inner_start, seg.val_inner_end),
                      "```moonbit\n\{f.name} : \{f.ty.to_source()}\n```",
                    ),
                  )
                }
              _ =>
                if !pspec.doc.is_empty() &&
                  seg.val_inner_start < seg.val_inner_end {
                  out.push(
                    @elab.HoverTip::new(
                      base_span.subspan(seg.val_inner_start, seg.val_inner_end),
                      format_spec_hover(pspec, false),
                    ),
                  )
                }
            }
          }
      }
    }
  }
  out
}

///|
fn partial_ide_symbol_refs(
  schema : AttrSchema,
  segs : Array[PartialAttrSeg],
  target_pkg : String,
  target_item : String,
  fields : Array[@elab.FieldView],
  base_span : @elab.Span,
) -> Array[@elab.SymbolRef] {
  let out : Array[@elab.SymbolRef] = []
  if target_item.is_empty() {
    return out
  }
  let mut pos_idx : Int = 0
  for seg in segs {
    if seg.has_eq {
      if find_spec_in(schema.keys, seg.key) is Some(kspec) &&
        kspec.kind is FieldRef &&
        !seg.val_raw_inner.is_empty() &&
        seg.val_inner_start < seg.val_inner_end &&
        (fields.is_empty() || has_field_named(fields, seg.val_raw_inner)) {
        out.push(
          @elab.SymbolRef::new(
            base_span.subspan(seg.val_inner_start, seg.val_inner_end),
            target_item,
            target_pkg~,
            target_member=seg.val_raw_inner,
            kind="field",
          ),
        )
      }
    } else if seg.key_start < seg.key_end {
      if partial_match_flag(schema, seg, pos_idx) is None &&
        pos_idx < schema.pos.length() {
        let pspec = schema.pos[pos_idx]
        pos_idx = pos_idx + 1
        if pspec.kind is FieldRef &&
          !seg.val_raw_inner.is_empty() &&
          seg.val_inner_start < seg.val_inner_end &&
          (fields.is_empty() || has_field_named(fields, seg.val_raw_inner)) {
          out.push(
            @elab.SymbolRef::new(
              base_span.subspan(seg.val_inner_start, seg.val_inner_end),
              target_item,
              target_pkg~,
              target_member=seg.val_raw_inner,
              kind="field",
            ),
          )
        }
      }
    }
  }
  out
}

///|
fn ide_site_raw_and_span(site : @elab.IdeSite) -> (String, @elab.Span) {
  if !site.parts.is_empty() {
    let idx = if site.cursor_part_idx >= 0 &&
      site.cursor_part_idx < site.parts.length() {
      site.cursor_part_idx
    } else {
      0
    }
    let part = site.parts[idx]
    (part.text, part.span_of(0, part.text.length()))
  } else {
    (site.raw_body, site.span)
  }
}

///|
/// Serves cursor-time completions, hovers, go-to-definition `SymbolRef`s, and
/// semantic tokens for this attribute schema. Uses a tolerant partial scanner
/// so mid-typing states (empty args, trailing commas, partial keys, empty
/// values, unclosed quotes) continue to provide full IDE feedback.
pub fn AttrSchema::ide(
  self : AttrSchema,
  _ctx : @elab.IdeCtx,
  site : @elab.IdeSite,
) -> @elab.IdeOut {
  let (raw, base_span) = ide_site_raw_and_span(site)
  let (target_pkg, target_item, fields) = target_item_info(site.target_decl)
  let len = raw.length()
  let cursor = if site.cursor_offset < 0 {
    0
  } else if site.cursor_offset > len { len } else { site.cursor_offset }
  let abs_cursor = match base_span.origin {
    Empty => cursor
    _ => base_span.start + cursor
  }
  let stx = @elab.Syntax::from_raw(raw, kind=AttrArgs, span=base_span)
  match site.query {
    SemanticTokens => {
      let toks = try {
        self.parse(stx, fields~).semantic_tokens()
      } catch {
        _ => partial_ide_tokens(self, scan_partial_attr_segs(raw), base_span)
      }
      @elab.IdeOut::empty().with_semantic_tokens(toks)
    }
    Hover => {
      let all_hovers = try {
        self.parse(stx, fields~).hovers(fields~)
      } catch {
        _ =>
          partial_ide_hovers(
            self,
            scan_partial_attr_segs(raw),
            fields,
            base_span,
          )
      }
      let hits = @elab.filter_hovers_at(all_hovers, abs_cursor)
      @elab.IdeOut::empty().with_hovers(hits)
    }
    Definition => {
      let all_refs = try {
        self.parse(stx, fields~).symbol_refs(target_pkg~, target_item~, fields~)
      } catch {
        _ =>
          partial_ide_symbol_refs(
            self,
            scan_partial_attr_segs(raw),
            target_pkg,
            target_item,
            fields,
            base_span,
          )
      }
      let hits : Array[@elab.SymbolRef] = []
      for r in all_refs {
        if r.span.contains_offset(abs_cursor) {
          hits.push(r)
        }
      }
      @elab.IdeOut::empty().with_symbol_refs(hits)
    }
    Complete(..) => {
      let segs = scan_partial_attr_segs(raw)
      let mut active_idx = segs.length() - 1
      for i, seg in segs {
        if seg.seg_start <= cursor && cursor <= seg.seg_end {
          active_idx = i
          break
        }
      }
      let used_keys : Map[String, Bool] = Map([])
      let used_flags : Map[String, Bool] = Map([])
      let mut active_pos_idx : Int = 0
      let mut pos_idx : Int = 0
      for i, seg in segs {
        if i == active_idx {
          active_pos_idx = pos_idx
          continue
        }
        if seg.has_eq {
          if find_spec_in(self.keys, seg.key) is Some(kspec) {
            used_keys[kspec.name] = true
          }
        } else if seg.key_start < seg.key_end {
          match partial_match_flag(self, seg, pos_idx) {
            Some(fspec) => used_flags[fspec.name] = true
            None =>
              if pos_idx < self.pos.length() {
                pos_idx = pos_idx + 1
              }
          }
        }
      }
      let active = segs[active_idx]
      let items = if active.has_eq && cursor > active.eq_pos {
        match find_spec_in(self.keys, active.key) {
          Some(kspec) =>
            if active.val_in_quote {
              if cursor > active.val_inner_end {
                []
              } else if cursor < active.val_inner_start {
                partial_value_completions(
                  kspec,
                  "",
                  fields,
                  base_span.subspan(cursor, cursor),
                )
              } else {
                let rs = active.val_inner_start
                let p = if rs <= cursor {
                  raw.clamped_view(start=rs, end=cursor).to_owned()
                } else {
                  ""
                }
                partial_value_completions(
                  kspec,
                  p,
                  fields,
                  base_span.subspan(rs, cursor),
                )
              }
            } else {
              let rs = if active.val_start <= cursor &&
                active.val_start < active.val_end {
                active.val_start
              } else {
                cursor
              }
              let rend = if cursor < rs { rs } else { cursor }
              let p = if rs <= rend {
                raw.clamped_view(start=rs, end=rend).to_owned()
              } else {
                ""
              }
              partial_value_completions(
                kspec,
                p,
                fields,
                base_span.subspan(rs, rend),
              )
            }
          None => []
        }
      } else if !active.has_eq && active.val_in_quote {
        if active_pos_idx < self.pos.length() {
          let pspec = self.pos[active_pos_idx]
          if cursor > active.val_inner_end {
            []
          } else if cursor < active.val_inner_start {
            partial_value_completions(
              pspec,
              "",
              fields,
              base_span.subspan(cursor, cursor),
            )
          } else {
            let rs = active.val_inner_start
            let p = if rs <= cursor {
              raw.clamped_view(start=rs, end=cursor).to_owned()
            } else {
              ""
            }
            partial_value_completions(
              pspec,
              p,
              fields,
              base_span.subspan(rs, cursor),
            )
          }
        } else {
          []
        }
      } else {
        let ident = @elab.ident_prefix_at(raw, cursor)
        let rstart = if ident.start < active.seg_start {
          active.seg_start
        } else {
          ident.start
        }
        let partial = if rstart <= cursor {
          raw.clamped_view(start=rstart, end=cursor).to_owned()
        } else {
          ""
        }
        let rspan = base_span.subspan(rstart, cursor)
        let out : Array[@elab.Completion] = []
        if !active.has_eq && active_pos_idx < self.pos.length() {
          for c in partial_value_completions(
            self.pos[active_pos_idx],
            partial,
            fields,
            rspan,
          ) {
            out.push(c)
          }
        }
        for c in partial_key_flag_completions(
          self,
          partial,
          used_keys,
          used_flags,
          rspan,
        ) {
          out.push(c)
        }
        out
      }
      @elab.IdeOut::empty().with_completions(items)
    }
    SpliceComplete(..) | SpliceHover(..) => @elab.IdeOut::empty()
  }
}
