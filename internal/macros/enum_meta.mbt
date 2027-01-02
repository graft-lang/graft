///|
/// Implementation of `#@<alias>.enum_meta` — generates exhaustive
/// `<Enum>::variant_name(self) -> String` and `<Enum>::is_<snake_variant>(self) -> Bool`
/// methods for compiler enums (including generic and payload-carrying enums).

///|
/// Expands `#@<alias>.enum_meta` on an `enum` declaration.
fn expand_enum_meta(
  _ctx : @elab.DeclCtx,
  site : @elab.DeclSite,
) -> @elab.DeclOut raise @elab.ElabFail {
  let (macro_alias, name, target, args, span) = match site {
    Attr(macro_alias~, name~, target~, args~, span~) =>
      (macro_alias, name, target, args, span)
    ConstExpr(span~, ..) | ConstTag(span~, ..) | ItemMacro(span~, ..) =>
      raise @elab.ElabFail::error(
        "#@graft_macros.enum_meta only applies as an attribute on enum declarations",
        span~,
      )
  }
  let label = decl_macro_label(macro_alias, name, "enum_meta")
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
      "\{label} cannot generate metadata for empty enum '\{enum_name}'",
      span~,
    )
  }
  let mut emit_predicates = true
  let mut name_fn = "variant_name"
  let mut pred_prefix = "is_"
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
          "predicates" =>
            match raw_val {
              "true" => emit_predicates = true
              "false" => emit_predicates = false
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: 'predicates' expects true or false (got '\{raw_val}')",
                  span~,
                )
            }
          "name_fn" | "tag_fn" =>
            match @elab.unescape_string_lit(raw_val) {
              Some(s) if is_valid_ident(s) => name_fn = s
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: '\{key}' expects a valid identifier string literal (got '\{raw_val}')",
                  span~,
                )
            }
          "prefix" =>
            match @elab.unescape_string_lit(raw_val) {
              Some(s) if is_valid_ident(s) => pred_prefix = s
              _ =>
                raise @elab.ElabFail::error(
                  "\{label}: 'prefix' expects a valid identifier string literal (got '\{raw_val}')",
                  span~,
                )
            }
          _ =>
            raise @elab.ElabFail::error(
              "\{label}: unknown option '\{key}' (supported: predicates=Bool, name_fn=\"...\", prefix=\"...\", names_only)",
              span~,
            )
        }
      }
      None =>
        match item {
          "names_only" => emit_predicates = false
          _ =>
            raise @elab.ElabFail::error(
              "\{label}: unknown flag '\{item}' (supported: names_only, predicates=Bool, name_fn=\"...\", prefix=\"...\")",
              span~,
            )
        }
    }
  }
  let is_pub = ev.vis.is_pub()
  let qb = @elab.QuoteBuilder::new()
  let has_items : Ref[Bool] = { val: false, }
  emit_item_header(
    qb,
    has_items,
    "Returns the exact constructor name of `self`.",
    is_pub~,
  )
  qb.push_tokens("#inline\n")
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, ev.type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(enum_name))
  qb.push_tokens("::")
  qb.push_ident(@elab.Ident::raw(name_fn))
  qb.push_tokens("(self : ")
  emit_generic_self_ty(qb, enum_name, ev.type_params)
  qb.push_tokens(") -> String {\n  match self {\n")
  for v in ev.variants {
    qb.push_tokens("    ")
    emit_variant_match_pat(qb, v)
    qb.push_tokens(" => ")
    qb.push_lit(@elab.Lit::str(v.name))
    qb.push_tokens("\n")
  }
  qb.push_tokens("  }\n}")
  if emit_predicates {
    let seen_preds : Map[String, String] = Map([])
    let single_variant = ev.variants.length() == 1
    for v in ev.variants {
      let snake = pascal_to_snake(v.name)
      let pred_name = "\{pred_prefix}\{snake}"
      if pred_name == name_fn {
        raise @elab.ElabFail::error(
          "\{label}: predicate '\{pred_name}' for variant '\{v.name}' collides with '\{name_fn}'",
          span~,
        )
      }
      if seen_preds.get(pred_name) is Some(prev) {
        raise @elab.ElabFail::error(
          "\{label}: variants '\{prev}' and '\{v.name}' both map to predicate '\{pred_name}'",
          span~,
        )
      }
      seen_preds[pred_name] = v.name
      emit_item_header(
        qb,
        has_items,
        "Returns `true` when `self` is `\{v.name}`.",
        is_pub~,
      )
      qb.push_tokens("#inline\n")
      emit_fn_vis(qb, is_pub)
      qb.push_tokens("fn")
      emit_generic_params(qb, ev.type_params)
      qb.push_tokens(" ")
      qb.push_ident(@elab.Ident::raw(enum_name))
      qb.push_tokens("::")
      qb.push_ident(@elab.Ident::raw(pred_name))
      qb.push_tokens("(self : ")
      emit_generic_self_ty(qb, enum_name, ev.type_params)
      qb.push_tokens(") -> Bool {\n")
      if single_variant {
        qb.push_tokens("  match self {\n    ")
        emit_variant_match_pat(qb, v)
        qb.push_tokens(" => true\n  }\n}")
      } else {
        qb.push_tokens("  self is ")
        emit_variant_match_pat(qb, v)
        qb.push_tokens("\n}")
      }
    }
  }
  let n = ev.variants.length()
  @elab.DeclOut::items(qb.finish(), detail="enum_meta(\{n} variant(s))")
}
