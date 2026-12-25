///|
/// Implementation of `#@<alias>.derive_visit` — generates warning-free
/// `tag_name`, `visit_<suffix>`, and `map_<suffix>` traversal/rewrite methods
/// for compiler IR `struct` and `enum` declarations (`Option`, `Array`,
/// `FixedArray`, 2/3-tuples, generics, `#doc(hidden)`, and optional `raise`).

///|
priv struct VisitOpts {
  target : String
  suffix : String
  gen_tag : Bool
  gen_visit : Bool
  gen_map : Bool
  hidden : Bool
  raise_spec : String
}

///|
priv enum FieldShape {
  Direct
  Opt(FieldShape)
  Arr(FieldShape)
  FixedArr(FieldShape)
  Pair(FieldShape?, FieldShape?)
  Triple(FieldShape?, FieldShape?, FieldShape?)
}

///|
fn strip_opt_quotes(raw : String) -> String {
  @elab.unescape_string_lit(raw).unwrap_or(raw.trim().to_owned())
}

///|
fn is_upper_type_ident(s : String) -> Bool {
  let n = s.length()
  if n == 0 || !is_ascii_upper(s.code_unit_at(0).to_int()) {
    return false
  }
  for i in 1..<n {
    if !is_ident_cont_cu(s.code_unit_at(i).to_int()) {
      return false
    }
  }
  true
}

///|
fn is_snake_ident(s : String) -> Bool {
  let n = s.length()
  if n == 0 {
    return false
  }
  let c0 = s.code_unit_at(0).to_int()
  if !is_ascii_lower(c0) && c0 != 0x5f {
    return false
  }
  for i in 1..<n {
    if !is_ident_cont_cu(s.code_unit_at(i).to_int()) {
      return false
    }
  }
  true
}

///|
fn target_default_suffix(raw : String) -> String {
  let mut bare = raw.trim().to_owned()
  if bare.find("[") is Some(bi) {
    bare = bare.clamped_view(start=0, end=bi).to_owned()
  }
  let mut last_dot = -1
  for i in 0..<bare.length() {
    if bare.code_unit_at(i).to_int() == 0x2e {
      last_dot = i
    }
  }
  if last_dot >= 0 && last_dot + 1 < bare.length() {
    bare = bare.clamped_view(start=last_dot + 1, end=bare.length()).to_owned()
  }
  let out = pascal_to_snake(bare)
  if out.is_empty() {
    "target"
  } else {
    out
  }
}

///|
fn unwrap_delim_inner(
  s : String,
  open_cu : Int,
  close_cu : Int,
  prefix_len : Int,
) -> String? {
  let inner = s.clamped_view(start=prefix_len, end=s.length() - 1).to_owned()
  let mut depth = 0
  for i in 0..<inner.length() {
    let cu = inner.code_unit_at(i).to_int()
    if cu == open_cu {
      depth = depth + 1
    } else if cu == close_cu {
      if depth == 0 {
        return None
      }
      depth = depth - 1
    }
  }
  if depth == 0 {
    Some(inner)
  } else {
    None
  }
}

///|
fn unwrap_paren_tuple(s : String) -> String? {
  if s.has_prefix("(") && s.has_suffix(")") && s.length() >= 2 {
    unwrap_delim_inner(s, 0x28, 0x29, 1)
  } else {
    None
  }
}

///|
fn parse_bool_opt(
  macro_name : String,
  key : String,
  val : String,
  span : @elab.Span,
) -> Bool raise @elab.ElabFail {
  if val == "true" {
    true
  } else if val == "false" {
    false
  } else {
    raise @elab.ElabFail::error(
      "\{macro_name}: '\{key}' must be true or false (got '\{val}')",
      span~,
    )
  }
}

