///|
/// Implementation of `#@<alias>.diag_codes` — generates a typed diagnostic code
/// enum and zero-drift metadata/lookup methods (`code`, `title`, `help`,
/// `severity_name`, `is_error`, `is_warning`, `is_note`, `from_code`, `all`)
/// from a single declarative table.

///|
priv struct DiagRow {
  variant : String
  code : String
  severity : String
  title : String
  help : String?
}

///|
priv struct DiagCodeTable {
  enum_name : String
  is_pub : Bool
  hidden : Bool
  entries : Array[DiagRow]
}

///|
fn parse_diag_code_severity(raw : String) -> String? {
  match strip_opt_quotes(raw) {
    "error" | "Error" => Some("error")
    "warning" | "Warning" => Some("warning")
    "note" | "Note" => Some("note")
    _ => None
  }
}

///|
fn parse_diag_code_entry(
  raw : String,
  span : @elab.Span,
) -> DiagRow raise @elab.ElabFail {
  guard unwrap_paren_tuple(raw.trim().to_owned()) is Some(inner) else {
    raise @elab.ElabFail::error(
      "diag_codes: entry must be (Variant, \"CODE\", severity, \"title\"[, \"help\"])",
      span~,
    )
  }
  let cols = split_top_level_csv(inner)
  if cols.length() != 4 && cols.length() != 5 {
    raise @elab.ElabFail::error(
      "diag_codes: entry must have 4 or 5 fields, got \{cols.length()}",
      span~,
    )
  }
  let variant = cols[0].trim().to_owned()
  if !is_upper_type_ident(variant) {
    raise @elab.ElabFail::error(
      "diag_codes: invalid variant name '\{variant}'",
      span~,
    )
  }
  let code = match @elab.unescape_string_lit(cols[1]) {
    Some(s) if !s.is_empty() => s
    _ =>
      raise @elab.ElabFail::error(
        "diag_codes: code for '\{variant}' must be a non-empty string literal",
        span~,
      )
  }
  let severity = match parse_diag_code_severity(cols[2]) {
    Some(sev) => sev
    None =>
      raise @elab.ElabFail::error(
        "diag_codes: invalid severity '\{cols[2]}' for '\{variant}'",
        span~,
      )
  }
  let title = match @elab.unescape_string_lit(cols[3]) {
    Some(s) if !s.is_empty() => s
    _ =>
      raise @elab.ElabFail::error(
        "diag_codes: title for '\{variant}' must be a non-empty string literal",
        span~,
      )
  }
  let help : String? = if cols.length() == 5 {
    let rh = cols[4].trim().to_owned()
    if rh == "None" || rh == "\"\"" {
      None
    } else {
      match @elab.unescape_string_lit(rh) {
        Some(h) if !h.is_empty() => Some(h)
        _ =>
          raise @elab.ElabFail::error(
            "diag_codes: optional help for '\{variant}' must be string or None",
            span~,
          )
      }
    }
  } else {
    None
  }
  { variant, code, severity, title, help, }
}

///|
fn parse_diag_codes_args(
  raw_body : String,
  default_pub : Bool,
  span : @elab.Span,
) -> DiagCodeTable raise @elab.ElabFail {
  let mut enum_name = ""
  let mut is_pub = default_pub
  let mut hidden = false
  let entries : Array[DiagRow] = []
  for part in split_top_level_csv(raw_body) {
    if part.has_prefix("(") && part.has_suffix(")") {
      entries.push(parse_diag_code_entry(part, span))
      continue
    }
    guard find_top_level_eq(part) is Some(eq_i) else {
      raise @elab.ElabFail::error(
        "diag_codes: expected key = value or entry tuple, got '\{part}'",
        span~,
      )
    }
    let key = part.clamped_view(start=0, end=eq_i).to_owned().trim().to_owned()
    let val_raw = part
      .clamped_view(start=eq_i + 1, end=part.length())
      .to_owned()
      .trim()
      .to_owned()
    if key == "enum" || key == "name" {
      enum_name = strip_opt_quotes(val_raw)
    } else if key == "pub" {
      is_pub = parse_bool_opt(
        "diag_codes",
        "pub",
        strip_opt_quotes(val_raw),
        span,
      )
    } else if key == "hidden" {
      hidden = parse_bool_opt(
        "diag_codes",
        "hidden",
        strip_opt_quotes(val_raw),
        span,
      )
    } else if key == "entries" {
      if !val_raw.has_prefix("[") || !val_raw.has_suffix("]") {
        raise @elab.ElabFail::error(
          "diag_codes: 'entries' must be a bracketed list [...]",
          span~,
        )
      }
      let inner = val_raw
        .clamped_view(start=1, end=val_raw.length() - 1)
        .to_owned()
      for item in split_top_level_csv(inner) {
        entries.push(parse_diag_code_entry(item, span))
      }
    } else {
      raise @elab.ElabFail::error("diag_codes: unknown option '\{key}'", span~)
    }
  }
  { enum_name, is_pub, hidden, entries, }
}

