///|
fn make_field(name : String, ty : @elab.Ty) -> @elab.FieldView {
  {
    name,
    ty,
    mutable: false,
    vis: Pub,
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  }
}

///|
fn make_struct_decl(
  name : String,
  fields : Array[@elab.FieldView],
  pkg~ : String = "demo/app",
) -> @elab.DeclView {
  Struct(
    {
      name,
      pkg,
      vis: Pub,
      type_params: [],
      fields,
      attrs: [],
      doc: "",
      span: @elab.Span::empty(),
    },
  )
}

///|
fn make_ide_site(
  query : @elab.IdeQuery,
  raw_body : String,
  offset : Int,
  target_decl? : @elab.DeclView,
  use_virtual_part~ : Bool = false,
) -> @elab.IdeSite {
  let parts : Array[@elab.TextPart] = if use_virtual_part {
    [
      {
        site_id: 1,
        part_idx: 0,
        text: raw_body,
        span: @elab.Span::new(
          VirtualPart(site_id=1, part_idx=0),
          0,
          raw_body.length(),
        ),
      },
    ]
  } else {
    []
  }
  {
    query,
    site_kind: "attr",
    macro_alias: "demo",
    name: "table",
    delim: "paren",
    parts,
    splices: [],
    args: [],
    raw_body,
    target_decl,
    cursor_part_idx: if use_virtual_part { 0 } else { -1 },
    cursor_offset: offset,
    expected_ty: None,
    locals: [],
    span: @elab.Span::empty(),
  }
}

///|
test "elab/syntax: parse_non_neg_int, parse_signed_i32, parse_bool_lit" {
  assert_eq(@elab.parse_non_neg_int("0"), Some(0))
  assert_eq(@elab.parse_non_neg_int("  42 "), Some(42))
  assert_eq(@elab.parse_non_neg_int("2147483647"), Some(2147483647))
  assert_eq(@elab.parse_non_neg_int("2147483648"), None)
  assert_eq(@elab.parse_non_neg_int("-1"), None)
  assert_eq(@elab.parse_non_neg_int("+1"), None)
  assert_eq(@elab.parse_non_neg_int(""), None)
  assert_eq(@elab.parse_non_neg_int("12x"), None)

  assert_eq(@elab.parse_signed_i32("0"), Some(0))
  assert_eq(@elab.parse_signed_i32("-0"), Some(0))
  assert_eq(@elab.parse_signed_i32("+17"), Some(17))
  assert_eq(@elab.parse_signed_i32("  -99  "), Some(-99))
  assert_eq(@elab.parse_signed_i32("2147483647"), Some(2147483647))
  assert_eq(@elab.parse_signed_i32("2147483648"), None)
  assert_eq(@elab.parse_signed_i32("-2147483648"), Some(-2147483648))
  assert_eq(@elab.parse_signed_i32("-2147483649"), None)
  assert_eq(@elab.parse_signed_i32("-"), None)
  assert_eq(@elab.parse_signed_i32("+"), None)
  assert_eq(@elab.parse_signed_i32(""), None)
  assert_eq(@elab.parse_signed_i32("1_0"), None)

  assert_eq(@elab.parse_bool_lit("true"), Some(true))
  assert_eq(@elab.parse_bool_lit("  false "), Some(false))
  assert_eq(@elab.parse_bool_lit("True"), None)
  assert_eq(@elab.parse_bool_lit("1"), None)
  assert_eq(@elab.parse_bool_lit(""), None)
}