///|
fn ty_matches_target(
  ty : @elab.Ty,
  target_ty : @elab.Ty,
  self_name : String,
  target_is_self : Bool,
) -> Bool {
  if ty == target_ty {
    return true
  }
  match (ty, target_ty) {
    (Named(tr, args), Named(ttr, targs)) => {
      if tr.name != ttr.name ||
        (!tr.pkg.is_empty() && !ttr.pkg.is_empty() && tr.pkg != ttr.pkg) {
        return false
      }
      if target_is_self && tr.name == self_name && targs.is_empty() {
        return true
      }
      if args.length() != targs.length() {
        return false
      }
      for i in 0..<args.length() {
        if !ty_matches_target(args[i], targs[i], self_name, false) {
          return false
        }
      }
      true
    }
    (Option(a), Option(b)) => ty_matches_target(a, b, self_name, false)
    (Tuple(xs), Tuple(ys)) => {
      if xs.length() != ys.length() {
        return false
      }
      for i in 0..<xs.length() {
        if !ty_matches_target(xs[i], ys[i], self_name, false) {
          return false
        }
      }
      true
    }
    (Skolem(name=a, ..), Skolem(name=b, ..)) => a == b
    (Param(a), Skolem(name=b, ..)) | (Skolem(name=a, ..), Param(b)) => a == b
    _ => false
  }
}

///|
fn classify_ty_shape(
  field_ty : @elab.Ty,
  target_ty : @elab.Ty,
  self_name : String,
  target_is_self : Bool,
) -> FieldShape? {
  if ty_matches_target(field_ty, target_ty, self_name, target_is_self) {
    return Some(Direct)
  }
  let rec = fn(sub : @elab.Ty) {
    classify_ty_shape(sub, target_ty, self_name, target_is_self)
  }
  match field_ty {
    Option(inner) => rec(inner).map(fn(s) { Opt(s) })
    Named(tr, args) if args.length() == 1 =>
      match tr.name {
        "Option" => rec(args[0]).map(fn(s) { Opt(s) })
        "Array" => rec(args[0]).map(fn(s) { Arr(s) })
        "FixedArray" => rec(args[0]).map(fn(s) { FixedArr(s) })
        _ => None
      }
    Tuple(elems) =>
      if elems.length() == 1 {
        rec(elems[0])
      } else if elems.length() == 2 {
        let (s0, s1) = (rec(elems[0]), rec(elems[1]))
        if s0 is Some(_) || s1 is Some(_) {
          Some(Pair(s0, s1))
        } else {
          None
        }
      } else if elems.length() == 3 {
        let (s0, s1, s2) = (rec(elems[0]), rec(elems[1]), rec(elems[2]))
        if s0 is Some(_) || s1 is Some(_) || s2 is Some(_) {
          Some(Triple(s0, s1, s2))
        } else {
          None
        }
      } else {
        None
      }
    _ => None
  }
}

///|
fn emit_visit_stmt(
  qb : @elab.QuoteBuilder,
  shape : FieldShape,
  emit_expr : (@elab.QuoteBuilder) -> Unit,
  depth : Int,
  scope : @elab.ScopeId,
) -> Unit {
  match shape {
    Direct => {
      qb.push_tokens("f(")
      emit_expr(qb)
      qb.push_tokens(")\n")
    }
    Opt(inner) => {
      let v = @elab.Ident::hygienic("__v\{depth}", scope)
      qb.push_tokens("match ")
      emit_expr(qb)
      qb.push_tokens(" {\n  Some(")
      qb.push_ident(v)
      qb.push_tokens(") => {\n    ")
      emit_visit_stmt(qb, inner, fn(b) { b.push_ident(v) }, depth + 1, scope)
      qb.push_tokens("  }\n  None => ()\n}\n")
    }
    Arr(inner) | FixedArr(inner) => {
      let v = @elab.Ident::hygienic("__v\{depth}", scope)
      qb.push_tokens("for ")
      qb.push_ident(v)
      qb.push_tokens(" in ")
      emit_expr(qb)
      qb.push_tokens(" {\n  ")
      emit_visit_stmt(qb, inner, fn(b) { b.push_ident(v) }, depth + 1, scope)
      qb.push_tokens("}\n")
    }
    Pair(s0, s1) => {
      let p = @elab.Ident::hygienic("__p\{depth}", scope)
      qb.push_tokens("let ")
      qb.push_ident(p)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("\n")
      if s0 is Some(a) {
        emit_visit_stmt(
          qb,
          a,
          fn(b) {
            b.push_ident(p)
            b.push_tokens(".0")
          },
          depth + 1,
          scope,
        )
      }
      if s1 is Some(b_sh) {
        emit_visit_stmt(
          qb,
          b_sh,
          fn(b) {
            b.push_ident(p)
            b.push_tokens(".1")
          },
          depth + 1,
          scope,
        )
      }
    }
    Triple(s0, s1, s2) => {
      let p = @elab.Ident::hygienic("__p\{depth}", scope)
      qb.push_tokens("let ")
      qb.push_ident(p)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("\n")
      if s0 is Some(a) {
        emit_visit_stmt(
          qb,
          a,
          fn(b) {
            b.push_ident(p)
            b.push_tokens(".0")
          },
          depth + 1,
          scope,
        )
      }
      if s1 is Some(b_sh) {
        emit_visit_stmt(
          qb,
          b_sh,
          fn(b) {
            b.push_ident(p)
            b.push_tokens(".1")
          },
          depth + 1,
          scope,
        )
      }
      if s2 is Some(c) {
        emit_visit_stmt(
          qb,
          c,
          fn(b) {
            b.push_ident(p)
            b.push_tokens(".2")
          },
          depth + 1,
          scope,
        )
      }
    }
  }
}

