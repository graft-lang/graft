///|
/// Implementation of `#@<alias>.diag_table` — generates exhaustive
/// `<Enum>::code(self) -> String` and `<Enum>::is_error(self) -> Bool`
/// (and optional `severity(self) -> String` when `severity=true`) for
/// compiler diagnostic code enums, with compile-time duplicate-code detection
/// and variant-name typo validation.

///|
priv struct DiagSpec {
  code : String
  severity : String
}

///|
fn normalize_severity(raw : String) -> String? {
  match raw.trim().to_owned() {
    "error" | "Error" | "err" => Some("error")
    "warning" | "Warning" | "warn" | "Warn" => Some("warning")
    "note" | "Note" => Some("note")
    "info" | "Info" => Some("info")
    "hint" | "Hint" => Some("hint")
    _ => None
  }
}

///|
fn is_diag_code_like(name : String) -> Bool {
  let len = name.length()
  if len < 2 {
    return false
  }
  if !is_ascii_upper(name.code_unit_at(0).to_int()) {
    return false
  }
  for i in 1..<len {
    if !is_ascii_digit(name.code_unit_at(i).to_int()) {
      return false
    }
  }
  true
}

///|
fn infer_default_severity(vname : String, code : String) -> String {
  if is_diag_code_like(code) {
    let lead = code.code_unit_at(0).to_int()
    if lead == 0x57 {
      return "warning"
    } else if lead == 0x4e {
      return "note"
    } else if lead == 0x49 {
      return "info"
    } else if lead == 0x48 {
      return "hint"
    }
  }
  let snake = pascal_to_snake(vname)
  if snake.has_prefix("warn_") ||
    snake.has_suffix("_warn") ||
    snake.has_prefix("warning_") ||
    snake.has_suffix("_warning") ||
    snake == "warning" ||
    snake == "warn" {
    "warning"
  } else if snake.has_prefix("note_") ||
    snake.has_suffix("_note") ||
    snake == "note" {
    "note"
  } else if snake.has_prefix("info_") ||
    snake.has_suffix("_info") ||
    snake == "info" {
    "info"
  } else if snake.has_prefix("hint_") ||
    snake.has_suffix("_hint") ||
    snake == "hint" {
    "hint"
  } else {
    "error"
  }
}

///|
fn format_padded_code(prefix : String, num : Int, width : Int) -> String {
  let digits = num.to_string()
  let pad = width - digits.length()
  if pad <= 0 {
    "\{prefix}\{digits}"
  } else {
    let sb = StringBuilder()
    sb.write_string(prefix)
    for _ in 0..<pad {
      sb.write_char('0')
    }
    sb.write_string(digits)
    sb.to_string()
  }
}

///|
fn split_ws_tokens(line : String) -> Array[String] {
  let out : Array[String] = []
  let len = line.length()
  let mut i = 0
  while i < len {
    while i < len {
      let cu = line.code_unit_at(i).to_int()
      if cu == 0x20 || cu == 0x09 || cu == 0x0d {
        i = i + 1
      } else {
        break
      }
    }
    let start = i
    while i < len {
      let cu = line.code_unit_at(i).to_int()
      if cu == 0x20 || cu == 0x09 || cu == 0x0d {
        break
      }
      i = i + 1
    }
    if i > start {
      out.push(line.clamped_view(start~, end=i).to_owned())
    }
  }
  out
}

///|
fn parse_variant_doc_tag(
  v : @elab.VariantView,
  label : String,
  span : @elab.Span,
) -> DiagSpec? raise @elab.ElabFail {
  if v.doc.is_empty() || !v.doc.contains("@diag") {
    return None
  }
  let mut found : DiagSpec? = None
  for raw_line in v.doc.split("\n") {
    let line = raw_line.to_owned().trim().to_owned()
    if line.find("@diag") is Some(idx) {
      let after = line
        .clamped_view(start=idx + 5, end=line.length())
        .to_owned()
        .trim()
        .to_owned()
      let toks = split_ws_tokens(after)
      if toks.is_empty() {
        raise @elab.ElabFail::error(
          "\{label}: empty '@diag' tag (expected '@diag <CODE> [severity]')",
          span~,
        )
      }
      let code = toks[0]
      let severity = if toks.length() >= 2 {
        match normalize_severity(toks[1]) {
          Some(s) => s
          None =>
            raise @elab.ElabFail::error(
              "\{label}: invalid severity '\{toks[1]}' in '@diag \{code} \{toks[1]}' (expected error, warning, note, info, or hint)",
              span~,
            )
        }
      } else {
        infer_default_severity(v.name, code)
      }
      found = Some({ code, severity, })
    }
  }
  found
}