///|
test "elab/attr_schema: parse_attr_args handles escapes, exact UTF-16 spans, and strict delimiter/quote errors" {
  let raw = "  flag, msg = \"a, \\\"b\\\\\", list = [1, 2],  "
  let args = @schema.parse_attr_args(@elab.Syntax::from_raw(raw))
  assert_eq(args.length(), 3)
  assert_eq(args[0], Pos(raw="flag", span=@elab.Span::new(Empty, 2, 6)))
  assert_eq(
    args[1],
    Kv(
      key="msg",
      key_span=@elab.Span::new(Empty, 8, 11),
      val="\"a, \\\"b\\\\\"",
      val_span=@elab.Span::new(Empty, 14, 24),
    ),
  )
  assert_eq(
    args[2],
    Kv(
      key="list",
      key_span=@elab.Span::new(Empty, 26, 30),
      val="[1, 2]",
      val_span=@elab.Span::new(Empty, 33, 39),
    ),
  )

  let emoji_raw = "a=\"🚀\", b=1"
  let emoji_args = @schema.parse_attr_args(@elab.Syntax::from_raw(emoji_raw))
  assert_eq(emoji_args.length(), 2)
  assert_eq(
    emoji_args[0],
    Kv(
      key="a",
      key_span=@elab.Span::new(Empty, 0, 1),
      val="\"🚀\"",
      val_span=@elab.Span::new(Empty, 2, 6),
    ),
  )
  assert_eq(
    emoji_args[1],
    Kv(
      key="b",
      key_span=@elab.Span::new(Empty, 8, 9),
      val="1",
      val_span=@elab.Span::new(Empty, 10, 11),
    ),
  )

  let eq_args = @schema.parse_attr_args(@elab.Syntax::from_raw("x == 1, y != 2"))
  assert_eq(eq_args.length(), 2)
  assert_true(eq_args[0] is Pos(raw="x == 1", ..))
  assert_true(eq_args[1] is Pos(raw="y != 2", ..))

  for bad in [
    "a=(1, 2",
    "a=(1, 2]",
    "a=1)",
    "msg=\"unterminated",
    "msg=\"trailing\\",
    "=1",
    "k=",
  ] {
    let mut failed = false
    try {
      let _ = @schema.parse_attr_args(@elab.Syntax::from_raw(bad))
    } catch {
      @elab.ElabFail::Failed(_) => failed = true
      _ => ()
    }
    assert_true(failed)
  }
}

