///|
/// Implementation of `@<alias>.sb_fmt!` and `@<alias>.fmt_str!` — compile-time
/// `StringBuilder` and formatted-string codegen with zero runtime format
/// parsing and zero dependency on `graft-lang/std`.

///|
priv enum FmtConv {
  ConvShow
  ConvStr
  ConvDebug
  ConvHexLower
  ConvHexUpper
  ConvBin
  ConvOct
}

///|
priv enum FmtPart {
  Lit(String)
  PosArg(Int, FmtConv)
  InlineExpr(String, FmtConv)
}

///|
fn parse_conv_char(spec : String) -> FmtConv? {
  match spec {
    "" => Some(ConvShow)
    "s" => Some(ConvStr)
    "?" => Some(ConvDebug)
    "x" => Some(ConvHexLower)
    "X" => Some(ConvHexUpper)
    "b" => Some(ConvBin)
    "o" => Some(ConvOct)
    _ => None
  }
}

///|
fn looks_like_type_annot(spec : String) -> Bool {
  if spec.is_empty() {
    return false
  }
  let c0 = spec.code_unit_at(0).to_int()
  // Nominal types (`Int`, `Array[T]`, `Self`), `@pkg.Type`, tuple/fn `(T)`,
  // trait object `&Show`, wildcard `_`, named tuple `#(...)`, or `fn(...)`/`async (...)`.
  (c0 >= 0x41 && c0 <= 0x5a) ||
  c0 == 0x40 ||
  c0 == 0x28 ||
  c0 == 0x26 ||
  c0 == 0x5f ||
  spec.has_prefix("#(") ||
  spec.has_prefix("async ") ||
  spec.has_prefix("fn(")
}

///|
fn split_inline_placeholder(
  raw : String,
  macro_name : String,
  span : @elab.Span,
) -> (String, FmtConv) raise @elab.ElabFail {
  let s = raw.trim().to_owned()
  let len = s.length()
  if len == 0 {
    raise @elab.ElabFail::error("\{macro_name}: empty inline expression", span~)
  }
  let mut depth = 0
  let mut in_str = false
  let mut in_chr = false
  let mut esc = false
  let mut last_colon : Int = -1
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
    } else if cu == 0x3a && depth == 0 {
      let prev = if i > 0 { s.code_unit_at(i - 1).to_int() } else { 0 }
      let next = if i + 1 < len { s.code_unit_at(i + 1).to_int() } else { 0 }
      if prev != 0x3a && next != 0x3a {
        last_colon = i
      }
    }
  }
  if last_colon >= 0 {
    let expr_part = s
      .clamped_view(start=0, end=last_colon)
      .to_owned()
      .trim()
      .to_owned()
    let spec_part = s
      .clamped_view(start=last_colon + 1, end=len)
      .to_owned()
      .trim()
      .to_owned()
    if expr_part.is_empty() {
      raise @elab.ElabFail::error(
        "\{macro_name}: missing expression before ':\{spec_part}' in '{\{raw}}'",
        span~,
      )
    }
    match parse_conv_char(spec_part) {
      Some(conv) => return (expr_part, conv)
      None =>
        if looks_like_type_annot(spec_part) {
          return (s, ConvShow)
        } else {
          raise @elab.ElabFail::error(
            "\{macro_name}: unsupported format specifier ':\{spec_part}' in '{\{raw}}' (supported: :s, :?, :x, :X, :b, :o)",
            span~,
          )
        }
    }
  }
  (s, ConvShow)
}

///|
fn find_placeholder_close(tpl : String, open_idx : Int) -> Int? {
  let len = tpl.length()
  let mut i = open_idx + 1
  let mut depth = 1
  let mut in_str = false
  let mut in_chr = false
  let mut esc = false
  while i < len {
    let cu = tpl.code_unit_at(i).to_int()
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
    } else if cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x7d {
      depth = depth - 1
      if depth == 0 {
        return Some(i)
      }
    }
    i = i + 1
  }
  None
}