///|
fn emit_map_expr(
  qb : @elab.QuoteBuilder,
  shape : FieldShape,
  emit_expr : (@elab.QuoteBuilder) -> Unit,
  depth : Int,
  scope : @elab.ScopeId,
) -> Unit {
  match shape {
    Direct => {
      qb.push_tokens("f(")
      emit_expr(qb)
      qb.push_tokens(")")
    }
    Opt(inner) => {
      let v = @elab.Ident::hygienic("__v\{depth}", scope)
      qb.push_tokens("match ")
      emit_expr(qb)
      qb.push_tokens(" { Some(")
      qb.push_ident(v)
      qb.push_tokens(") => Some(")
      emit_map_expr(qb, inner, fn(b) { b.push_ident(v) }, depth + 1, scope)
      qb.push_tokens("); None => None }")
    }
    Arr(inner) => {
      let src = @elab.Ident::hygienic("__src\{depth}", scope)
      let n = @elab.Ident::hygienic("__n\{depth}", scope)
      let v = @elab.Ident::hygienic("__v\{depth}", scope)
      let out = @elab.Ident::hygienic("__out\{depth}", scope)
      qb.push_tokens("{ let ")
      qb.push_ident(src)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("; let ")
      qb.push_ident(n)
      qb.push_tokens(" = ")
      qb.push_ident(src)
      qb.push_tokens(".length(); if ")
      qb.push_ident(n)
      qb.push_tokens(" == 0 { ")
      qb.push_ident(src)
      qb.push_tokens(" } else { let ")
      qb.push_ident(out)
      qb.push_tokens(" = Array(capacity=")
      qb.push_ident(n)
      qb.push_tokens("); for ")
      qb.push_ident(v)
      qb.push_tokens(" in ")
      qb.push_ident(src)
      qb.push_tokens(" { ")
      qb.push_ident(out)
      qb.push_tokens(".push(")
      emit_map_expr(qb, inner, fn(b) { b.push_ident(v) }, depth + 1, scope)
      qb.push_tokens(") }; ")
      qb.push_ident(out)
      qb.push_tokens(" } }")
    }
    FixedArr(inner) => {
      let src = @elab.Ident::hygienic("__src\{depth}", scope)
      let n = @elab.Ident::hygienic("__n\{depth}", scope)
      let out = @elab.Ident::hygienic("__out\{depth}", scope)
      let idx = @elab.Ident::hygienic("__i\{depth}", scope)
      qb.push_tokens("{ let ")
      qb.push_ident(src)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("; let ")
      qb.push_ident(n)
      qb.push_tokens(" = ")
      qb.push_ident(src)
      qb.push_tokens(".length(); if ")
      qb.push_ident(n)
      qb.push_tokens(" == 0 { ")
      qb.push_ident(src)
      qb.push_tokens(" } else { let ")
      qb.push_ident(out)
      qb.push_tokens(" = FixedArray::make(")
      qb.push_ident(n)
      qb.push_tokens(", ")
      emit_map_expr(
        qb,
        inner,
        fn(b) {
          b.push_ident(src)
          b.push_tokens("[0]")
        },
        depth + 1,
        scope,
      )
      qb.push_tokens("); for ")
      qb.push_ident(idx)
      qb.push_tokens(" in 1..<")
      qb.push_ident(n)
      qb.push_tokens(" { ")
      qb.push_ident(out)
      qb.push_tokens("[")
      qb.push_ident(idx)
      qb.push_tokens("] = ")
      emit_map_expr(
        qb,
        inner,
        fn(b) {
          b.push_ident(src)
          b.push_tokens("[")
          b.push_ident(idx)
          b.push_tokens("]")
        },
        depth + 1,
        scope,
      )
      qb.push_tokens(" }; ")
      qb.push_ident(out)
      qb.push_tokens(" } }")
    }
    Pair(s0, s1) => {
      let p = @elab.Ident::hygienic("__p\{depth}", scope)
      qb.push_tokens("{ let ")
      qb.push_ident(p)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("; (")
      match s0 {
        Some(a) =>
          emit_map_expr(
            qb,
            a,
            fn(b) {
              b.push_ident(p)
              b.push_tokens(".0")
            },
            depth + 1,
            scope,
          )
        None => {
          qb.push_ident(p)
          qb.push_tokens(".0")
        }
      }
      qb.push_tokens(", ")
      match s1 {
        Some(b_sh) =>
          emit_map_expr(
            qb,
            b_sh,
            fn(b) {
              b.push_ident(p)
              b.push_tokens(".1")
            },
            depth + 1,
            scope,
          )
        None => {
          qb.push_ident(p)
          qb.push_tokens(".1")
        }
      }
      qb.push_tokens(") }")
    }
    Triple(s0, s1, s2) => {
      let p = @elab.Ident::hygienic("__p\{depth}", scope)
      qb.push_tokens("{ let ")
      qb.push_ident(p)
      qb.push_tokens(" = ")
      emit_expr(qb)
      qb.push_tokens("; (")
      match s0 {
        Some(a) =>
          emit_map_expr(
            qb,
            a,
            fn(b) {
              b.push_ident(p)
              b.push_tokens(".0")
            },
            depth + 1,
            scope,
          )
        None => {
          qb.push_ident(p)
          qb.push_tokens(".0")
        }
      }
      qb.push_tokens(", ")
      match s1 {
        Some(b_sh) =>
          emit_map_expr(
            qb,
            b_sh,
            fn(b) {
              b.push_ident(p)
              b.push_tokens(".1")
            },
            depth + 1,
            scope,
          )
        None => {
          qb.push_ident(p)
          qb.push_tokens(".1")
        }
      }
      qb.push_tokens(", ")
      match s2 {
        Some(c) =>
          emit_map_expr(
            qb,
            c,
            fn(b) {
              b.push_ident(p)
              b.push_tokens(".2")
            },
            depth + 1,
            scope,
          )
        None => {
          qb.push_ident(p)
          qb.push_tokens(".2")
        }
      }
      qb.push_tokens(") }")
    }
  }
}