///|
test "elab/attr_schema: AttrSchema::parse validates kinds, aliases, repeatable value_spans, FieldRef spans, and flags" {
  let fields : Array[@elab.FieldView] = [
    make_field("id", Prim(Int64)),
    make_field("name", Prim(String)),
  ]
  let target = make_struct_decl("User", fields)
  let schema = @schema.AttrSchema::new(
    "table",
    pos=[@schema.AttrKeySpec::new("table_name", Str, required=true)],
    flags=[@schema.AttrKeySpec::new("strict", Bool, doc="Enable strict mode")],
    keys=[
      @schema.AttrKeySpec::new("pk", FieldRef, required=true, doc="Primary key"),
      @schema.AttrKeySpec::new("mode", Enum(choices=["ro", "rw"])),
      @schema.AttrKeySpec::new("limit", PosInt),
      @schema.AttrKeySpec::new("offset", NonNegInt),
      @schema.AttrKeySpec::new("delta", SignedInt),
      @schema.AttrKeySpec::new("enabled", Bool),
      @schema.AttrKeySpec::new("tags", CsvList),
      @schema.AttrKeySpec::new("note", Str, repeatable=true, aliases=["help"]),
    ],
  )
  let raw = "\"users\", strict, pk=\"id\", mode=rw, limit=10, offset=0, delta=-5, enabled=true, tags=[a, \"b, c\"], note=\"first\", help=\"second\""
  let parsed = schema.parse(@elab.Syntax::from_raw(raw), target~)
  assert_eq(parsed.get_str("table_name"), Some("users"))
  assert_true(parsed.has_flag("strict"))
  assert_eq(parsed.get_str("pk"), Some("id"))
  assert_eq(parsed.get_str("mode"), Some("rw"))
  assert_eq(parsed.get_int("limit"), Some(10))
  assert_eq(parsed.get_int("offset"), Some(0))
  assert_eq(parsed.get_int("delta"), Some(-5))
  assert_eq(parsed.get_bool("enabled"), Some(true))
  assert_eq(parsed.get_csv("tags"), ["a", "b, c"])
  assert_eq(parsed.get_strs("note"), ["first", "second"])
  assert_eq(parsed.get_str("help"), Some("first"))

  let note_spans = parsed.value_spans("note")
  assert_eq(note_spans.length(), 2)
  assert_eq(
    raw.clamped_view(
      start=note_spans[0].start,
      end=note_spans[0].end,
    ).to_owned(),
    "\"first\"",
  )
  assert_eq(
    raw.clamped_view(
      start=note_spans[1].start,
      end=note_spans[1].end,
    ).to_owned(),
    "\"second\"",
  )

  let pk_span = parsed.value_span("pk").unwrap()
  assert_eq(
    raw.clamped_view(start=pk_span.start, end=pk_span.end).to_owned(),
    "\"id\"",
  )
  let refs = parsed.symbol_refs(target~)
  assert_eq(refs.length(), 1)
  assert_eq(refs[0].target_pkg, "demo/app")
  assert_eq(refs[0].target_item, "User")
  assert_eq(refs[0].target_member, "id")
  assert_eq(refs[0].kind, "field")
  assert_eq(
    raw.clamped_view(start=refs[0].span.start, end=refs[0].span.end).to_owned(),
    "id",
  )
  let hovers = parsed.hovers(target~)
  let field_hovers = @elab.filter_hovers_at(hovers, refs[0].span.start)
  assert_true(field_hovers.length() >= 1)
  assert_true(field_hovers[0].markdown.contains("id : Int64"))

  let toks = parsed.semantic_tokens()
  assert_true(toks.length() >= 10)

  let repr_schema = @schema.AttrSchema::new(
    "repr",
    flags=[
      @schema.AttrKeySpec::new("C", Bool),
      @schema.AttrKeySpec::new("packed", Bool),
    ],
  )
  let repr_parsed = repr_schema.parse(@elab.Syntax::from_raw("\"C\", packed"))
  assert_true(repr_parsed.has_flag("C"))
  assert_true(repr_parsed.has_flag("packed"))

  let mut saw_unknown_field = false
  let bad_raw = "\"users\", pk=\"nope\""
  try {
    let _ = schema.parse(@elab.Syntax::from_raw(bad_raw), target~)
  } catch {
    @elab.ElabFail::Failed(d) => {
      assert_true(d.message.contains("unknown field 'nope'"))
      assert_eq(
        bad_raw.clamped_view(start=d.span.start, end=d.span.end).to_owned(),
        "\"nope\"",
      )
      saw_unknown_field = true
    }
    _ => fail("expected Failed diag")
  }
  assert_true(saw_unknown_field)

  for invalid in [
    "\"users\", pk=\"id\", pk=\"name\"",
    "\"users\"",
    "\"users\", pk=\"id\", extra=1",
  ] {
    let mut errored = false
    try {
      let _ = schema.parse(@elab.Syntax::from_raw(invalid), target~)
    } catch {
      @elab.ElabFail::Failed(_) => errored = true
      _ => ()
    }
    assert_true(errored)
  }

  let ext_schema = @schema.AttrSchema::new(
    "c_enum",
    keys=[@schema.AttrKeySpec::new("start", SignedInt)],
    allow_extra=true,
  )
  let ext_parsed = ext_schema.parse(
    @elab.Syntax::from_raw("start=-2, Ok=0, Err=-1"),
  )
  assert_eq(ext_parsed.get_int("start"), Some(-2))
  assert_eq(ext_parsed.extras().length(), 2)
}