///|
fn parse_fmt_template(
  tpl : String,
  macro_name : String,
  span : @elab.Span,
) -> (Array[FmtPart], Int) raise @elab.ElabFail {
  let parts : Array[FmtPart] = []
  let lit = StringBuilder()
  let len = tpl.length()
  let mut i = 0
  let mut pos_count = 0
  while i < len {
    let cu = tpl.code_unit_at(i).to_int()
    if cu == 0x7b {
      if i + 1 < len && tpl.code_unit_at(i + 1).to_int() == 0x7b {
        lit.write_char('{')
        i = i + 2
        continue
      }
      guard find_placeholder_close(tpl, i) is Some(close_idx) else {
        raise @elab.ElabFail::error(
          "\{macro_name}: unclosed '{' in format template",
          span~,
        )
      }
      let cur_lit = lit.to_string()
      if !cur_lit.is_empty() {
        parts.push(Lit(cur_lit))
        lit.reset()
      }
      let inner = tpl
        .clamped_view(start=i + 1, end=close_idx)
        .to_owned()
        .trim()
        .to_owned()
      if inner.is_empty() {
        parts.push(PosArg(pos_count, ConvShow))
        pos_count = pos_count + 1
      } else if inner.code_unit_at(0).to_int() == 0x3a {
        let spec_str = inner
          .clamped_view(start=1, end=inner.length())
          .to_owned()
          .trim()
          .to_owned()
        if spec_str.is_empty() {
          raise @elab.ElabFail::error(
            "\{macro_name}: empty format specifier '{:}' (use '{}' for default Show output)",
            span~,
          )
        }
        match parse_conv_char(spec_str) {
          Some(conv) => {
            parts.push(PosArg(pos_count, conv))
            pos_count = pos_count + 1
          }
          None =>
            raise @elab.ElabFail::error(
              "\{macro_name}: unsupported format specifier '{\{inner}}' (supported: {}, {:s}, {:?}, {:x}, {:X}, {:b}, {:o})",
              span~,
            )
        }
      } else {
        let (expr, conv) = split_inline_placeholder(inner, macro_name, span)
        parts.push(InlineExpr(expr, conv))
      }
      i = close_idx + 1
    } else if cu == 0x7d {
      if i + 1 < len && tpl.code_unit_at(i + 1).to_int() == 0x7d {
        lit.write_char('}')
        i = i + 2
      } else {
        raise @elab.ElabFail::error(
          "\{macro_name}: unmatched '}' in format template",
          span~,
        )
      }
    } else {
      i = @elab.write_utf16_scalar(lit, tpl, i)
    }
  }
  let tail = lit.to_string()
  if !tail.is_empty() {
    parts.push(Lit(tail))
  }
  (parts, pos_count)
}

///|
fn single_char_of(s : String) -> Char? {
  let mut count = 0
  let mut found : Char = '\u{0}'
  for ch in s {
    count = count + 1
    if count > 1 {
      return None
    }
    found = ch
  }
  if count == 1 {
    Some(found)
  } else {
    None
  }
}

///|
fn emit_sb_write_value(
  qb : @elab.QuoteBuilder,
  buf_var : @elab.Ident,
  emit_val : (@elab.QuoteBuilder) -> Unit,
  conv : FmtConv,
  is_string_ty : Bool,
) -> Unit {
  match conv {
    ConvStr => {
      qb.push_tokens("  ")
      qb.push_ident(buf_var)
      qb.push_tokens(".write_string(")
      emit_val(qb)
      qb.push_tokens(")\n")
    }
    ConvShow =>
      if is_string_ty {
        qb.push_tokens("  ")
        qb.push_ident(buf_var)
        qb.push_tokens(".write_string(")
        emit_val(qb)
        qb.push_tokens(")\n")
      } else {
        qb.push_tokens("  Show::output(")
        emit_val(qb)
        qb.push_tokens(", ")
        qb.push_ident(buf_var)
        qb.push_tokens(")\n")
      }
    ConvDebug => {
      qb.push_tokens("  Show::output(Debug::to_repr(")
      emit_val(qb)
      qb.push_tokens("), ")
      qb.push_ident(buf_var)
      qb.push_tokens(")\n")
    }
    ConvHexLower => {
      qb.push_tokens("  ")
      qb.push_ident(buf_var)
      qb.push_tokens(".write_string((")
      emit_val(qb)
      qb.push_tokens(").to_string(radix=16))\n")
    }
    ConvHexUpper => {
      qb.push_tokens("  ")
      qb.push_ident(buf_var)
      qb.push_tokens(".write_string((")
      emit_val(qb)
      qb.push_tokens(").to_string(radix=16).to_upper())\n")
    }
    ConvBin => {
      qb.push_tokens("  ")
      qb.push_ident(buf_var)
      qb.push_tokens(".write_string((")
      emit_val(qb)
      qb.push_tokens(").to_string(radix=2))\n")
    }
    ConvOct => {
      qb.push_tokens("  ")
      qb.push_ident(buf_var)
      qb.push_tokens(".write_string((")
      emit_val(qb)
      qb.push_tokens(").to_string(radix=8))\n")
    }
  }
}

