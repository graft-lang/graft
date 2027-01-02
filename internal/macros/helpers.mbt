///|
fn is_ascii_upper(cu : Int) -> Bool {
  cu >= 0x41 && cu <= 0x5a
}

///|
fn is_ascii_lower(cu : Int) -> Bool {
  cu >= 0x61 && cu <= 0x7a
}

///|
fn is_ascii_digit(cu : Int) -> Bool {
  cu >= 0x30 && cu <= 0x39
}

///|
fn is_ident_start_cu(cu : Int) -> Bool {
  is_ascii_lower(cu) || is_ascii_upper(cu) || cu == 0x5f
}

///|
fn is_ident_cont_cu(cu : Int) -> Bool {
  is_ident_start_cu(cu) || is_ascii_digit(cu)
}

///|
fn is_moonbit_keyword(s : String) -> Bool {
  match s {
    "as"
    | "abstract"
    | "alias"
    | "all"
    | "and"
    | "assert"
    | "async"
    | "await"
    | "break"
    | "catch"
    | "const"
    | "continue"
    | "declare"
    | "defer"
    | "derive"
    | "do"
    | "dyn"
    | "else"
    | "enum"
    | "enumview"
    | "errdefer"
    | "extenum"
    | "extend"
    | "extern"
    | "false"
    | "final"
    | "fn"
    | "for"
    | "given"
    | "guard"
    | "if"
    | "impl"
    | "import"
    | "in"
    | "init"
    | "interface"
    | "is"
    | "let"
    | "letrec"
    | "lexmatch"
    | "lexscan"
    | "local"
    | "loop"
    | "macro"
    | "main"
    | "match"
    | "member"
    | "method"
    | "module"
    | "move"
    | "mut"
    | "namespace"
    | "new"
    | "nobreak"
    | "nocancel"
    | "noraise"
    | "open"
    | "override"
    | "package"
    | "priv"
    | "proof_assert"
    | "proof_let"
    | "pub"
    | "raise"
    | "readonly"
    | "ref"
    | "return"
    | "self"
    | "Self"
    | "static"
    | "struct"
    | "suberror"
    | "super"
    | "test"
    | "throw"
    | "trait"
    | "true"
    | "try"
    | "type"
    | "typeof"
    | "unsafe"
    | "use"
    | "using"
    | "var"
    | "virtual"
    | "where"
    | "while"
    | "with"
    | "yield" => true
    _ => false
  }
}

///|
fn is_valid_ident(s : String) -> Bool {
  if s.is_empty() || is_moonbit_keyword(s) {
    return false
  }
  if !is_ident_start_cu(s.code_unit_at(0).to_int()) {
    return false
  }
  for i in 1..<s.length() {
    if !is_ident_cont_cu(s.code_unit_at(i).to_int()) {
      return false
    }
  }
  true
}

///|
fn to_ascii_lower_cu(cu : Int) -> Char {
  if is_ascii_upper(cu) {
    (cu + 32).unsafe_to_char()
  } else {
    cu.unsafe_to_char()
  }
}

///|
fn to_ascii_upper_cu(cu : Int) -> Char {
  if is_ascii_lower(cu) {
    (cu - 32).unsafe_to_char()
  } else {
    cu.unsafe_to_char()
  }
}

///|
/// Converts a `PascalCase` or acronym-bearing variant name into `snake_case`.
fn pascal_to_snake(name : String) -> String {
  let chars : Array[Char] = name.iter().collect()
  let len = chars.length()
  let buf = StringBuilder()
  let mut prev_underscore = false
  for i in 0..<len {
    let ch = chars[i]
    let cu = ch.to_int()
    if cu == 0x5f {
      if !prev_underscore && i > 0 {
        buf.write_char('_')
        prev_underscore = true
      }
      continue
    }
    if is_ascii_upper(cu) {
      if i > 0 && !prev_underscore {
        let prev = chars[i - 1].to_int()
        let next_is_lower = i + 1 < len && is_ascii_lower(chars[i + 1].to_int())
        if is_ascii_lower(prev) ||
          is_ascii_digit(prev) ||
          (is_ascii_upper(prev) && next_is_lower) {
          buf.write_char('_')
        }
      }
      buf.write_char(to_ascii_lower_cu(cu))
      prev_underscore = false
    } else {
      buf.write_char(ch)
      prev_underscore = false
    }
  }
  buf.to_string()
}