///|
fn parse_visit_opts(
  raw_body : String,
  is_enum : Bool,
  span : @elab.Span,
) -> VisitOpts raise @elab.ElabFail {
  let mut target = ""
  let mut suffix = ""
  let mut gen_tag = is_enum
  let mut gen_visit = true
  let mut gen_map = true
  let mut hidden = false
  let mut raise_spec = ""
  for part in split_top_level_csv(raw_body) {
    guard find_top_level_eq(part) is Some(eq_i) else {
      raise @elab.ElabFail::error(
        "derive_visit: expected key = value option, got '\{part}'",
        span~,
      )
    }
    let key = part.clamped_view(start=0, end=eq_i).to_owned().trim().to_owned()
    let val = strip_opt_quotes(
      part.clamped_view(start=eq_i + 1, end=part.length()).to_owned(),
    )
    if key == "target" {
      target = val
    } else if key == "suffix" {
      if !is_snake_ident(val) {
        raise @elab.ElabFail::error(
          "derive_visit: invalid suffix '\{val}'",
          span~,
        )
      }
      suffix = val
    } else if key == "gen" {
      gen_tag = false
      gen_visit = false
      gen_map = false
      let modes = split_top_level_csv(val)
      if modes.is_empty() {
        raise @elab.ElabFail::error(
          "derive_visit: 'gen' option must not be empty",
          span~,
        )
      }
      for m in modes {
        if m == "tag" {
          gen_tag = true
        } else if m == "visit" {
          gen_visit = true
        } else if m == "map" {
          gen_map = true
        } else {
          raise @elab.ElabFail::error(
            "derive_visit: unknown gen mode '\{m}'",
            span~,
          )
        }
      }
    } else if key == "hidden" {
      hidden = parse_bool_opt("derive_visit", "hidden", val, span)
    } else if key == "raise" {
      raise_spec = val
    } else {
      raise @elab.ElabFail::error("derive_visit: unknown option '\{key}'", span~)
    }
  }
  { target, suffix, gen_tag, gen_visit, gen_map, hidden, raise_spec, }
}