///|
test "elab/attr_schema: AttrSchema::ide handles mid-typing recovery" {
  let fields : Array[@elab.FieldView] = [
    make_field("id", Prim(Int64)),
    make_field("name", Prim(String)),
    make_field("namespace", Prim(String)),
  ]
  let target = make_struct_decl("User", fields)
  let ictx = @elab.IdeCtx::mock(decls=[target])
  let schema = @schema.AttrSchema::new(
    "table",
    flags=[@schema.AttrKeySpec::new("strict", Bool, doc="Strict checks")],
    keys=[
      @schema.AttrKeySpec::new("pk", FieldRef, doc="Primary key column"),
      @schema.AttrKeySpec::new("mode", Enum(choices=["ro", "rw"])),
      @schema.AttrKeySpec::new("cached", Bool),
    ],
  )

  let r_key = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=""), "p", 1, target_decl=target),
  )
  assert_eq(r_key.completions.map(fn(c) { c.label }), ["pk"])

  let r_empty_val = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="="), "pk=", 3, target_decl=target),
  )
  assert_eq(
    r_empty_val.completions.map(fn(c) { c.label }),
    ["id", "name", "namespace"],
  )

  let r_quote = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="\""), "pk=\"", 4, target_decl=target),
  )
  assert_eq(
    r_quote.completions.map(fn(c) { c.label }),
    ["id", "name", "namespace"],
  )
  assert_eq(
    r_quote.completions[0].replace_span,
    Some(@elab.Span::new(Empty, 4, 4)),
  )

  let r_prefix = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="a"), "pk=\"na", 6, target_decl=target),
  )
  assert_eq(r_prefix.completions.map(fn(c) { c.label }), ["name", "namespace"])
  assert_eq(
    r_prefix.completions[0].replace_span,
    Some(@elab.Span::new(Empty, 4, 6)),
  )

  let r_trail = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char=","),
      "pk=\"id\", ",
      9,
      target_decl=target,
    ),
  )
  let trail_labels = r_trail.completions.map(fn(c) { c.label })
  assert_true(!trail_labels.contains("pk"))
  assert_true(trail_labels.contains("mode"))
  assert_true(trail_labels.contains("cached"))
  assert_true(trail_labels.contains("strict"))

  let r_enum = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="="), "mode=", 5, target_decl=target),
  )
  assert_eq(r_enum.completions.map(fn(c) { c.label }), ["ro", "rw"])
  assert_eq(r_enum.completions[0].kind, "enum_member")

  let r_bool = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char="t"),
      "cached=t",
      8,
      target_decl=target,
    ),
  )
  assert_eq(r_bool.completions.map(fn(c) { c.label }), ["true"])

  let dirty = "pk=\"id\", mode="
  let r_hover = schema.ide(
    ictx,
    make_ide_site(Hover, dirty, 5, target_decl=target),
  )
  assert_eq(r_hover.hovers.length(), 1)
  assert_true(r_hover.hovers[0].markdown.contains("id : Int64"))

  let r_def = schema.ide(
    ictx,
    make_ide_site(Definition, dirty, 5, target_decl=target),
  )
  assert_eq(r_def.symbol_refs.length(), 1)
  assert_eq(r_def.symbol_refs[0].target_item, "User")
  assert_eq(r_def.symbol_refs[0].target_member, "id")
  assert_eq(r_def.symbol_refs[0].span, @elab.Span::new(Empty, 4, 6))

  let r_toks = schema.ide(
    ictx,
    make_ide_site(SemanticTokens, dirty, 0, target_decl=target),
  )
  assert_true(r_toks.semantic_tokens.length() >= 3)

  let r_hover_vp = schema.ide(
    ictx,
    make_ide_site(Hover, dirty, 5, target_decl=target, use_virtual_part=true),
  )
  assert_eq(r_hover_vp.hovers.length(), 1)
  assert_eq(
    r_hover_vp.hovers[0].span.origin,
    VirtualPart(site_id=1, part_idx=0),
  )

  let r_def_vp = schema.ide(
    ictx,
    make_ide_site(
      Definition,
      dirty,
      5,
      target_decl=target,
      use_virtual_part=true,
    ),
  )
  assert_eq(r_def_vp.symbol_refs.length(), 1)
  assert_eq(r_def_vp.symbol_refs[0].target_member, "id")

  let r_before_q = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char="="),
      "pk=\"id\"",
      3,
      target_decl=target,
    ),
  )
  assert_eq(
    r_before_q.completions.map(fn(c) { c.label }),
    ["id", "name", "namespace"],
  )
  for c in r_before_q.completions {
    assert_eq(c.replace_span, Some(@elab.Span::new(Empty, 3, 3)))
  }

  let r_after_q = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char="\""),
      "pk=\"id\"",
      7,
      target_decl=target,
    ),
  )
  assert_eq(r_after_q.completions.length(), 0)

  let pos_schema = @schema.AttrSchema::new(
    "table",
    pos=[@schema.AttrKeySpec::new("table_name", Str, doc="SQL table name")],
    keys=[@schema.AttrKeySpec::new("pk", FieldRef, doc="Primary key column")],
  )
  let pos_dirty = "\"person\", pk="
  let r_pos_toks = pos_schema.ide(
    ictx,
    make_ide_site(
      SemanticTokens,
      pos_dirty,
      0,
      target_decl=target,
      use_virtual_part=true,
    ),
  )
  assert_true(
    r_pos_toks.semantic_tokens.any(
      fn(t) {
        t.token_type == "string" && t.span.start == 0 && t.span.end == 8
      },
    ),
  )
  let r_pos_hover = pos_schema.ide(
    ictx,
    make_ide_site(
      Hover,
      pos_dirty,
      3,
      target_decl=target,
      use_virtual_part=true,
    ),
  )
  assert_eq(r_pos_hover.hovers.length(), 1)
  assert_true(r_pos_hover.hovers[0].markdown.contains("SQL table name"))
}