///|
fn emit_fmt_parts(
  ctx : @elab.TermCtx,
  qb : @elab.QuoteBuilder,
  buf_var : @elab.Ident,
  parts : Array[FmtPart],
  args : Array[@elab.Syntax],
  arg_offset : Int,
  tpl_span : @elab.Span,
) -> Unit raise @elab.ElabFail {
  for part in parts {
    match part {
      Lit(s) =>
        match single_char_of(s) {
          Some(ch) => {
            qb.push_tokens("  ")
            qb.push_ident(buf_var)
            qb.push_tokens(".write_char(")
            qb.push_lit(@elab.Lit::char(ch))
            qb.push_tokens(")\n")
          }
          None => {
            qb.push_tokens("  ")
            qb.push_ident(buf_var)
            qb.push_tokens(".write_string(")
            qb.push_lit(@elab.Lit::str(s))
            qb.push_tokens(")\n")
          }
        }
      PosArg(idx, conv) => {
        let arg_stx = args[arg_offset + idx]
        let expected : @elab.Ty? = match conv {
          ConvStr => Some(Prim(String))
          _ => None
        }
        let el = ctx.elab_expr(arg_stx, expected?)
        let is_str = el.ty is Prim(String)
        emit_sb_write_value(
          qb,
          buf_var,
          fn(b) { b.push_elab_expr(el) },
          conv,
          is_str,
        )
      }
      InlineExpr(expr_str, conv) => {
        let stx = @elab.Syntax::from_raw(expr_str, kind=Expr, span=tpl_span)
        let expected : @elab.Ty? = match conv {
          ConvStr => Some(Prim(String))
          _ => None
        }
        let el = ctx.elab_expr(stx, expected?)
        let is_str = el.ty is Prim(String)
        emit_sb_write_value(
          qb,
          buf_var,
          fn(b) { b.push_elab_expr(el) },
          conv,
          is_str,
        )
      }
    }
  }
}

///|
/// Expands `@<alias>.sb_fmt!(sb, template, args...)` into direct `StringBuilder`
/// writes (zero runtime format parsing, zero intermediate string allocation).
fn expand_sb_fmt(
  ctx : @elab.TermCtx,
  site : @elab.TermSite,
) -> @elab.TermOut raise @elab.ElabFail {
  let (macro_alias, name, args, span) = match site {
    Expr(macro_alias~, name~, args~, span~, ..) =>
      (macro_alias, name, args, span)
    Tag(span~, ..) =>
      raise @elab.ElabFail::error(
        "@graft_macros.sb_fmt! must be invoked with parentheses",
        span~,
      )
  }
  let label = term_macro_label(macro_alias, name, "sb_fmt")
  if args.length() < 2 {
    raise @elab.ElabFail::error(
      "\{label} requires a target StringBuilder and a format string literal as its first two arguments",
      span~,
    )
  }
  if args[0].raw.trim().is_empty() {
    raise @elab.ElabFail::error(
      "\{label}: first argument must be a StringBuilder expression",
      span=args[0].span,
    )
  }
  guard @elab.unescape_string_lit(strip_grouping_parens(args[1].raw))
    is Some(tpl) else {
    raise @elab.ElabFail::error(
      "\{label}: second argument must be a static string literal",
      span=args[1].span,
    )
  }
  let (parts, expected_pos) = parse_fmt_template(tpl, label, args[1].span)
  let actual_pos = args.length() - 2
  if actual_pos != expected_pos {
    raise @elab.ElabFail::error(
      "\{label} expects \{expected_pos} positional argument(s), got \{actual_pos}",
      span~,
    )
  }
  let sb_elab = ctx.elab_expr(args[0])
  let qb = @elab.QuoteBuilder::new()
  if parts.is_empty() {
    qb.push_tokens("{ let _ : StringBuilder = ")
    qb.push_elab_expr(sb_elab)
    qb.push_tokens("; () }")
    return @elab.TermOut::quote(
      qb.finish(),
      ty=Prim(Unit),
      detail="sb_fmt(empty)",
    )
  }
  if parts.length() == 1 {
    if parts[0] is Lit(s) {
      qb.push_tokens("(")
      qb.push_elab_expr(sb_elab)
      match single_char_of(s) {
        Some(ch) => {
          qb.push_tokens(").write_char(")
          qb.push_lit(@elab.Lit::char(ch))
          qb.push_tokens(")")
        }
        None => {
          qb.push_tokens(").write_string(")
          qb.push_lit(@elab.Lit::str(s))
          qb.push_tokens(")")
        }
      }
      return @elab.TermOut::quote(
        qb.finish(),
        ty=Prim(Unit),
        detail="sb_fmt(literal)",
      )
    }
  }
  let scope = ctx.fresh_scope()
  let buf_var = @elab.Ident::hygienic("__sb", scope)
  qb.push_tokens("{\n  let ")
  qb.push_ident(buf_var)
  qb.push_tokens(" : StringBuilder = ")
  qb.push_elab_expr(sb_elab)
  qb.push_tokens("\n")
  emit_fmt_parts(ctx, qb, buf_var, parts, args, 2, args[1].span)
  qb.push_tokens("}")
  @elab.TermOut::quote(
    qb.finish(),
    ty=Prim(Unit),
    detail="sb_fmt(\{parts.length()} part(s))",
  )
}