///|
/// Converts a `PascalCase` identifier into `SCREAMING_SNAKE_CASE`.
fn pascal_to_screaming_snake(name : String) -> String {
  let snake = pascal_to_snake(name)
  let buf = StringBuilder()
  for ch in snake.iter() {
    let cu = ch.to_int()
    if is_ascii_lower(cu) {
      buf.write_char(to_ascii_upper_cu(cu))
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn strip_grouping_parens(raw : String) -> String {
  let mut cur = raw.trim().to_owned()
  while cur.length() >= 2 &&
        cur.code_unit_at(0).to_int() == 0x28 &&
        cur.code_unit_at(cur.length() - 1).to_int() == 0x29 {
    let mut depth = 0
    let mut in_str = false
    let mut esc = false
    let mut wraps_all = true
    let len = cur.length()
    for i in 0..<len {
      let cu = cur.code_unit_at(i).to_int()
      if in_str {
        if esc {
          esc = false
        } else if cu == 0x5c {
          esc = true
        } else if cu == 0x22 {
          in_str = false
        }
      } else if cu == 0x22 {
        in_str = true
      } else if cu == 0x28 {
        depth = depth + 1
      } else if cu == 0x29 {
        depth = depth - 1
        if depth == 0 && i < len - 1 {
          wraps_all = false
          break
        }
      }
    }
    if wraps_all && depth == 0 {
      cur = cur.clamped_view(start=1, end=len - 1).to_owned().trim().to_owned()
    } else {
      break
    }
  }
  cur
}

///|
fn split_top_level_csv(raw : String) -> Array[String] {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return []
  }
  let out : Array[String] = []
  let len = s.length()
  let mut start = 0
  let mut depth = 0
  let mut in_str = false
  let mut in_chr = false
  let mut esc = false
  for i in 0..<len {
    let cu = s.code_unit_at(i).to_int()
    if in_str {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x22 {
        in_str = false
      }
    } else if in_chr {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x27 {
        in_chr = false
      }
    } else if cu == 0x22 {
      in_str = true
    } else if cu == 0x27 {
      in_chr = true
    } else if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if cu == 0x2c && depth == 0 {
      let part = s.clamped_view(start~, end=i).to_owned().trim().to_owned()
      if !part.is_empty() {
        out.push(part)
      }
      start = i + 1
    }
  }
  let tail = s.clamped_view(start~, end=len).to_owned().trim().to_owned()
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
fn find_top_level_eq(entry : String) -> Int? {
  let len = entry.length()
  let mut depth = 0
  let mut in_str = false
  let mut esc = false
  for i in 0..<len {
    let cu = entry.code_unit_at(i).to_int()
    if in_str {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x22 {
        in_str = false
      }
    } else if cu == 0x22 {
      in_str = true
    } else if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if cu == 0x3d && depth == 0 {
      let prev = if i > 0 { entry.code_unit_at(i - 1).to_int() } else { 0 }
      let next = if i + 1 < len {
        entry.code_unit_at(i + 1).to_int()
      } else {
        0
      }
      if prev != 0x3d &&
        prev != 0x21 &&
        prev != 0x3c &&
        prev != 0x3e &&
        next != 0x3d &&
        next != 0x3e {
        return Some(i)
      }
    }
  }
  None
}

///|
fn parse_nonneg_int(raw : String) -> Int? {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return None
  }
  let mut acc : Int = 0
  let mut digits = 0
  for i in 0..<s.length() {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0x5f {
      continue
    }
    if !is_ascii_digit(cu) {
      return None
    }
    if acc > 100_000_000 {
      return None
    }
    acc = acc * 10 + (cu - 0x30)
    digits = digits + 1
  }
  if digits == 0 {
    None
  } else {
    Some(acc)
  }
}

///|
fn emit_item_header(
  qb : @elab.QuoteBuilder,
  has_items : Ref[Bool],
  doc : String,
  is_pub~ : Bool,
  hidden~ : Bool = false,
) -> Unit {
  if has_items.val {
    qb.push_item_sep()
  }
  has_items.val = true
  if !doc.is_empty() {
    qb.push_doc(doc)
  }
  if hidden {
    qb.push_tokens("#doc(hidden)\n")
  }
  if !is_pub {
    qb.push_tokens("#warnings(\"-unused_value\")\n")
  }
}

///|
fn emit_fn_vis(qb : @elab.QuoteBuilder, is_pub : Bool) -> Unit {
  if is_pub {
    qb.push_tokens("pub ")
  }
}

///|
fn emit_generic_params(
  qb : @elab.QuoteBuilder,
  type_params : Array[String],
) -> Unit {
  if type_params.is_empty() {
    return
  }
  qb.push_tokens("[")
  for i, tp in type_params {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_ident(@elab.Ident::raw(tp))
  }
  qb.push_tokens("]")
}

///|
fn emit_generic_self_ty(
  qb : @elab.QuoteBuilder,
  type_name : String,
  type_params : Array[String],
) -> Unit {
  qb.push_ident(@elab.Ident::raw(type_name))
  emit_generic_params(qb, type_params)
}

///|
fn emit_variant_match_pat(
  qb : @elab.QuoteBuilder,
  v : @elab.VariantView,
) -> Unit {
  qb.push_ident(@elab.Ident::raw(v.name))
  if v.fields.is_empty() {
    return
  }
  let mut pos_count = 0
  let mut has_labelled = false
  for f in v.fields {
    match f.label {
      Some(_) => has_labelled = true
      None => pos_count = pos_count + 1
    }
  }
  qb.push_tokens("(")
  for i in 0..<pos_count {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_tokens("_")
  }
  if has_labelled {
    if pos_count > 0 {
      qb.push_tokens(", ")
    }
    qb.push_tokens("..")
  }
  qb.push_tokens(")")
}

///|
fn decl_macro_label(
  macro_alias : String,
  name : String,
  fallback : String,
) -> String {
  let al = if macro_alias.is_empty() { "graft_macros" } else { macro_alias }
  let nm = if name.is_empty() { fallback } else { name }
  "#@\{al}.\{nm}"
}

///|
fn term_macro_label(
  macro_alias : String,
  name : String,
  fallback : String,
) -> String {
  let al = if macro_alias.is_empty() { "graft_macros" } else { macro_alias }
  let nm = if name.is_empty() { fallback } else { name }
  "@\{al}.\{nm}!"
}

///|
fn decl_kind_name(d : @elab.DeclView) -> String {
  match d {
    Struct(_) => "struct"
    TupleStruct(_) => "tuple struct"
    Enum(_) => "enum"
    Fn(_) => "fn"
    Const(_) => "const"
    Let(_) => "let"
    TypeAlias(_) => "type"
    Trait(_) => "trait"
    Impl(_) => "impl"
    ExternFunc(_) => "extern fn"
  }
}