///|
test "elab/ide: shared IDE helpers handle boundaries and UTF-16 surrogate pairs" {
  let hovers : Array[@elab.HoverTip] = [
    @elab.HoverTip::new(
      @elab.Span::new(VirtualPart(site_id=1, part_idx=0), 2, 5),
      "a",
    ),
    @elab.HoverTip::new(
      @elab.Span::new(VirtualPart(site_id=1, part_idx=1), 2, 5),
      "b",
    ),
  ]
  let o0 : @elab.SpanOrigin = VirtualPart(site_id=1, part_idx=0)
  assert_eq(@elab.filter_hovers_at(hovers, 1, origin=o0), [])
  assert_eq(
    @elab.filter_hovers_at(hovers, 2, origin=o0).map(fn(h) { h.markdown }),
    ["a"],
  )
  assert_eq(
    @elab.filter_hovers_at(hovers, 5, origin=o0).map(fn(h) { h.markdown }),
    ["a"],
  )
  assert_eq(@elab.filter_hovers_at(hovers, 6, origin=o0), [])

  assert_eq(@elab.prefix_match_rank("Alpha", ""), Some(0))
  assert_eq(@elab.prefix_match_rank("Alpha", "alpha"), Some(0))
  assert_eq(@elab.prefix_match_rank("Alpha", "al"), Some(1))
  assert_eq(@elab.prefix_match_rank("Alpha", "ph"), Some(2))
  assert_eq(@elab.prefix_match_rank("Alpha", "zz"), None)
  assert_eq(@elab.prefix_match_rank("🚀Alpha", "alpha"), Some(2))

  let s = "🚀foo_bar"
  let id_slice = @elab.ident_prefix_at(s, s.length())
  assert_eq(id_slice, { start: 2, end: 9, text: "foo_bar", })
  assert_eq(@elab.ident_prefix_at(s, 2), { start: 2, end: 2, text: "", })
  assert_eq(@elab.ident_prefix_at(s, -5), { start: 0, end: 0, text: "", })
  assert_eq(
    @elab.ident_prefix_at(s, 99),
    { start: 2, end: 9, text: "foo_bar", },
  )

  let qraw = "'\"', \"hi 🚀 \\\"x\\\"\", \"later\""
  let qslice = @elab.first_quoted_arg_span(qraw).unwrap()
  assert_eq(qslice.text, "hi 🚀 \\\"x\\\"")
  assert_eq(
    qraw.clamped_view(start=qslice.start, end=qslice.end).to_owned(),
    qslice.text,
  )
  assert_eq(@elab.first_quoted_arg_span("no quotes here"), None)
  assert_eq(@elab.first_quoted_arg_span("\"unclosed"), None)
}