///|
/// Expands `@<alias>.fmt_str!(template, args...)` into either a folded string
/// literal (when constant) or a `StringBuilder` block returning `String`.
fn expand_fmt_str(
  ctx : @elab.TermCtx,
  site : @elab.TermSite,
) -> @elab.TermOut raise @elab.ElabFail {
  let (macro_alias, name, args, span) = match site {
    Expr(macro_alias~, name~, args~, span~, ..) =>
      (macro_alias, name, args, span)
    Tag(span~, ..) =>
      raise @elab.ElabFail::error(
        "@graft_macros.fmt_str! must be invoked with parentheses",
        span~,
      )
  }
  let label = term_macro_label(macro_alias, name, "fmt_str")
  if args.is_empty() {
    raise @elab.ElabFail::error(
      "\{label} requires a format string literal as its first argument",
      span~,
    )
  }
  guard @elab.unescape_string_lit(strip_grouping_parens(args[0].raw))
    is Some(tpl) else {
    raise @elab.ElabFail::error(
      "\{label}: first argument must be a static string literal",
      span=args[0].span,
    )
  }
  let (parts, expected_pos) = parse_fmt_template(tpl, label, args[0].span)
  let actual_pos = args.length() - 1
  if actual_pos != expected_pos {
    raise @elab.ElabFail::error(
      "\{label} expects \{expected_pos} positional argument(s), got \{actual_pos}",
      span~,
    )
  }
  let qb = @elab.QuoteBuilder::new()
  if parts.is_empty() {
    qb.push_lit(@elab.Lit::str(""))
    return @elab.TermOut::quote(
      qb.finish(),
      ty=Prim(String),
      detail="fmt_str(const)",
    )
  }
  if parts.length() == 1 {
    if parts[0] is Lit(s) {
      qb.push_lit(@elab.Lit::str(s))
      return @elab.TermOut::quote(
        qb.finish(),
        ty=Prim(String),
        detail="fmt_str(const)",
      )
    }
  }
  let scope = ctx.fresh_scope()
  let buf_var = @elab.Ident::hygienic("__sb", scope)
  qb.push_tokens("{\n  let ")
  qb.push_ident(buf_var)
  qb.push_tokens(" = StringBuilder()\n")
  emit_fmt_parts(ctx, qb, buf_var, parts, args, 1, args[0].span)
  qb.push_tokens("  ")
  qb.push_ident(buf_var)
  qb.push_tokens(".to_string()\n}")
  @elab.TermOut::quote(
    qb.finish(),
    ty=Prim(String),
    detail="fmt_str(\{parts.length()} part(s))",
  )
}