///|
fn emit_diag_sev_pred(
  qb : @elab.QuoteBuilder,
  has_items : Ref[Bool],
  enum_name : String,
  method_name : String,
  doc : String,
  target_sev : String,
  entries : Array[DiagRow],
  is_pub : Bool,
  hidden : Bool,
) -> Unit {
  let yes_vars : Array[String] = []
  let no_vars : Array[String] = []
  for e in entries {
    if e.severity == target_sev {
      yes_vars.push(e.variant)
    } else {
      no_vars.push(e.variant)
    }
  }
  emit_item_header(qb, has_items, doc, is_pub~, hidden~)
  qb.push_tokens("#inline\n")
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(enum_name))
  qb.push_tokens("::")
  qb.push_ident(@elab.Ident::raw(method_name))
  qb.push_tokens("(self : ")
  qb.push_ident(@elab.Ident::raw(enum_name))
  qb.push_tokens(") -> Bool {\n")
  if yes_vars.is_empty() {
    qb.push_tokens("  ignore(self)\n  false\n}")
  } else if no_vars.is_empty() {
    qb.push_tokens("  ignore(self)\n  true\n}")
  } else {
    qb.push_tokens("  match self {\n    ")
    for i, v in yes_vars {
      if i > 0 {
        qb.push_tokens(" | ")
      }
      qb.push_ident(@elab.Ident::raw(v))
    }
    qb.push_tokens(" => true\n    ")
    for i, v in no_vars {
      if i > 0 {
        qb.push_tokens(" | ")
      }
      qb.push_ident(@elab.Ident::raw(v))
    }
    qb.push_tokens(" => false\n  }\n}")
  }
}