///|
fn parse_code_and_severity(
  vname : String,
  spec_str : String,
  label : String,
  span : @elab.Span,
) -> DiagSpec raise @elab.ElabFail {
  let trimmed = spec_str.trim().to_owned()
  if trimmed.is_empty() {
    raise @elab.ElabFail::error(
      "\{label}: empty diagnostic code for variant '\{vname}'",
      span~,
    )
  }
  match trimmed.find(":") {
    Some(colon) => {
      let code = trimmed
        .clamped_view(start=0, end=colon)
        .to_owned()
        .trim()
        .to_owned()
      let sev_raw = trimmed
        .clamped_view(start=colon + 1, end=trimmed.length())
        .to_owned()
        .trim()
        .to_owned()
      if code.is_empty() {
        raise @elab.ElabFail::error(
          "\{label}: empty diagnostic code for variant '\{vname}'",
          span~,
        )
      }
      match normalize_severity(sev_raw) {
        Some(severity) => { code, severity, }
        None =>
          raise @elab.ElabFail::error(
            "\{label}: invalid severity '\{sev_raw}' for variant '\{vname}' (expected error, warning, note, info, or hint)",
            span~,
          )
      }
    }
    None => {
      let severity = infer_default_severity(vname, trimmed)
      { code: trimmed, severity, }
    }
  }
}