///|
fn emit_raise_clause(
  qb : @elab.QuoteBuilder,
  raise_spec : String,
  raise_ty : @elab.Ty?,
) -> Unit {
  let rt = raise_spec.trim().to_owned()
  if rt.is_empty() {
    ()
  } else if rt == "?" {
    qb.push_tokens(" raise?")
  } else {
    qb.push_tokens(" raise ")
    match raise_ty {
      Some(t) => qb.push_ty(t)
      None => qb.push_syntax(@elab.Syntax::from_raw(rt, kind=Type))
    }
  }
}

///|
fn emit_visit_tag_fn(
  qb : @elab.QuoteBuilder,
  has_items : Ref[Bool],
  name : String,
  type_params : Array[String],
  is_enum : Bool,
  variants : Array[@elab.VariantView],
  is_pub : Bool,
  hidden : Bool,
) -> Unit {
  emit_item_header(
    qb,
    has_items,
    "Returns the canonical constructor tag name of `\{name}`.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(name))
  qb.push_tokens("::tag_name(self : ")
  emit_generic_self_ty(qb, name, type_params)
  qb.push_tokens(") -> String {\n")
  if is_enum {
    qb.push_tokens("  match self {\n")
    for v in variants {
      qb.push_tokens("    ")
      emit_variant_match_pat(qb, v)
      qb.push_tokens(" => ")
      qb.push_lit(@elab.Lit::str(v.name))
      qb.push_tokens("\n")
    }
    qb.push_tokens("  }\n}")
  } else {
    qb.push_tokens("  ignore(self)\n  ")
    qb.push_lit(@elab.Lit::str(name))
    qb.push_tokens("\n}")
  }
}

///|
fn emit_visit_fn(
  qb : @elab.QuoteBuilder,
  has_items : Ref[Bool],
  name : String,
  type_params : Array[String],
  is_enum : Bool,
  fields : Array[@elab.FieldView],
  variants : Array[@elab.VariantView],
  target_ty : @elab.Ty,
  target_label : String,
  suffix : String,
  target_is_self : Bool,
  raise_spec : String,
  raise_ty : @elab.Ty?,
  is_pub : Bool,
  hidden : Bool,
  scope : @elab.ScopeId,
) -> Unit {
  emit_item_header(
    qb,
    has_items,
    "Visits direct `\{target_label}` children of `\{name}`.",
    is_pub~,
    hidden~,
  )
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(name))
  qb.push_tokens("::")
  qb.push_ident(@elab.Ident::raw("visit_\{suffix}"))
  qb.push_tokens("(self : ")
  emit_generic_self_ty(qb, name, type_params)
  qb.push_tokens(", f : (")
  if target_is_self {
    emit_generic_self_ty(qb, name, type_params)
  } else {
    qb.push_ty(target_ty)
  }
  qb.push_tokens(") -> Unit")
  emit_raise_clause(qb, raise_spec, raise_ty)
  qb.push_tokens(") -> Unit")
  emit_raise_clause(qb, raise_spec, raise_ty)
  qb.push_tokens(" {\n")
  if is_enum {
    let mut any_match = false
    let variant_shapes : Array[(@elab.VariantView, Array[FieldShape?], Bool)] = []
    for v in variants {
      let shapes : Array[FieldShape?] = []
      let mut has_m = false
      for f in v.fields {
        let sh = classify_ty_shape(f.ty, target_ty, name, target_is_self)
        if sh is Some(_) {
          has_m = true
          any_match = true
        }
        shapes.push(sh)
      }
      variant_shapes.push((v, shapes, has_m))
    }
    if !any_match {
      qb.push_tokens("  ignore(self)\n  ignore(f)\n}")
    } else {
      qb.push_tokens("  match self {\n")
      for entry in variant_shapes {
        let (v, shapes, has_m) = entry
        if !has_m {
          qb.push_tokens("    ")
          emit_variant_match_pat(qb, v)
          qb.push_tokens(" => ()\n")
        } else {
          qb.push_tokens("    ")
          qb.push_ident(@elab.Ident::raw(v.name))
          qb.push_tokens("(")
          let mut emitted_pat = false
          let mut omitted_labeled = false
          let bound_items : Array[(@elab.Ident, FieldShape)] = []
          for i, f in v.fields {
            match (f.label, shapes[i]) {
              (None, Some(sh)) => {
                if emitted_pat {
                  qb.push_tokens(", ")
                }
                emitted_pat = true
                let b = @elab.Ident::hygienic("__f\{i}", scope)
                qb.push_ident(b)
                bound_items.push((b, sh))
              }
              (None, None) => {
                if emitted_pat {
                  qb.push_tokens(", ")
                }
                emitted_pat = true
                qb.push_tokens("_")
              }
              (Some(lbl), Some(sh)) => {
                if emitted_pat {
                  qb.push_tokens(", ")
                }
                emitted_pat = true
                let b = @elab.Ident::hygienic("__f\{i}", scope)
                qb.push_ident(@elab.Ident::raw(lbl))
                qb.push_tokens("=")
                qb.push_ident(b)
                bound_items.push((b, sh))
              }
              (Some(_), None) => omitted_labeled = true
            }
          }
          if omitted_labeled {
            if emitted_pat {
              qb.push_tokens(", ")
            }
            qb.push_tokens("..")
          }
          qb.push_tokens(") => {\n")
          for pair in bound_items {
            let (b, sh) = pair
            qb.push_tokens("      ")
            emit_visit_stmt(qb, sh, fn(bld) { bld.push_ident(b) }, 0, scope)
          }
          qb.push_tokens("    }\n")
        }
      }
      qb.push_tokens("  }\n}")
    }
  } else {
    let matched : Array[(@elab.FieldView, FieldShape)] = []
    for f in fields {
      if classify_ty_shape(f.ty, target_ty, name, target_is_self) is Some(sh) {
        matched.push((f, sh))
      }
    }
    if matched.is_empty() {
      qb.push_tokens("  ignore(self)\n  ignore(f)\n}")
    } else {
      for pair in matched {
        let (f, sh) = pair
        qb.push_tokens("  ")
        emit_visit_stmt(
          qb,
          sh,
          fn(bld) {
            bld.push_tokens("self.")
            bld.push_ident(@elab.Ident::raw(f.name))
          },
          0,
          scope,
        )
      }
      qb.push_tokens("}")
    }
  }
}