///|
/// Expands `#@<alias>.diag_codes` to generate a typed diagnostic code enum and
/// metadata/lookup methods from a single declarative diagnostic table.
fn expand_diag_codes(
  _ctx : @elab.DeclCtx,
  site : @elab.DeclSite,
) -> @elab.DeclOut raise @elab.ElabFail {
  let (raw_body, default_pub, existing_ev, span) : (
    String,
    Bool,
    @elab.EnumView?,
    @elab.Span,
  ) = match site {
    Attr(target~, args~, span~, ..) =>
      match target {
        Enum(ev) => (args.raw, ev.vis.is_pub(), Some(ev), span)
        Struct(sv) => (args.raw, sv.vis.is_pub(), None, span)
        Fn(fv) => (args.raw, fv.vis.is_pub(), None, span)
        Const(cv) => (args.raw, cv.vis.is_pub(), None, span)
        Let(lv) => (args.raw, lv.vis.is_pub(), None, span)
        TypeAlias(tv) => (args.raw, tv.vis.is_pub(), None, span)
        TupleStruct(tsv) => (args.raw, tsv.vis.is_pub(), None, span)
        Trait(trv) => (args.raw, trv.vis.is_pub(), None, span)
        Impl(iv) => (args.raw, iv.vis.is_pub(), None, span)
        ExternFunc(efv) => (args.raw, efv.vis.is_pub(), None, span)
      }
    ConstExpr(is_pub~, raw_body~, span~, ..) => (raw_body, is_pub, None, span)
    ItemMacro(vis~, raw_body~, span~, ..) =>
      (raw_body, vis.is_pub(), None, span)
    ConstTag(span~, ..) =>
      raise @elab.ElabFail::error(
        "diag_codes does not support tagged string constants",
        span~,
      )
  }
  let parsed = parse_diag_codes_args(raw_body, default_pub, span)
  if parsed.entries.is_empty() {
    raise @elab.ElabFail::error(
      "diag_codes: diagnostic table must contain at least one entry",
      span~,
    )
  }
  let target_enum = if !parsed.enum_name.is_empty() {
    parsed.enum_name
  } else {
    match existing_ev {
      Some(ev) if !ev.name.is_empty() => ev.name
      _ =>
        raise @elab.ElabFail::error(
          "diag_codes: specify enum = \"Name\" on non-enum items",
          span~,
        )
    }
  }
  if !is_upper_type_ident(target_enum) {
    raise @elab.ElabFail::error(
      "diag_codes: invalid enum name '\{target_enum}'",
      span~,
    )
  }
  let seen_variants : Map[String, Bool] = Map([])
  let seen_codes : Map[String, Bool] = Map([])
  for e in parsed.entries {
    if seen_variants.contains(e.variant) {
      raise @elab.ElabFail::error(
        "diag_codes: duplicate variant '\{e.variant}'",
        span~,
      )
    }
    if seen_codes.contains(e.code) {
      raise @elab.ElabFail::error(
        "diag_codes: duplicate diagnostic code '\{e.code}'",
        span~,
      )
    }
    seen_variants[e.variant] = true
    seen_codes[e.code] = true
  }
  let emit_enum_decl = match existing_ev {
    Some(ev) =>
      if ev.name == target_enum {
        let declared : Map[String, Bool] = Map([])
        for v in ev.variants {
          if !v.fields.is_empty() {
            raise @elab.ElabFail::error(
              "diag_codes: attached enum variant '\{v.name}' must be unit",
              span~,
            )
          }
          declared[v.name] = true
          if !seen_variants.contains(v.name) {
            raise @elab.ElabFail::error(
              "diag_codes: enum variant '\{v.name}' is missing from table",
              span~,
            )
          }
        }
        for e in parsed.entries {
          if !declared.contains(e.variant) {
            raise @elab.ElabFail::error(
              "diag_codes: table entry '\{e.variant}' is not declared on enum '\{target_enum}'",
              span~,
            )
          }
        }
        false
      } else {
        true
      }
    None => true
  }
  let is_pub = parsed.is_pub
  let hidden = parsed.hidden
  let qb = @elab.QuoteBuilder::new()
  let has_items : Ref[Bool] = { val: false, }

  if emit_enum_decl {
    has_items.val = true
    qb.push_doc("Typed compiler diagnostic codes.")
    qb.push_tokens("#derive(Eq, Hash, Compare, Debug)\n")
    if is_pub {
      qb.push_tokens("pub(all) ")
    }
    qb.push_tokens("enum ")
    qb.push_ident(@elab.Ident::raw(target_enum))
    qb.push_tokens(" {\n")
    for e in parsed.entries {
      qb.push_tokens("  ")
      qb.push_ident(@elab.Ident::raw(e.variant))
      qb.push_tokens("\n")
    }
    qb.push_tokens("}")
    if is_pub {
      qb.push_item_sep()
      qb.push_tokens("pub extend ")
      qb.push_ident(@elab.Ident::raw(target_enum))
      qb.push_tokens(" with Eq::{equal, not_equal}")
      qb.push_item_sep()
      qb.push_tokens("pub extend ")
      qb.push_ident(@elab.Ident::raw(target_enum))
      qb.push_tokens(" with Hash::{hash_combine}")
      qb.push_item_sep()
      qb.push_tokens("pub extend ")
      qb.push_ident(@elab.Ident::raw(target_enum))
      qb.push_tokens(" with Compare::{compare}")
      qb.push_item_sep()
      qb.push_tokens("pub extend ")
      qb.push_ident(@elab.Ident::raw(target_enum))
      qb.push_tokens(" with Debug::{to_repr}")
    }
  }

  emit_item_header(
    qb,
    has_items,
    "Returns the stable diagnostic code string.",
    is_pub~,
    hidden~,
  )
  qb.push_tokens("#inline\n")
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::code(self : ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens(") -> String {\n  match self {\n")
  for e in parsed.entries {
    qb.push_tokens("    ")
    qb.push_ident(@elab.Ident::raw(e.variant))
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::str(e.code))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")

  emit_item_header(
    qb,
    has_items,
    "Returns the default human-readable diagnostic title.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::title(self : ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens(") -> String {\n  match self {\n")
  for e in parsed.entries {
    qb.push_tokens("    ")
    qb.push_ident(@elab.Ident::raw(e.variant))
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::str(e.title))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")

  let mut any_help = false
  for e in parsed.entries {
    if e.help is Some(_) {
      any_help = true
      break
    }
  }
  emit_item_header(
    qb,
    has_items,
    "Returns the optional remediation hint for this diagnostic code.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::help(self : ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens(") -> String? {\n")
  if !any_help {
    qb.push_tokens("  ignore(self)\n  None\n}")
  } else {
    qb.push_tokens("  match self {\n")
    for e in parsed.entries {
      qb.push_tokens("    ")
      qb.push_ident(@elab.Ident::raw(e.variant))
      match e.help {
        Some(h) => {
          qb.push_tokens(" => Some(")
          qb.push_lit(@elab.Lit::str(h))
          qb.push_tokens(")\n")
        }
        None => qb.push_tokens(" => None\n")
      }
    }
    qb.push_tokens("  }\n}")
  }

  emit_item_header(
    qb,
    has_items,
    "Returns the canonical severity label (`\"error\"`, `\"warning\"`, or `\"note\"`).",
    is_pub~,
    hidden~,
  )
  qb.push_tokens("#inline\n")
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::severity_name(self : ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens(") -> String {\n  match self {\n")
  for e in parsed.entries {
    qb.push_tokens("    ")
    qb.push_ident(@elab.Ident::raw(e.variant))
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::str(e.severity))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")

  emit_diag_sev_pred(
    qb,
    has_items,
    target_enum,
    "is_error",
    "Returns `true` if this diagnostic has error severity.",
    "error",
    parsed.entries,
    is_pub,
    hidden,
  )
  emit_diag_sev_pred(
    qb,
    has_items,
    target_enum,
    "is_warning",
    "Returns `true` if this diagnostic has warning severity.",
    "warning",
    parsed.entries,
    is_pub,
    hidden,
  )
  emit_diag_sev_pred(
    qb,
    has_items,
    target_enum,
    "is_note",
    "Returns `true` if this diagnostic has note severity.",
    "note",
    parsed.entries,
    is_pub,
    hidden,
  )

  emit_item_header(
    qb,
    has_items,
    "Looks up a diagnostic code enum variant from its stable code string.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::from_code(code : String) -> ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("? {\n  match code {\n")
  for e in parsed.entries {
    qb.push_tokens("    ")
    qb.push_lit(@elab.Lit::str(e.code))
    qb.push_tokens(" => Some(")
    qb.push_ident(@elab.Ident::raw(e.variant))
    qb.push_tokens(")\n")
  }
  qb.push_tokens("    _ => None\n  }\n}")

  emit_item_header(
    qb,
    has_items,
    "Returns all declared diagnostic codes in table order.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn ")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("::all() -> Array[")
  qb.push_ident(@elab.Ident::raw(target_enum))
  qb.push_tokens("] {\n  [")
  for i, e in parsed.entries {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_ident(@elab.Ident::raw(e.variant))
  }
  qb.push_tokens("]\n}")

  @elab.DeclOut::items(
    qb.finish(),
    detail="diag_codes(\{target_enum}, \{parsed.entries.length()} codes)",
  )
}