///|
test "elab/attr_schema: positional slot completions (Enum, FieldRef, Bool) and partial_match_flag" {
  let fields : Array[@elab.FieldView] = [
    make_field("id", Prim(Int64)),
    make_field("name", Prim(String)),
    make_field("namespace", Prim(String)),
  ]
  let target = make_struct_decl("User", fields)
  let ictx = @elab.IdeCtx::mock(decls=[target])
  let schema = @schema.AttrSchema::new(
    "index",
    pos=[
      @schema.AttrKeySpec::new("field", FieldRef),
      @schema.AttrKeySpec::new("order", Enum(choices=["asc", "desc"])),
      @schema.AttrKeySpec::new("unique", Bool),
    ],
    flags=[
      @schema.AttrKeySpec::new("sparse", Bool),
      @schema.AttrKeySpec::new("hidden", Bool),
    ],
  )

  // Positional slot 0 (FieldRef) unquoted & quoted
  let r_pos0_q = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="\""), "\"na", 3, target_decl=target),
  )
  assert_eq(r_pos0_q.completions.map(fn(c) { c.label }), ["name", "namespace"])

  let r_pos0 = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char="n"), "na", 2, target_decl=target),
  )
  assert_true(r_pos0.completions.map(fn(c) { c.label }).contains("name"))
  assert_true(r_pos0.completions.map(fn(c) { c.label }).contains("namespace"))

  // Positional slot 1 (Enum) after slot 0 is filled
  let r_pos1 = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=","), "\"id\", ", 6, target_decl=target),
  )
  let pos1_labels = r_pos1.completions.map(fn(c) { c.label })
  assert_true(pos1_labels.contains("asc"))
  assert_true(pos1_labels.contains("desc"))

  // Positional slot 2 (Bool) after slots 0 and 1 are filled
  let r_pos2 = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char="t"),
      "\"id\", asc, t",
      12,
      target_decl=target,
    ),
  )
  assert_true(r_pos2.completions.map(fn(c) { c.label }).contains("true"))

  // Quoted flag after all positional slots are exhausted marks flag used via partial_match_flag
  let r_used_flag = schema.ide(
    ictx,
    make_ide_site(
      Complete(trigger_char=","),
      "\"id\", asc, true, \"sparse\", ",
      27,
      target_decl=target,
    ),
  )
  let flag_labels = r_used_flag.completions.map(fn(c) { c.label })
  assert_true(!flag_labels.contains("sparse"))
  assert_true(flag_labels.contains("hidden"))
}

///|
test "elab/attr_schema: completions after 'key = ' with trailing whitespace" {
  let fields : Array[@elab.FieldView] = [
    make_field("id", Prim(Int64)),
    make_field("email", Prim(String)),
  ]
  let target = make_struct_decl("Account", fields)
  let ictx = @elab.IdeCtx::mock(decls=[target])
  let schema = @schema.AttrSchema::new(
    "cfg",
    keys=[
      @schema.AttrKeySpec::new("mode", Enum(choices=["fast", "safe"])),
      @schema.AttrKeySpec::new("strict", Bool),
      @schema.AttrKeySpec::new("col", FieldRef),
    ],
  )

  // Enum key with trailing whitespace after `=`
  let r_enum1 = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=" "), "mode = ", 7, target_decl=target),
  )
  assert_eq(r_enum1.completions.map(fn(c) { c.label }), ["fast", "safe"])
  assert_eq(
    r_enum1.completions[0].replace_span,
    Some(@elab.Span::new(Empty, 7, 7)),
  )

  // Multiple spaces after `=`
  let r_enum3 = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=" "), "mode =   ", 9, target_decl=target),
  )
  assert_eq(r_enum3.completions.map(fn(c) { c.label }), ["fast", "safe"])

  // Bool key with trailing space after `=`
  let r_bool = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=" "), "strict = ", 9, target_decl=target),
  )
  assert_eq(r_bool.completions.map(fn(c) { c.label }), ["true", "false"])

  // FieldRef key with trailing space after `=`
  let r_field = schema.ide(
    ictx,
    make_ide_site(Complete(trigger_char=" "), "col = ", 6, target_decl=target),
  )
  assert_eq(r_field.completions.map(fn(c) { c.label }), ["id", "email"])
}