///|
fn emit_map_fn(
  qb : @elab.QuoteBuilder,
  has_items : Ref[Bool],
  name : String,
  type_params : Array[String],
  is_enum : Bool,
  fields : Array[@elab.FieldView],
  variants : Array[@elab.VariantView],
  target_ty : @elab.Ty,
  target_label : String,
  suffix : String,
  target_is_self : Bool,
  raise_spec : String,
  raise_ty : @elab.Ty?,
  is_pub : Bool,
  hidden : Bool,
  scope : @elab.ScopeId,
) -> Unit {
  emit_item_header(
    qb,
    has_items,
    "Rewrites direct `\{target_label}` children of `\{name}` via `f`.",
    is_pub~,
    hidden~,
  )
  qb.push_tokens("#owned(self)\n")
  emit_fn_vis(qb, is_pub)
  qb.push_tokens("fn")
  emit_generic_params(qb, type_params)
  qb.push_tokens(" ")
  qb.push_ident(@elab.Ident::raw(name))
  qb.push_tokens("::")
  qb.push_ident(@elab.Ident::raw("map_\{suffix}"))
  qb.push_tokens("(self : ")
  emit_generic_self_ty(qb, name, type_params)
  qb.push_tokens(", f : (")
  if target_is_self {
    emit_generic_self_ty(qb, name, type_params)
  } else {
    qb.push_ty(target_ty)
  }
  qb.push_tokens(") -> ")
  if target_is_self {
    emit_generic_self_ty(qb, name, type_params)
  } else {
    qb.push_ty(target_ty)
  }
  emit_raise_clause(qb, raise_spec, raise_ty)
  qb.push_tokens(") -> ")
  emit_generic_self_ty(qb, name, type_params)
  emit_raise_clause(qb, raise_spec, raise_ty)
  qb.push_tokens(" {\n")
  if is_enum {
    let mut any_match = false
    let variant_shapes : Array[(@elab.VariantView, Array[FieldShape?], Bool)] = []
    for v in variants {
      let shapes : Array[FieldShape?] = []
      let mut has_m = false
      for f in v.fields {
        let sh = classify_ty_shape(f.ty, target_ty, name, target_is_self)
        if sh is Some(_) {
          has_m = true
          any_match = true
        }
        shapes.push(sh)
      }
      variant_shapes.push((v, shapes, has_m))
    }
    if !any_match {
      qb.push_tokens("  ignore(f)\n  self\n}")
    } else {
      qb.push_tokens("  match self {\n")
      for entry in variant_shapes {
        let (v, shapes, has_m) = entry
        if !has_m {
          qb.push_tokens("    ")
          emit_variant_match_pat(qb, v)
          qb.push_tokens(" => self\n")
        } else {
          qb.push_tokens("    ")
          qb.push_ident(@elab.Ident::raw(v.name))
          qb.push_tokens("(")
          let binders : Array[@elab.Ident] = []
          for i, f in v.fields {
            if i > 0 {
              qb.push_tokens(", ")
            }
            let b = @elab.Ident::hygienic("__f\{i}", scope)
            binders.push(b)
            match f.label {
              None => qb.push_ident(b)
              Some(lbl) => {
                qb.push_ident(@elab.Ident::raw(lbl))
                qb.push_tokens("=")
                qb.push_ident(b)
              }
            }
          }
          qb.push_tokens(") => ")
          qb.push_ident(@elab.Ident::raw(v.name))
          qb.push_tokens("(")
          for i, f in v.fields {
            if i > 0 {
              qb.push_tokens(", ")
            }
            let b = binders[i]
            match f.label {
              Some(lbl) => {
                qb.push_ident(@elab.Ident::raw(lbl))
                qb.push_tokens("=")
              }
              None => ()
            }
            match shapes[i] {
              Some(sh) =>
                emit_map_expr(qb, sh, fn(bld) { bld.push_ident(b) }, 0, scope)
              None => qb.push_ident(b)
            }
          }
          qb.push_tokens(")\n")
        }
      }
      qb.push_tokens("  }\n}")
    }
  } else {
    let field_shapes : Array[(@elab.FieldView, FieldShape?, @elab.Ident)] = []
    let mut any_match = false
    for i, f in fields {
      let sh = classify_ty_shape(f.ty, target_ty, name, target_is_self)
      if sh is Some(_) {
        any_match = true
      }
      field_shapes.push((f, sh, @elab.Ident::hygienic("__f\{i}", scope)))
    }
    if !any_match {
      qb.push_tokens("  ignore(f)\n  self\n}")
    } else {
      qb.push_tokens("  let { ")
      for i, entry in field_shapes {
        if i > 0 {
          qb.push_tokens(", ")
        }
        let (f, _, b) = entry
        qb.push_ident(@elab.Ident::raw(f.name))
        qb.push_tokens(": ")
        qb.push_ident(b)
      }
      qb.push_tokens(" } = self\n  {\n")
      for entry in field_shapes {
        let (f, sh, b) = entry
        qb.push_tokens("    ")
        qb.push_ident(@elab.Ident::raw(f.name))
        qb.push_tokens(": ")
        match sh {
          Some(s) =>
            emit_map_expr(qb, s, fn(bld) { bld.push_ident(b) }, 0, scope)
          None => qb.push_ident(b)
        }
        qb.push_tokens(",\n")
      }
      qb.push_tokens("  }\n}")
    }
  }
}