///|
/// Expands `#@<alias>.diag_table` on a diagnostic code `enum` declaration.
fn expand_diag_table(
  _ctx : @elab.DeclCtx,
  site : @elab.DeclSite,
) -> @elab.DeclOut raise @elab.ElabFail {
  let (macro_alias, name, target, args, span) = match site {
    Attr(macro_alias~, name~, target~, args~, span~) =>
      (macro_alias, name, target, args, span)
    ConstExpr(span~, ..) | ConstTag(span~, ..) | ItemMacro(span~, ..) =>
      raise @elab.ElabFail::error(
        "#@graft_macros.diag_table only applies as an attribute on enum declarations",
        span~,
      )
  }
  let label = decl_macro_label(macro_alias, name, "diag_table")
  let ev = match target {
    Enum(e) => e
    other =>
      raise @elab.ElabFail::error(
        "\{label} only applies to enum declarations (got '\{decl_kind_name(other)}')",
        span~,
      )
  }
  let enum_name = ev.name.trim().to_owned()
  if enum_name.is_empty() {
    raise @elab.ElabFail::error(
      "\{label} requires a named enum declaration",
      span~,
    )
  }
  if ev.variants.is_empty() {
    raise @elab.ElabFail::error(
      "\{label} cannot generate diagnostic table for empty enum '\{enum_name}'",
      span~,
    )
  }
  let known_variants : Map[String, Bool] = Map([])
  for v in ev.variants {
    known_variants[v.name] = true
  }
  let mut prefix = ""
  let mut start_num : Int = 1
  let mut pad_width : Int = 4
  let mut emit_severity = false
  let explicit : Map[String, DiagSpec] = Map([])
  let warn_set : Map[String, Bool] = Map([])
  for item in split_top_level_csv(args.raw) {
    match find_top_level_eq(item) {
      Some(eq_idx) => {
        let key = item
          .clamped_view(start=0, end=eq_idx)
          .to_owned()
          .trim()
          .to_owned()
        let raw_val = item
          .clamped_view(start=eq_idx + 1, end=item.length())
          .to_owned()
          .trim()
          .to_owned()
        match key {
          "prefix" =>
            match @elab.unescape_string_lit(raw_val) {
              Some(s) if !s.is_empty() => prefix = s
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: 'prefix' expects a non-empty string literal (got '\{raw_val}')",
                  span~,
                )
            }
          "start" =>
            match parse_nonneg_int(raw_val) {
              Some(n) => start_num = n
              None =>
                raise @elab.ElabFail::error(
                  "\{label}: 'start' expects a non-negative integer (got '\{raw_val}')",
                  span~,
                )
            }
          "width" =>
            match parse_nonneg_int(raw_val) {
              Some(n) if n <= 16 => pad_width = n
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: 'width' expects an integer in 0..=16 (got '\{raw_val}')",
                  span~,
                )
            }
          "severity" =>
            match raw_val {
              "true" => emit_severity = true
              "false" => emit_severity = false
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: 'severity' expects true or false (got '\{raw_val}')",
                  span~,
                )
            }
          "warnings" =>
            match @elab.unescape_string_lit(raw_val) {
              Some(list_str) =>
                for wn in split_top_level_csv(list_str) {
                  if !known_variants.contains(wn) {
                    raise @elab.ElabFail::error(
                      "\{label}: unknown variant '\{wn}' in warnings list for enum '\{enum_name}'",
                      span~,
                    )
                  }
                  warn_set[wn] = true
                }
              None =>
                raise @elab.ElabFail::error(
                  "\{label}: 'warnings' expects a comma-separated string literal (got '\{raw_val}')",
                  span~,
                )
            }
          _ => {
            if !known_variants.contains(key) {
              raise @elab.ElabFail::error(
                "\{label}: unknown variant or option '\{key}' on enum '\{enum_name}'",
                span~,
              )
            }
            let spec_str = match @elab.unescape_string_lit(raw_val) {
              Some(s) => s
              None =>
                raise @elab.ElabFail::error(
                  "\{label}: mapping for variant '\{key}' expects a string literal (got '\{raw_val}')",
                  span~,
                )
            }
            explicit[key] = parse_code_and_severity(key, spec_str, label, span)
          }
        }
      }
      None =>
        match item {
          "severity" => emit_severity = true
          _ =>
            raise @elab.ElabFail::error(
              "\{label}: expected key=value option or 'severity' flag (got '\{item}')",
              span~,
            )
        }
    }
  }
  let resolved : Array[(@elab.VariantView, String, String)] = []
  let used_codes : Map[String, String] = Map([])
  let mut auto_idx : Int = 0
  for v in ev.variants {
    let doc_tag = parse_variant_doc_tag(v, label, span)
    let spec : DiagSpec = match explicit.get(v.name) {
      Some(s) => s
      None =>
        match doc_tag {
          Some(s) => s
          None => {
            let code = if !prefix.is_empty() {
              let c = format_padded_code(
                prefix,
                start_num + auto_idx,
                pad_width,
              )
              auto_idx = auto_idx + 1
              c
            } else if is_diag_code_like(v.name) {
              v.name
            } else {
              pascal_to_screaming_snake(v.name)
            }
            let sev = if warn_set.contains(v.name) {
              "warning"
            } else {
              infer_default_severity(v.name, code)
            }
            { code, severity: sev, }
          }
        }
    }
    let final_sev = if warn_set.contains(v.name) && spec.severity == "error" {
      "warning"
    } else {
      spec.severity
    }
    if used_codes.get(spec.code) is Some(prev_var) {
      raise @elab.ElabFail::error(
        "\{label}: duplicate diagnostic code '\{spec.code}' on variants '\{prev_var}' and '\{v.name}'",
        span~,
      )
    }
    used_codes[spec.code] = v.name
    resolved.push((v, spec.code, final_sev))
  }
  let is_pub = ev.vis.is_pub()
  let qb = @elab.QuoteBuilder::new()
  let has_items : Ref[Bool] = { val: false, }

  emit_item_header(
    qb,
    has_items,
    "Returns the diagnostic code string for `self`.",
    is_pub~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, ev.type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(enum_name))
  qb.push_tokens("::code(self : ")
  emit_generic_self_ty(qb, enum_name, ev.type_params)
  qb.push_tokens(") -> String {\n  match self {\n")
  for entry in resolved {
    qb.push_tokens("    ")
    emit_variant_match_pat(qb, entry.0)
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::str(entry.1))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")

  emit_item_header(
    qb,
    has_items,
    "Returns `true` when `self` has error severity.",
    is_pub~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, ev.type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(enum_name))
  qb.push_tokens("::is_error(self : ")
  emit_generic_self_ty(qb, enum_name, ev.type_params)
  qb.push_tokens(") -> Bool {\n  match self {\n")
  for entry in resolved {
    qb.push_tokens("    ")
    emit_variant_match_pat(qb, entry.0)
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::bool(entry.2 == "error"))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")

  if emit_severity {
    emit_item_header(
      qb,
      has_items,
      "Returns the severity label (`\"error\"`, `\"warning\"`, `\"note\"`, `\"info\"`, or `\"hint\"`) for `self`.",
      is_pub~,
    )
    emit_fn_vis(qb, is_pub)
    qb.push_tokens("fn")
    emit_generic_params(qb, ev.type_params)
    qb.push_tokens(" ")
    qb.push_ident(@elab.Ident::raw(enum_name))
    qb.push_tokens("::severity(self : ")
    emit_generic_self_ty(qb, enum_name, ev.type_params)
    qb.push_tokens(") -> String {\n  match self {\n")
    for entry in resolved {
      qb.push_tokens("    ")
      emit_variant_match_pat(qb, entry.0)
      qb.push_tokens(" => ")
      qb.push_lit(@elab.Lit::str(entry.2))
      qb.push_tokens("\n")
    }
    qb.push_tokens("  }\n}")
  }
  let n = ev.variants.length()
  @elab.DeclOut::items(qb.finish(), detail="diag_table(\{n} diagnostic(s))")
}