///|
/// Expands `#@<alias>.derive_visit` on a compiler IR `struct` or `enum`.
fn expand_derive_visit(
  ctx : @elab.DeclCtx,
  site : @elab.DeclSite,
) -> @elab.DeclOut raise @elab.ElabFail {
  let (macro_alias, mname, target_decl, args, span) = match site {
    Attr(macro_alias~, name~, target~, args~, span~) =>
      (macro_alias, name, target, args, span)
    ConstExpr(span~, ..) | ConstTag(span~, ..) | ItemMacro(span~, ..) =>
      raise @elab.ElabFail::error(
        "#@graft_macros.derive_visit only applies as an attribute on struct or enum declarations",
        span~,
      )
  }
  let label = decl_macro_label(macro_alias, mname, "derive_visit")
  let (is_enum, name, pkg, is_pub, type_params, fields, variants) : (
    Bool,
    String,
    String,
    Bool,
    Array[String],
    Array[@elab.FieldView],
    Array[@elab.VariantView],
  ) = match target_decl {
    Enum(ev) =>
      (
        true,
        ev.name,
        ev.pkg,
        ev.vis.is_pub(),
        ev.type_params,
        [],
        ev.variants,
      )
    Struct(sv) =>
      (
        false,
        sv.name,
        sv.pkg,
        sv.vis.is_pub(),
        sv.type_params,
        sv.fields,
        [],
      )
    other =>
      raise @elab.ElabFail::error(
        "\{label} only applies to struct or enum declarations (got '\{decl_kind_name(other)}')",
        span~,
      )
  }
  if name.is_empty() {
    raise @elab.ElabFail::error(
      "\{label} requires a named struct or enum",
      span~,
    )
  }
  let opts = parse_visit_opts(args.raw, is_enum, span)
  let self_ty_args = type_params.map(fn(tp) {
    @elab.Ty::Skolem(id=0, name=tp, level=0)
  })
  let self_ty = @elab.Ty::Named(@elab.TypeRef::new(pkg, name), self_ty_args)
  let target_ty = if opts.target.is_empty() {
    self_ty
  } else {
    ctx.resolve_type(@elab.Syntax::from_raw(opts.target, kind=Type))
  }
  let target_is_self = opts.target.is_empty() ||
    ty_matches_target(target_ty, self_ty, name, true)
  let target_label = if target_is_self {
    if type_params.is_empty() {
      name
    } else {
      "\{name}[\{type_params.join(", ")}]"
    }
  } else {
    opts.target
  }
  let eff_suffix = if !opts.suffix.is_empty() {
    opts.suffix
  } else if target_is_self {
    "children"
  } else {
    target_default_suffix(target_label)
  }
  let rt = opts.raise_spec.trim().to_owned()
  let raise_ty : @elab.Ty? = if rt.is_empty() || rt == "?" {
    None
  } else {
    Some(ctx.resolve_type(@elab.Syntax::from_raw(rt, kind=Type)))
  }
  let scope = ctx.fresh_scope()
  let qb = @elab.QuoteBuilder::new()
  let has_items : Ref[Bool] = { val: false, }
  let mut count = 0
  if opts.gen_tag {
    emit_visit_tag_fn(
      qb,
      has_items,
      name,
      type_params,
      is_enum,
      variants,
      is_pub,
      opts.hidden,
    )
    count = count + 1
  }
  if opts.gen_visit {
    emit_visit_fn(
      qb,
      has_items,
      name,
      type_params,
      is_enum,
      fields,
      variants,
      target_ty,
      target_label,
      eff_suffix,
      target_is_self,
      opts.raise_spec,
      raise_ty,
      is_pub,
      opts.hidden,
      scope,
    )
    count = count + 1
  }
  if opts.gen_map {
    emit_map_fn(
      qb,
      has_items,
      name,
      type_params,
      is_enum,
      fields,
      variants,
      target_ty,
      target_label,
      eff_suffix,
      target_is_self,
      opts.raise_spec,
      raise_ty,
      is_pub,
      opts.hidden,
      scope,
    )
    count = count + 1
  }
  @elab.DeclOut::items(
    qb.finish(),
    detail="derive_visit(\{name}, target=\{target_label}, \{count} methods)",
  )
}
