///|
test "elab/span: Span, ScopeId, Ident, TextPart" {
  let empty = @elab.Span::empty()
  assert_true(empty.is_empty())

  let s1 = @elab.Span::new(File(1), 10, 20)
  let s2 = @elab.Span::new(File(1), 15, 35)
  assert_eq(empty.merge(s1), s1)
  assert_eq(s1.merge(empty), s1)
  assert_eq(s1.merge(s2), @elab.Span::new(File(1), 10, 35))
  assert_eq(s1.subspan(2, 6), @elab.Span::new(File(1), 12, 16))
  assert_eq(empty.subspan(2, 6), @elab.Span::new(Empty, 2, 6))
  assert_true(s1.contains_offset(10))
  assert_true(s1.contains_offset(20))
  assert_eq(s1.contains_offset(21), false)

  let part : @elab.TextPart = {
    site_id: 7,
    part_idx: 2,
    text: "SELECT 1",
    span: s1,
  }
  assert_eq(
    part.span_of(0, 6),
    @elab.Span::new(VirtualPart(site_id=7, part_idx=2), 0, 6),
  )

  let root = @elab.ScopeId::root()
  assert_eq(root.raw, 0)

  let raw_id = @elab.Ident::raw("x")
  assert_eq(raw_id.to_source(), "x")
  assert_eq(raw_id.scope, root)

  let hyg_id = @elab.Ident::hygienic("tmp", { raw: 42, })
  assert_eq(hyg_id.to_source(), "tmp")
  assert_eq(hyg_id.scope.raw, 42)

  let pkg_id = @elab.Ident::pkg("graft-contrib/sylquel", "Query")
  assert_eq(pkg_id.to_source(), "@sylquel.Query")
  assert_eq(pkg_id.pkg, Some("graft-contrib/sylquel"))
}

///|
test "elab/syntax: TokenTree, Syntax::from_raw, split_top_level, as_group, literals" {
  let arr = @elab.Syntax::from_raw("[(\"GET\", 1), (\"POST\", -2)]")
  let inner = arr.as_group(Bracket).unwrap()
  let items = @elab.Syntax::from_tokens(inner).split_top_level(",")
  assert_eq(items.length(), 2)

  let pair0 = @elab.Syntax::from_tokens(
    items[0].as_group(Paren).unwrap(),
  ).split_top_level(",")
  assert_eq(pair0.length(), 2)
  assert_eq(pair0[0].as_str_lit(), Some("GET"))
  assert_eq(pair0[1].as_int_lit(), Some(1L))

  let pair1 = @elab.Syntax::from_tokens(
    items[1].as_group(Paren).unwrap(),
  ).split_top_level(",")
  assert_eq(pair1[0].as_str_lit(), Some("POST"))
  assert_eq(pair1[1].as_int_lit(), Some(-2L))

  // Regression: Syntax::from_tokens on spaced source keeps accurate raw after split_top_level
  let spaced = @elab.Syntax::from_raw(
    "[  alpha  ,   beta   ,  gamma  ]",
    span=@elab.Span::new(File(1), 100, 132),
  )
  let spaced_parts = @elab.Syntax::from_tokens(
    spaced.as_group(Bracket).unwrap(),
  ).split_top_level(",")
  assert_eq(spaced_parts.map(fn(p) { p.raw }), ["alpha", "beta", "gamma"])

  // Regression: Syntax::from_raw with default span populates 0..raw.length() and preserves whitespace
  let raw_bounds = @elab.Syntax::from_raw("T : Send + Eq, U : Debug")
  assert_eq(raw_bounds.span, @elab.Span::new(Empty, 0, 24))
  let bounds = raw_bounds.split_top_level(",")
  assert_eq(bounds.map(fn(p) { p.raw }), ["T : Send + Eq", "U : Debug"])

  // Regression: write_token_trees prevents accidental cross-token gluing
  let root_scope = @elab.ScopeId::root()
  let sp = @elab.Span::empty()
  let glued_neg = @elab.Syntax::from_tokens(
    [
      Token(kind=Punct, text="-", scope=root_scope, span=sp),
      Token(kind=Punct, text="-", scope=root_scope, span=sp),
      Token(kind=IntLit, text="1", scope=root_scope, span=sp),
    ],
  )
  assert_eq(glued_neg.raw, "- -1")
  let glued_div = @elab.Syntax::from_tokens(
    [
      Token(kind=Punct, text="/", scope=root_scope, span=sp),
      Token(kind=Punct, text="/", scope=root_scope, span=sp),
    ],
  )
  assert_eq(glued_div.raw, "/ /")
  let glued_colon = @elab.Syntax::from_tokens(
    [
      Token(kind=Punct, text=":", scope=root_scope, span=sp),
      Token(kind=Punct, text=":", scope=root_scope, span=sp),
    ],
  )
  assert_eq(glued_colon.raw, ": :")
  let glued_bytes = @elab.Syntax::from_tokens(
    [
      Token(kind=Ident, text="b", scope=root_scope, span=sp),
      Token(kind=StringLit, text="\"hi\"", scope=root_scope, span=sp),
    ],
  )
  assert_eq(glued_bytes.raw, "b \"hi\"")

  assert_eq(
    @elab.Syntax::from_raw("(\"hello 🚀\")").as_str_lit(),
    Some("hello 🚀"),
  )
  assert_eq(@elab.Syntax::from_raw("0xFF_00UL").as_int_lit(), Some(0xff00L))
  assert_eq(@elab.Syntax::from_raw("0b1010").as_int_lit(), Some(10L))
  assert_eq(@elab.Syntax::from_raw("0o755").as_int_lit(), Some(493L))
  assert_eq(@elab.Syntax::from_raw("(true)").as_bool_lit(), Some(true))
  assert_eq(@elab.Syntax::from_raw("false").as_bool_lit(), Some(false))

  let id1 = @elab.Syntax::from_raw("foo").as_ident().unwrap()
  assert_eq(id1.name, "foo")
  assert_eq(id1.pkg, None)

  let id2 = @elab.Syntax::from_raw("@pkg.Bar").as_ident().unwrap()
  assert_eq(id2.pkg, Some("pkg"))
  assert_eq(id2.name, "Bar")

  assert_eq(@elab.escape_string_lit("a\"b\n🚀"), "\"a\\\"b\\n🚀\"")
  assert_eq(
    @elab.unescape_string_lit("\"a\\\"b\\n🚀\\u{41}\""),
    Some("a\"b\n🚀A"),
  )
  assert_eq(@elab.sanitize_ident("123-fn"), "_123_fn")
  assert_eq(@elab.sanitize_ident("match"), "match_")
}

///|
test "elab/types: Visibility, PrimTy, Ty queries and to_source" {
  assert_eq(@elab.Visibility::Private.is_pub(), false)
  assert_eq(@elab.Visibility::Default.is_pub(), false)
  assert_eq(@elab.Visibility::Pub.is_pub(), true)
  assert_eq(@elab.Visibility::PubOpen.is_pub(), true)
  assert_eq(@elab.Visibility::PubAll.is_pub(), true)
  assert_eq(@elab.Visibility::PubAll.to_source(), "pub(all) ")
  assert_eq(@elab.Visibility::Default.to_source(), "")

  let opt_int : @elab.Ty = Option(Prim(Int))
  assert_true(opt_int.is_concrete())
  assert_eq(opt_int.unwrap_option(), Some(Prim(Int)))
  assert_eq(opt_int.to_source(), "Int?")

  let named : @elab.Ty = Named(
    @elab.TypeRef::new("core/array", "Array"),
    [Meta(id=3), Prim(String), Meta(id=3), Meta(id=7)],
  )
  assert_eq(named.is_concrete(), false)
  assert_eq(named.collect_metas(), [3, 7])
  assert_eq(
    named.as_named(),
    Some(
      (
        @elab.TypeRef::new("core/array", "Array"),
        [Meta(id=3), Prim(String), Meta(id=3), Meta(id=7)],
      ),
    ),
  )

  let meta_ty : @elab.Ty = Meta(id=9)
  assert_true(meta_ty.is_meta())
  assert_eq(meta_ty.meta_id(), Some(9))

  let sk : @elab.Ty = Skolem(id=1, name="T", level=0)
  assert_eq(sk.is_concrete(), false)
  assert_eq(sk.collect_metas(), [])
  assert_eq(sk.to_source(), "T")

  let fn_ty : @elab.Ty = Arrow(
    params=[Prim(Int), Prim(String)],
    using_tys=[],
    ret=Prim(Bool),
    err=RaiseTy(Named(@elab.TypeRef::new("", "MyErr"), [])),
    is_async=true,
    is_nocancel=false,
  )
  assert_eq(fn_ty.to_source(), "async (Int, String) -> Bool raise MyErr")

  let nocancel_ty : @elab.Ty = Arrow(
    params=[Prim(Int)],
    using_tys=[],
    ret=Prim(Unit),
    err=NoRaise,
    is_async=true,
    is_nocancel=true,
  )
  assert_eq(nocancel_ty.to_source(), "async (Int) -> Unit nocancel")

  let composer_ty : @elab.Ty = Named(@elab.TypeRef::new("ui", "Composer"), [])
  let theme_ty : @elab.Ty = Named(@elab.TypeRef::new("ui", "Theme"), [])
  let ctx_fn_ty = @elab.Ty::arrow(
    params=[Prim(String)],
    using_tys=[composer_ty, theme_ty],
    ret=Prim(Unit),
  )
  assert_eq(
    ctx_fn_ty.to_source(),
    "(String) using (@ui.Composer, @ui.Theme) -> Unit",
  )
  assert_true(ctx_fn_ty.is_concrete())
  let opt_ctx_fn_ty : @elab.Ty = Option(
    @elab.Ty::arrow(params=[], using_tys=[composer_ty], ret=Prim(Unit)),
  )
  assert_eq(opt_ctx_fn_ty.to_source(), "(() using (@ui.Composer) -> Unit)?")

  let meta_ctx_fn = @elab.Ty::arrow(
    params=[Meta(id=1)],
    using_tys=[Meta(id=2), Skolem(id=0, name="C", level=0)],
    ret=Meta(id=3),
  )
  assert_eq(meta_ctx_fn.is_concrete(), false)
  assert_eq(meta_ctx_fn.collect_metas(), [1, 2, 3])
  assert_eq(meta_ctx_fn.collect_skolems(), ["C"])

  let single_tup : @elab.Ty = Tuple([Prim(Int)])
  assert_eq(single_tup.to_source(), "(Int,)")
  let pair_tup : @elab.Ty = Tuple([Prim(Int), Prim(String)])
  assert_eq(pair_tup.to_source(), "(Int, String)")
}

///|
test "elab/quote: Lit, Quote, QuoteBuilder" {
  assert_eq(@elab.Lit::str("hi").to_source(), "\"hi\"")
  assert_eq(@elab.Lit::int(42).to_source(), "42")
  assert_eq(@elab.Lit::int64(7L).to_source(), "7L")
  assert_eq(@elab.Lit::uint(3U).to_source(), "3U")
  assert_eq(@elab.Lit::uint64(9UL).to_source(), "9UL")
  assert_eq(@elab.Lit::double(2.0).to_source(), "2.0")
  assert_eq(@elab.Lit::double(0.0 / 0.0).to_source(), "(0.0 / 0.0)")
  assert_eq(@elab.Lit::double(1.0 / 0.0).to_source(), "(1.0 / 0.0)")
  assert_eq(@elab.Lit::double(-1.0 / 0.0).to_source(), "(-1.0 / 0.0)")
  assert_eq(@elab.Lit::bool(true).to_source(), "true")
  assert_eq(@elab.Lit::char('\'').to_source(), "'\\''")
  assert_eq(@elab.Lit::byte(b'\x0a').to_source(), "b'\\x0a'")
  assert_eq(@elab.Lit::byte(b'\xff').to_source(), "b'\\xff'")
  assert_eq(@elab.Lit::bytes(b"ab").to_source(), "b\"ab\"")
  assert_eq(
    @elab.Lit::bytes(b"\x00\x01\xff\n\"\\").to_source(),
    "b\"\\x00\\x01\\xff\\n\\\"\\\\\"",
  )
  assert_eq(
    @elab.Lit::bytes_from_array([b'A', b'\x02', b'\xfe']).to_source(),
    "b\"A\\x02\\xfe\"",
  )
  assert_eq(@elab.Lit::u64_hex(0UL).to_source(), "0x0UL")
  assert_eq(@elab.Lit::u64_hex(0xFFFUL).to_source(), "0xFFFUL")
  assert_eq(
    @elab.Lit::u64_hex(0xFFFF_FFFF_FFFF_FFFFUL).to_source(),
    "0xFFFFFFFFFFFFFFFFUL",
  )
  assert_eq(
    @elab.Lit::readonly_array_int([1, -2, 3]).render_debug(),
    "([1, -2, 3] : ReadOnlyArray[Int])",
  )
  assert_eq(
    @elab.Lit::readonly_array_int([]).render_debug(),
    "([] : ReadOnlyArray[Int])",
  )
  assert_eq(
    @elab.Lit::readonly_array_int64([10L, -20L]).render_debug(),
    "([10L, -20L] : ReadOnlyArray[Int64])",
  )
  assert_eq(
    @elab.Lit::readonly_array_byte([b'\x00', b'\x7f', b'\xff']).render_debug(),
    "([b'\\x00', b'\\x7f', b'\\xff'] : ReadOnlyArray[Byte])",
  )
  assert_eq(
    @elab.Lit::readonly_array_str(["a", "b\"c\n"]).render_debug(),
    "([\"a\", \"b\\\"c\\n\"] : ReadOnlyArray[String])",
  )

  let qb = @elab.QuoteBuilder::new()
  qb.push_doc("Generated helper")
  qb.push_tokens("pub fn f(x : ")
  qb.push_ty(Prim(Int))
  qb.push_tokens(") -> ")
  qb.push_pkg_ident("demo/pkg", "Out")
  qb.push_tokens(" { ")
  qb.push_ident(@elab.Ident::raw("x"))
  qb.push_tokens(" }")
  qb.push_item_sep()
  qb.push_tokens("pub const N : Int = ")
  qb.push_lit(@elab.Lit::int(5))
  let q = qb.finish()
  let rendered = q.render_debug()
  assert_true(rendered.contains("/// Generated helper\n"))
  assert_true(rendered.contains("pub fn f(x : Int) -> @pkg.Out { x }"))
  assert_true(rendered.contains("\n///|\npub const N : Int = 5"))

  let joined = @elab.Quote::join(
    [@elab.Quote::raw_tokens("a"), @elab.Quote::raw_tokens("b")],
    ", ",
  )
  assert_eq(joined.render_debug(), "a, b")

  let items = @elab.Quote::items(
    [
      @elab.Quote::raw_tokens("let a = 1"),
      @elab.Quote::empty(),
      @elab.Quote::raw_tokens("let b = 2"),
    ],
  )
  assert_eq(items.render_debug(), "let a = 1\n///|\nlet b = 2")
}

///|
test "elab/ctx: DeclCtx::mock, TermCtx::mock, unify, with_checkpoint, try_speculate, postpone_on" {
  let user_decl : @elab.DeclView = Struct(
    {
      name: "User",
      pkg: "demo/app",
      vis: Pub,
      type_params: [],
      fields: [
        {
          name: "id",
          ty: Prim(Int64),
          mutable: false,
          vis: Pub,
          attrs: [],
          doc: "",
          span: @elab.Span::empty(),
        },
      ],
      attrs: [
        {
          pkg: "sylquel",
          name: "table",
          is_macro: true,
          args: @elab.Syntax::from_raw("\"users\""),
          span: @elab.Span::empty(),
        },
      ],
      doc: "",
      span: @elab.Span::empty(),
    },
  )
  let diags : Array[@elab.Diag] = []
  let hovers : Array[@elab.HoverTip] = []
  let dctx = @elab.DeclCtx::mock(
    pkg_name="demo/app",
    decls=[user_decl],
    diags~,
    hovers~,
  )
  assert_eq(dctx.pkg_name(), "demo/app")
  assert_eq(dctx.lookup_decl("User"), Some(user_decl))
  assert_eq(dctx.pkg_decls(attr="table").length(), 1)
  assert_eq(dctx.pkg_decls(attr="other").length(), 0)
  assert_true(
    dctx.inspect_adt(Named(@elab.TypeRef::new("", "User"), [])) is Struct(_),
  )
  assert_true(
    dctx.inspect_adt(Skolem(id=0, name="T", level=0)) is RejectedSkolem("T"),
  )
  assert_true(dctx.inspect_adt(Meta(id=4)) is RejectedMeta(4))

  let s1 = dctx.fresh_scope()
  let s2 = dctx.fresh_scope()
  assert_true(s1.raw != s2.raw)

  let tdiags : Array[@elab.Diag] = []
  let tctx = @elab.TermCtx::mock(
    pkg_name="demo/app",
    decls=[user_decl],
    expected_ty=Prim(String),
    locals=[
      {
        name: "name",
        ty: Prim(String),
        mutable: false,
        span: @elab.Span::empty(),
      },
    ],
    diags=tdiags,
  )
  assert_eq(tctx.expected_ty(), Some(Prim(String)))

  let elab_name = tctx.elab_expr(@elab.Syntax::from_raw("name"))
  assert_eq(elab_name.ty, Prim(String))

  // Speculation rolls back metas and diagnostics on Failed
  let m = tctx.fresh_meta(hint="x")
  let spec_fail : Int? = tctx.try_speculate(
    fn() -> Int raise @elab.ElabFail {
      tctx.unify(m, Prim(Int))
      tctx.emit_diag(@elab.Diag::warning("speculative"))
      tctx.fail("rollback me")
    },
  )
  assert_eq(spec_fail, None)
  assert_eq(tctx.zonk(m), m)
  assert_eq(tdiags.length(), 0)

  // Speculation commits on success
  let spec_ok = tctx.try_speculate(
    fn() -> Int raise @elab.ElabFail {
      tctx.unify(m, Prim(Int64))
      99
    },
  )
  assert_eq(spec_ok, Some(99))
  assert_eq(tctx.zonk(m), Prim(Int64))

  // Speculation MUST re-raise Postponed, PostponedType, and StaleHandle (never swallow them)
  let m2 = tctx.fresh_meta(hint="y")
  let mut caught_postponed = false
  try {
    let _ : Int? = tctx.try_speculate(
      fn() -> Int raise @elab.ElabFail {
        tctx.unify(m2, Prim(Bool))
        tctx.postpone_on(WaitAll([7]), known_ty=Prim(String), reason="need y")
      },
    )
  } catch {
    @elab.ElabFail::Postponed(WaitAll([7]), Some(Prim(String)), _, "need y") =>
      caught_postponed = true
    _ => fail("expected Postponed to propagate out of try_speculate")
  }
  assert_true(caught_postponed)
  assert_eq(tctx.zonk(m2), m2)

  let mut caught_stale = false
  try {
    let _ : Int? = tctx.try_speculate(
      fn() -> Int raise @elab.ElabFail {
        raise @elab.ElabFail::StaleHandle("expired")
      },
    )
  } catch {
    @elab.ElabFail::StaleHandle("expired") => caught_stale = true
    _ => fail("expected StaleHandle to propagate out of try_speculate")
  }
  assert_true(caught_stale)
}

///|
test "elab/adt_def: QueryView::lookup_adt_def across QueryView/DeclCtx/TermCtx/IdeCtx" {
  let pair_ts : @elab.TupleStructView = {
    name: "Pair",
    pkg: "demo/app",
    vis: PubAll,
    type_params: ["A", "B"],
    fields: [Skolem(id=0, name="A", level=0), Skolem(id=1, name="B", level=0)],
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  }
  let qv = @elab.QueryView::mock(
    pkg_name="demo/app",
    decls=[TupleStruct(pair_ts)],
  )
  let dctx = @elab.DeclCtx::mock(query=qv)
  let tctx = @elab.TermCtx::mock(query=qv)
  let ictx = @elab.IdeCtx::mock(query=qv)
  let pair_ref = @elab.TypeRef::new("demo/app", "Pair")
  assert_eq(qv.lookup_adt_def(pair_ref), TupleStruct(pair_ts))
  assert_eq(dctx.lookup_adt_def(pair_ref), TupleStruct(pair_ts))
  assert_eq(tctx.lookup_adt_def(pair_ref), TupleStruct(pair_ts))
  assert_eq(ictx.lookup_adt_def(pair_ref), TupleStruct(pair_ts))
  assert_eq(
    dctx.lookup_adt_def(@elab.TypeRef::new("demo/app", "Missing")),
    NotFound(@elab.TypeRef::new("demo/app", "Missing")),
  )
}

///|
test "elab/generics: Ty::collect_skolems, self_ty, type_params_with_bound, match_pat, recursive enum derive" {
  // Deterministic left-to-right unique skolem collection
  let complex_ty : @elab.Ty = Arrow(
    params=[
      Tuple([
        Skolem(id=0, name="B", level=0),
        Option(Skolem(id=1, name="A", level=0)),
      ]),
      NamedTuple([("k", Skolem(id=0, name="B", level=0)), ("v", Prim(Int))]),
    ],
    using_tys=[Skolem(id=4, name="Ctx", level=0)],
    ret=Named(@elab.TypeRef::new("", "Box"), [Skolem(id=2, name="C", level=0)]),
    err=RaiseTy(Skolem(id=3, name="E", level=0)),
    is_async=false,
    is_nocancel=false,
  )
  assert_eq(complex_ty.collect_skolems(), ["B", "A", "Ctx", "C", "E"])
  assert_eq(@elab.Ty::Prim(Int).collect_skolems(), [])

  // Quote::type_params and Quote::type_params_with_bound (empty vs non-empty)
  assert_true(@elab.Quote::type_params([]).is_empty())
  assert_eq(@elab.Quote::type_params(["A", "B"]).render_debug(), "[A, B]")
  assert_true(
    @elab.Quote::type_params_with_bound([], @elab.Quote::raw_tokens("Show")).is_empty(),
  )
  assert_eq(
    @elab.Quote::type_params_with_bound(
      ["A", "B"],
      @elab.Quote::raw_tokens("Show"),
    ).render_debug(),
    "[A : Show, B : Show]",
  )
  assert_eq(
    @elab.Quote::type_params_with_bound(["A"], @elab.Quote::empty()).render_debug(),
    "[A]",
  )

  // StructView::self_ty
  let pair_struct : @elab.StructView = {
    name: "Pair",
    pkg: "",
    vis: PubAll,
    type_params: ["K", "V"],
    fields: [],
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  }
  assert_eq(pair_struct.self_ty().to_source(), "Pair[K, V]")

  // Generic recursive enum with phantom parameter P, mixed positional/labelled + mutable payload
  let tree_ref = @elab.TypeRef::new("", "Tree")
  let ty_a : @elab.Ty = Skolem(id=0, name="A", level=0)
  let ty_tree_a_p : @elab.Ty = Named(
    tree_ref,
    [ty_a, Skolem(id=1, name="P", level=0)],
  )
  let empty_sp = @elab.Span::empty()
  let tree_enum : @elab.EnumView = {
    name: "Tree",
    pkg: "",
    vis: PubAll,
    is_error: false,
    type_params: ["A", "P"],
    variants: [
      {
        name: "Empty",
        fields: [],
        tag: None,
        attrs: [],
        doc: "",
        span: empty_sp,
      },
      {
        name: "Leaf",
        fields: [{ label: None, ty: ty_a, mutable: false, span: empty_sp }],
        tag: None,
        attrs: [],
        doc: "",
        span: empty_sp,
      },
      {
        name: "Node",
        fields: [
          { label: Some("left"), ty: ty_tree_a_p, mutable: false, span: empty_sp },
          { label: None, ty: ty_a, mutable: false, span: empty_sp },
          { label: Some("weight"), ty: Prim(Int), mutable: true, span: empty_sp },
          { label: Some("right"), ty: ty_tree_a_p, mutable: false, span: empty_sp },
        ],
        tag: None,
        attrs: [],
        doc: "",
        span: empty_sp,
      },
    ],
    attrs: [],
    doc: "",
    span: empty_sp,
  }
  assert_eq(tree_enum.self_ty().to_source(), "Tree[A, P]")
  // P only appears inside recursive Tree[A, P] so collect_skolems sees both A and P;
  // also verify pure phantom parameter exclusion on a non-recursive enum.
  assert_eq(tree_enum.used_type_params(), ["A", "P"])

  let phantom_enum : @elab.EnumView = {
    name: "Tagged",
    pkg: "",
    vis: Pub,
    is_error: false,
    type_params: ["Val", "PhantomTag"],
    variants: [
      {
        name: "Wrap",
        fields: [
          {
            label: None,
            ty: Skolem(id=0, name="Val", level=0),
            mutable: false,
            span: empty_sp,
          },
        ],
        tag: None,
        attrs: [],
        doc: "",
        span: empty_sp,
      },
    ],
    attrs: [],
    doc: "",
    span: empty_sp,
  }
  assert_eq(phantom_enum.used_type_params(), ["Val"])

  // VariantView::match_pat & mutable awareness
  assert_eq(tree_enum.variants[0].has_mutable_fields(), false)
  assert_eq(tree_enum.variants[2].has_mutable_fields(), true)
  let (empty_pat, empty_binders) = tree_enum.variants[0].match_pat()
  assert_eq(empty_pat.render_debug(), "Empty")
  assert_eq(empty_binders.length(), 0)

  let dctx = @elab.DeclCtx::mock(decls=[Enum(tree_enum)])
  let sc = dctx.fresh_scope()
  let (node_pat, node_binders) = tree_enum.variants[2].match_pat(
    prefix="v_",
    scope=sc,
  )
  assert_eq(
    node_pat.render_debug(),
    "Node(left=v_0, v_1, weight=v_2, right=v_3)",
  )
  assert_eq(node_binders.length(), 4)
  assert_eq(node_binders[0].label, Some("left"))
  assert_eq(node_binders[0].mutable, false)
  assert_eq(node_binders[1].label, None)
  assert_eq(node_binders[2].label, Some("weight"))
  assert_eq(node_binders[2].mutable, true)
  assert_eq(node_binders[2].binder.scope, sc)

  // End-to-end generic recursive enum derive using DeclCtx::mock + L0 helpers
  let qb = @elab.QuoteBuilder::new()
  let bound_tps = @elab.Quote::type_params_with_bound(
    tree_enum.type_params,
    @elab.Quote::raw_tokens("Show"),
  )
  qb.push_tokens("pub impl")
  qb.push_quote(bound_tps)
  qb.push_tokens(" Show for ")
  qb.push_ty(tree_enum.self_ty())
  qb.push_tokens(" with output(self, logger) {\n  match self {\n")
  for v in tree_enum.variants {
    let (pat, binders) = v.match_pat(scope=dctx.fresh_scope())
    qb.push_tokens("    ")
    qb.push_quote(pat)
    qb.push_tokens(" => { logger.write_string(")
    qb.push_lit(@elab.Lit::str(v.name))
    qb.push_tokens(")")
    for b in binders {
      qb.push_tokens("; Show::output(")
      qb.push_ident(b.binder)
      qb.push_tokens(", logger)")
    }
    qb.push_tokens(" }\n")
  }
  qb.push_tokens("  }\n}")
  let derived = qb.finish().render_debug()
  assert_true(
    derived.contains(
      "pub impl[A : Show, P : Show] Show for Tree[A, P] with output(self, logger)",
    ),
  )
  assert_true(derived.contains("Empty => { logger.write_string(\"Empty\") }"))
  assert_true(
    derived.contains(
      "Leaf(__f0) => { logger.write_string(\"Leaf\"); Show::output(__f0, logger) }",
    ),
  )
  assert_true(
    derived.contains("Node(left=__f0, __f1, weight=__f2, right=__f3) =>"),
  )

  // Expanded MoonBit 1.0 keyword escaping in sanitize_ident
  for kw in [
    "where", "use", "nocancel", "dyn", "yield", "abstract", "ref", "unsafe",
    "readonly", "open", "all", "import", "package", "macro", "lexmatch",
    "proof_assert", "given",
  ] {
    assert_eq(@elab.sanitize_ident(kw), "\{kw}_")
  }

  // Package-aware self_ty_in omits same-package qualifier and emits legal @alias.Name for foreign pkgs
  let sv : @elab.StructView = {
    name: "Box",
    pkg: "my/pkg",
    vis: Pub,
    type_params: ["T"],
    fields: [],
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  }
  assert_eq(sv.self_ty().to_source(), "@pkg.Box[T]")
  assert_eq(sv.self_ty_in("my/pkg").to_source(), "Box[T]")
  assert_eq(sv.self_ty_in("other/pkg").to_source(), "@pkg.Box[T]")

  let ev : @elab.EnumView = {
    name: "MyErr",
    pkg: "my/pkg",
    vis: PubAll,
    is_error: true,
    type_params: ["E"],
    variants: [],
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  }
  assert_eq(ev.self_ty().to_source(), "@pkg.MyErr[E]")
  assert_eq(ev.self_ty_in("my/pkg").to_source(), "MyErr[E]")
  assert_eq(ev.self_ty_in("other/pkg").to_source(), "@pkg.MyErr[E]")
}

///|
test "elab/expr: ExprView, LocalId, PatId, FreeVar, ExprEffects, and Quote splicing" {
  let sp = @elab.Span::new(File(1), 10, 40)
  let lid1 : @elab.LocalId = { raw: 4, name: "count", }
  let lid2 : @elab.LocalId = { raw: 5, name: "count", }
  assert_true(lid1 != lid2)

  let pid : @elab.PatId = { index: 1, slot_gen: 0, body_gen: 2, }
  let local_map : Map[@elab.LocalId, Int] = Map([(lid1, 100), (lid2, 200)])
  assert_eq(local_map.get(lid1), Some(100))
  assert_eq(local_map.get(lid2), Some(200))
  let pat_map : Map[@elab.PatId, String] = Map([(pid, "Some(x)")])
  assert_eq(pat_map.get(pid), Some("Some(x)"))

  // ExprEffects::none and can_move_into_closure across all 4 control-flow flags
  let clean = @elab.ExprEffects::none()
  assert_true(clean.can_move_into_closure())
  assert_eq(
    ({ ..clean, has_return: true }).can_move_into_closure(),
    false,
  )
  assert_eq(
    ({ ..clean, has_break_or_continue: true }).can_move_into_closure(),
    false,
  )
  assert_eq(
    ({ ..clean, has_raise: true }).can_move_into_closure(),
    false,
  )
  assert_eq(
    ({ ..clean, has_async: true }).can_move_into_closure(),
    false,
  )

  // LocalBinder::Var with is_given (R3) & LocalBinder::Pat
  let given_binder : @elab.LocalBinder = Var(
    id={ raw: 7, name: "theme", },
    mutable=false,
    is_given=true,
  )
  let pat_binder : @elab.LocalBinder = Pat(
    pat=pid,
    pat_text="Some(v)",
    binders=[{ id: lid1, ty: Prim(Int), mutable: false, span: sp }],
  )
  assert_true(given_binder != pat_binder)

  // CallArg & LambdaParam with is_using (R2)
  let e_str : @elab.ElabExpr = {
    id: { index: 1, slot_gen: 0, body_gen: 0, },
    ty: Prim(String),
    span: sp,
    is_postponed: false,
  }
  let e_comp : @elab.ElabExpr = {
    id: { index: 2, slot_gen: 0, body_gen: 0, },
    ty: Named(@elab.TypeRef::new("ui", "Composer"), []),
    span: sp,
    is_postponed: false,
  }
  let e_callee : @elab.ElabExpr = {
    id: { index: 0, slot_gen: 0, body_gen: 0, },
    ty: @elab.Ty::arrow(
      params=[Prim(String)],
      using_tys=[Named(@elab.TypeRef::new("ui", "Composer"), [])],
      ret=Prim(Unit),
    ),
    span: sp,
    is_postponed: false,
  }
  let call_view : @elab.ExprView = Call(
    callee=e_callee,
    resolved=Some({
      decl: { pkg: "org/ui", owner: None, name: "text", },
      sig: None,
    }),
    args=[
      { label: None, expr: e_str, is_using: false },
      { label: None, expr: e_comp, is_using: true },
    ],
  )
  match call_view {
    Call(args~, resolved=Some(cref), ..) => {
      assert_eq(cref.decl.name, "text")
      let user_args = args.filter(fn(a) { !a.is_using })
      let using_args = args.filter(fn(a) { a.is_using })
      assert_eq(user_args.length(), 1)
      assert_eq(using_args.length(), 1)
    }
    _ => fail("expected Call view")
  }

  let lambda_view : @elab.ExprView = Lambda(
    params=[
      {
        id: { raw: 9, name: "item", },
        ty: Prim(String),
        style: Positional,
        default_expr: None,
        is_using: false,
      },
      {
        id: { raw: 10, name: "_u0", },
        ty: Named(@elab.TypeRef::new("ui", "Composer"), []),
        style: Positional,
        default_expr: None,
        is_using: true,
      },
    ],
    body=e_str,
    is_async=false,
    is_nocancel=false,
  )
  match lambda_view {
    Lambda(params~, ..) => {
      assert_eq(params.filter(fn(p) { !p.is_using }).length(), 1)
      assert_eq(params.filter(fn(p) { p.is_using }).length(), 1)
    }
    _ => fail("expected Lambda view")
  }

  // Quote splicing for LocalId and PatId
  let qb = @elab.QuoteBuilder::new()
  qb.push_tokens("let ")
  qb.push_local(lid1)
  qb.push_tokens(" = match opt { ")
  qb.push_pat(pid)
  qb.push_tokens(" => ")
  qb.push_expr(e_str.id)
  qb.push_tokens(" }")
  assert_eq(
    qb.finish().render_debug(),
    "let <local#4:count> = match opt { <pat#1> => <expr#1> }",
  )
}

///|
test "elab/ctx: TermCtx::mock inspect_expr, free_vars, expr_effects, expr_info, rollback ABA, and arrow unify" {
  let sp = @elab.Span::new(File(1), 0, 5)
  let tctx = @elab.TermCtx::mock(
    pkg_name="demo/ui",
    locals=[
      { name: "count", ty: Prim(Int), mutable: true, span: sp },
    ],
  )

  // Default mock reflection on literals, locals, globals, and complex expressions
  let e_str = tctx.elab_expr(@elab.Syntax::from_raw("\"hello\"", span=sp))
  assert_eq(tctx.inspect_expr(e_str.id), Lit(String("hello")))
  assert_eq(tctx.free_vars(e_str.id), [])
  assert_true(tctx.expr_effects(e_str.id).can_move_into_closure())
  assert_eq(tctx.expr_info(e_str.id), e_str)

  let e_int = tctx.elab_expr(@elab.Syntax::from_raw("42", span=sp))
  assert_eq(tctx.inspect_expr(e_int.id), Lit(Int(42L, raw="42")))
  assert_eq(tctx.free_vars(e_int.id), [])

  let e_unit = tctx.elab_expr(@elab.Syntax::from_raw("()", span=sp))
  assert_eq(tctx.inspect_expr(e_unit.id), Lit(Unit))

  let e_local = tctx.elab_expr(@elab.Syntax::from_raw("count", span=sp))
  assert_eq(
    tctx.inspect_expr(e_local.id),
    Ident(Local(id={ raw: 1, name: "count", }, mutable=true)),
  )
  let fvs_local = tctx.free_vars(e_local.id)
  assert_eq(fvs_local.length(), 1)
  assert_eq(fvs_local[0].id, Some({ raw: 1, name: "count", }))
  assert_eq(fvs_local[0].mutable, true)
  assert_eq(fvs_local[0].is_local, true)
  assert_eq(fvs_local[0].is_read, true)
  assert_eq(fvs_local[0].is_mutated, false)

  // expr_info zonks metavariables after unification
  let m = tctx.fresh_meta(hint="g")
  let e_global = tctx.elab_expr(
    @elab.Syntax::from_raw("global_val", span=sp),
    expected=m,
  )
  assert_eq(tctx.expr_info(e_global.id).ty, m)
  tctx.unify(m, Prim(String))
  assert_eq(tctx.expr_info(e_global.id).ty, Prim(String))
  assert_eq(tctx.free_vars(e_global.id)[0].ty, Prim(String))
  assert_eq(tctx.free_vars(e_global.id)[0].is_local, false)

  // Arrow unification respects using_tys
  let m_ctx = tctx.fresh_meta(hint="ctx")
  let composer : @elab.Ty = Named(@elab.TypeRef::new("ui", "Composer"), [])
  let a1 = @elab.Ty::arrow(
    params=[Prim(Int)],
    using_tys=[m_ctx],
    ret=Prim(Unit),
  )
  let a2 = @elab.Ty::arrow(
    params=[Prim(Int)],
    using_tys=[composer],
    ret=Prim(Unit),
  )
  let a_plain = @elab.Ty::arrow(params=[Prim(Int)], ret=Prim(Unit))
  assert_eq(tctx.try_unify(a2, a_plain), false)
  assert_true(tctx.try_unify(a1, a2))
  assert_eq(tctx.zonk(m_ctx), composer)

  // Checkpoint rollback invalidates ExprIds with ABA slot_gen bump
  let mut stale_id : @elab.ExprId = { index: -1, slot_gen: 0, body_gen: 0, }
  let res : Unit? = tctx.try_speculate(
    fn() -> Unit raise @elab.ElabFail {
      let tmp = tctx.elab_expr(@elab.Syntax::from_raw("99", span=sp))
      stale_id = tmp.id
      tctx.fail("rollback")
    },
  )
  assert_eq(res, None)
  // Re-allocate same slot index: slot_gen must advance so stale_id stays rejected!
  let fresh = tctx.elab_expr(@elab.Syntax::from_raw("100", span=sp))
  assert_eq(fresh.id.index, stale_id.index)
  assert_true(fresh.id.slot_gen > stale_id.slot_gen)
  assert_eq(tctx.inspect_expr(fresh.id), Lit(Int(100L, raw="100")))

  let mut stale_caught = false
  try {
    let _ = tctx.inspect_expr(stale_id)
  } catch {
    @elab.ElabFail::StaleHandle(_) => stale_caught = true
    _ => fail("expected StaleHandle on rolled-back ExprId")
  }
  assert_true(stale_caught)

  // Custom mock callbacks override inspect_expr / free_vars / expr_effects / expr_info
  let custom_eff : @elab.ExprEffects = {
    has_return: false,
    has_break_or_continue: false,
    has_raise: true,
    has_async: false,
  }
  let custom_ctx = @elab.TermCtx::mock(
    inspect_expr=fn(id) { Other(kind="Custom", id~) },
    free_vars=fn(_id) {
      [
        {
          id: Some({ raw: 4, name: "sig", }),
          pkg: "",
          name: "sig",
          ty: Named(@elab.TypeRef::new("ui", "Signal"), [Prim(Int)]),
          mutable: false,
          is_read: true,
          is_mutated: false,
          is_local: true,
          is_fn: false,
          span: sp,
        },
      ]
    },
    expr_effects=fn(_id) { custom_eff },
    expr_info=fn(id) { { id, ty: Prim(Bool), span: sp, is_postponed: false } },
  )
  let probe_id : @elab.ExprId = { index: 0, slot_gen: 0, body_gen: 0, }
  assert_eq(custom_ctx.inspect_expr(probe_id), Other(kind="Custom", id=probe_id))
  assert_eq(custom_ctx.free_vars(probe_id)[0].name, "sig")
  assert_eq(custom_ctx.expr_effects(probe_id).can_move_into_closure(), false)
  assert_eq(custom_ctx.expr_info(probe_id).ty, Prim(Bool))
}

///|
test "elab: Syntax::from_raw decimal digits, scientific floats, and nested interp quotes" {
  // 1. Decimal integers must NOT swallow hex letters a-f / A-F
  let dec_alpha = @elab.Syntax::from_raw("12abc")
  assert_eq(dec_alpha.tokens.length(), 2)
  assert_true(dec_alpha.tokens[0] is Token(kind=IntLit, text="12", ..))
  assert_true(dec_alpha.tokens[1] is Token(kind=Ident, text="abc", ..))

  let dec_upper = @elab.Syntax::from_raw("99FF")
  assert_eq(dec_upper.tokens.length(), 2)
  assert_true(dec_upper.tokens[0] is Token(kind=IntLit, text="99", ..))
  assert_true(dec_upper.tokens[1] is Token(kind=UpperIdent, text="FF", ..))

  // Hex literals still accept a-f / A-F
  let hex_lit = @elab.Syntax::from_raw("0xdead_BEEFUL")
  assert_eq(hex_lit.tokens.length(), 1)
  assert_true(hex_lit.tokens[0] is Token(kind=IntLit, text="0xdead_BEEFUL", ..))

  // 2. Scientific notation floats must remain a single FloatLit token
  for raw_f in ["1.5e-3", "2E+4", "1e10", "3.14e0", "1.5e-3F"] {
    let stx = @elab.Syntax::from_raw(raw_f)
    assert_eq(stx.tokens.length(), 1)
    assert_true(stx.tokens[0] is Token(kind=FloatLit, text=t, ..) && t == raw_f)
  }

  // 3. Nested \{...} string interpolation with inner quotes stays a single StringLit
  let interp_src = "\"hi \\{foo(\"bar\", \\{baz(\"x\")})}!\""
  let interp_stx = @elab.Syntax::from_raw(interp_src)
  assert_eq(interp_stx.tokens.length(), 1)
  assert_true(
    interp_stx.tokens[0] is Token(kind=StringLit, text=t, ..) && t == interp_src,
  )
}

///|
test "elab: mock_unify_ty NamedTuple + RaisePolyTy and TypeRef::to_source no slash" {
  // TypeRef::to_source & TraitRef::to_source emit legal @alias.Sym without '/'
  assert_eq(
    @elab.TypeRef::new("graft-lang/graft/sema", "Ty").to_source(),
    "@sema.Ty",
  )
  assert_eq(
    @elab.TraitRef::new("graft-lang/std/tuple", "FieldTransform").to_source(),
    "@tuple.FieldTransform",
  )
  assert_eq(@elab.TypeRef::new("ui", "Node").to_source(), "@ui.Node")
  assert_eq(@elab.TypeRef::new("", "Local").to_source(), "Local")

  // mock_unify_ty handles Ty::NamedTuple and ErrView::RaisePolyTy
  let tctx = @elab.TermCtx::mock()
  let m1 = tctx.fresh_meta(hint="a")
  let m2 = tctx.fresh_meta(hint="b")
  let r1 : @elab.Ty = NamedTuple([("id", m1), ("name", Prim(String))])
  let r2 : @elab.Ty = NamedTuple([("id", Prim(Int)), ("name", m2)])
  assert_true(tctx.try_unify(r1, r2))
  assert_eq(tctx.zonk(m1), Prim(Int))
  assert_eq(tctx.zonk(m2), Prim(String))

  // Mismatched labels or lengths must fail unification
  let r_wrong_key : @elab.Ty = NamedTuple([
    ("uid", Prim(Int)),
    ("name", Prim(String)),
  ])
  assert_eq(tctx.try_unify(r2, r_wrong_key), false)
  let r_short : @elab.Ty = NamedTuple([("id", Prim(Int))])
  assert_eq(tctx.try_unify(r2, r_short), false)

  // RaisePolyTy unification and rendering
  let m_err = tctx.fresh_meta(hint="e")
  let f1 = @elab.Ty::arrow(
    params=[Prim(Int)],
    ret=Prim(Bool),
    err=RaisePolyTy(m_err),
  )
  let f2 = @elab.Ty::arrow(
    params=[Prim(Int)],
    ret=Prim(Bool),
    err=RaisePolyTy(Named(@elab.TypeRef::new("", "MyErr"), [])),
  )
  assert_true(tctx.try_unify(f1, f2))
  assert_eq(tctx.zonk(m_err), Named(@elab.TypeRef::new("", "MyErr"), []))
  assert_eq(f2.to_source(), "(Int) -> Bool raise? MyErr")
}

///|
test "elab: ABI_VERSION, AttrView, DeclView, DeclOut::Replace, BodyOut::ReplaceWithHelpers, PatView, Quote" {
  assert_eq(@elab.ABI_VERSION, 1)

  // AttrView.is_macro & to_source
  let native_attr = @elab.AttrView::new(
    "derive",
    is_macro=false,
    args=@elab.Syntax::from_raw("Eq, Debug"),
  )
  assert_eq(native_attr.to_source(), "#derive(Eq, Debug)")
  let native_ns = @elab.AttrView::new("skip", pkg="coverage", is_macro=false)
  assert_eq(native_ns.to_source(), "#coverage.skip")
  let macro_attr = @elab.AttrView::new(
    "dialect",
    pkg="acme/dsl",
    is_macro=true,
    args=@elab.Syntax::from_raw("extends=L0Expr"),
  )
  assert_eq(macro_attr.to_source(), "#@dsl.dialect(extends=L0Expr)")

  // Quote & QuoteBuilder ($vis, $#attr, $#*attrs, $?opt)
  let qb = @elab.QuoteBuilder::new()
  qb.push_attrs([]) // empty attrs must produce zero blank lines
  assert_true(qb.finish().is_empty())
  qb.push_attrs([native_attr])
  qb.push_vis(PubAll)
  qb.push_tokens("enum L1Expr { Lit(Int) }")
  qb.push_opt_quote(None)
  qb.push_opt_quote(Some(@elab.Quote::raw_tokens(" // ok")))
  assert_eq(
    qb.finish().render_debug(),
    "#derive(Eq, Debug)\npub(all) enum L1Expr { Lit(Int) } // ok",
  )

  // DeclOut::Replace & BodyOut::ReplaceWithHelpers
  let repl_decl = @elab.DeclOut::replace(
    @elab.Quote::raw_tokens("pub(all) enum L1 { A }"),
  )
  assert_true(repl_decl is Replace(_))
  let body_only = @elab.BodyOut::replace(@elab.Quote::raw_tokens("42"))
  assert_true(body_only is Replace(_))
  let body_with_helpers = @elab.BodyOut::replace(
    @elab.Quote::raw_tokens("lower_arm(x)"),
    helpers=[@elab.Quote::raw_tokens("fn lower_arm(x) { x }")],
  )
  assert_true(body_with_helpers is ReplaceWithHelpers(helpers=[_], ..))

  // DeclCtx::postpone_on_type
  let dctx = @elab.DeclCtx::mock()
  let mut postponed_name = ""
  try {
    let _ : Unit = dctx.postpone_on_type("L1Expr", reason="waiting for wave 2")
  } catch {
    @elab.ElabFail::PostponedType(name, _, reason) => {
      assert_eq(reason, "waiting for wave 2")
      postponed_name = name
    }
    _ => fail("expected PostponedType")
  }
  assert_eq(postponed_name, "L1Expr")

  // DeclView: Trait, Impl, ExternFunc, TupleStruct
  let sp = @elab.Span::empty()
  let trait_d : @elab.DeclView = Trait(
    {
      name: "Walk",
      pkg: "demo/ast",
      vis: PubOpen,
      type_params: ["T"],
      supers: [@elab.TraitRef::new("", "Eq")],
      methods: [
        {
          name: "walk",
          type_params: [],
          params: [],
          ret_ty: Prim(Unit),
          err: NoRaise,
          is_async: false,
          is_nocancel: false,
          has_default: false,
          attrs: [],
          doc: "",
          span: sp,
        },
      ],
      attrs: [],
      doc: "",
      span: sp,
    },
  )
  assert_eq(trait_d.name(), "Walk")
  assert_eq(trait_d.vis(), PubOpen)

  let impl_d : @elab.DeclView = Impl(
    {
      trait_ref: @elab.TraitRef::new("", "Show"),
      self_ty: Named(@elab.TypeRef::new("", "Expr"), []),
      pkg: "demo/ast",
      vis: Pub,
      type_params: [],
      method_name: "output",
      attrs: [],
      doc: "",
      span: sp,
    },
  )
  assert_eq(impl_d.name(), "output")

  let ext_d : @elab.DeclView = ExternFunc(
    {
      name: "c_abs",
      pkg: "demo/ffi",
      vis: Default,
      lang: "c",
      params: [],
      ret_ty: Prim(Int),
      attrs: [],
      doc: "",
      span: sp,
    },
  )
  assert_eq(ext_d.name(), "c_abs")

  // TermCtx::inspect_pat & PatView
  let pat_id : @elab.PatId = { index: 3, slot_gen: 0, body_gen: 0 }
  let sample_pat : @elab.PatView = Ctor(
    type_ref=@elab.TypeRef::new("demo/ast", "L0Expr"),
    name="Add",
    args=[
      (None, Var(id={ raw: 1, name: "lhs" }, ty=Prim(Int), mutable=false, span=sp)),
      (None, Wildcard(span=sp)),
    ],
    is_open=false,
    span=sp,
  )
  let tctx = @elab.TermCtx::mock(
    inspect_pat=id => {
      if id == pat_id {
        sample_pat
      } else {
        raise @elab.ElabFail::StaleHandle("unknown pat")
      }
    },
  )
  assert_eq(tctx.inspect_pat(pat_id), sample_pat)
  assert_eq(sample_pat.span(), sp)

  // Lossless Ty variants: Param, Quant, Opaque, Skolem(level)
  let p_ty : @elab.Ty = Param("T")
  let q_ty : @elab.Ty = Quant(2)
  let o_ty : @elab.Ty = Opaque(kind="MatchTypeApp", source="Concat[A, B]", handle=7)
  assert_eq(p_ty.is_concrete(), false)
  assert_eq(q_ty.is_concrete(), false)
  assert_eq(o_ty.is_concrete(), false)
  assert_eq(p_ty.to_source(), "T")
  assert_eq(q_ty.to_source(), "'q2")
  assert_eq(o_ty.to_source(), "Concat[A, B]")
  assert_eq(@elab.Ty::skolem(5, "A", level=2), Skolem(id=5, name="A", level=2))
}

///|
test "elab: write_token_trees separates Keyword from BytesLit/StringLit/CharLit" {
  let sp = @elab.Span::empty()
  let sc = @elab.ScopeId::root()
  let stx = @elab.Syntax::from_tokens(
    [
      Token(kind=Keyword, text="return", scope=sc, span=sp),
      Token(kind=BytesLit, text="b\"x\"", scope=sc, span=sp),
    ],
  )
  assert_eq(stx.raw, "return b\"x\"")
  let stx_str = @elab.Syntax::from_tokens(
    [
      Token(kind=Keyword, text="return", scope=sc, span=sp),
      Token(kind=StringLit, text="\"ok\"", scope=sc, span=sp),
    ],
  )
  assert_eq(stx_str.raw, "return \"ok\"")
}

///|
test "elab: DeclSite::ItemMacro carries vis, attrs, delim, body, raw_body, and span" {
  let sp = @elab.Span::new(File(1), 0, 42)
  let body_stx = @elab.Syntax::from_raw(
    "L1 extends L0 { enum Expr { - Neg } }",
    kind=TokenList,
    span=sp,
  )
  let derive_attr : @elab.AttrView = {
    pkg: "",
    name: "derive",
    is_macro: false,
    args: @elab.Syntax::from_raw("Eq, Debug", kind=AttrArgs),
    span: sp,
  }
  let site : @elab.DeclSite = ItemMacro(
    macro_alias="dsl",
    name="language",
    vis=PubAll,
    attrs=[derive_attr],
    delim="{",
    body=body_stx,
    raw_body=body_stx.raw,
    span=sp,
  )
  assert_eq(site.span(), sp)
  match site {
    ItemMacro(macro_alias~, name~, vis~, attrs~, delim~, body~, raw_body~, span~) => {
      assert_eq(macro_alias, "dsl")
      assert_eq(name, "language")
      assert_eq(vis, PubAll)
      assert_eq(attrs.length(), 1)
      assert_eq(attrs[0].name, "derive")
      assert_eq(delim, "{")
      assert_eq(body.kind, TokenList)
      assert_eq(raw_body, "L1 extends L0 { enum Expr { - Neg } }")
      assert_eq(span, sp)
    }
    _ => fail("expected ItemMacro")
  }
}

///|
test "elab: put_meta, get_meta, and postpone_on_meta across DeclCtx, TermCtx, and IdeCtx" {
  let dctx = @elab.DeclCtx::mock(
    pkg_name="demo/app",
    meta=[("dep/base", "dsl.lang", "L0", "schema-l0")],
  )
  assert_eq(
    dctx.get_meta(ns="dsl.lang", key="L0", pkg="dep/base"),
    Some("schema-l0"),
  )
  assert_eq(
    dctx.get_meta(ns="dsl.lang", key="L0", pkg="base"),
    Some("schema-l0"),
  )
  assert_eq(dctx.get_meta(ns="dsl.lang", key="L1"), None)
  dctx.put_meta(ns="dsl.lang", key="L1", value="schema-l1")
  assert_eq(
    dctx.get_meta(ns="dsl.lang", key="L1"),
    Some("schema-l1"),
  )
  assert_eq(
    dctx.get_meta(ns="dsl.lang", key="L1", pkg="demo/app"),
    Some("schema-l1"),
  )

  let sp = @elab.Span::new(File(0), 10, 20)
  let mut caught_decl_meta = false
  try {
    let _ : Unit = dctx.postpone_on_meta(
      ns="dsl.lang",
      key="L2",
      span=sp,
      reason="waiting for L2",
    )
  } catch {
    @elab.ElabFail::PostponedMeta("", "dsl.lang", "L2", csp, "waiting for L2") => {
      assert_eq(csp, sp)
      caught_decl_meta = true
    }
    _ => fail("expected PostponedMeta from DeclCtx")
  }
  assert_true(caught_decl_meta)

  // TermCtx::try_speculate must roll back and re-raise PostponedMeta (uncatchable).
  let diags : Array[@elab.Diag] = []
  let tctx = @elab.TermCtx::mock(
    pkg_name="demo/app",
    meta=[("", "dsl.lang", "L1", "schema-l1")],
    diags~,
  )
  assert_eq(
    tctx.get_meta(ns="dsl.lang", key="L1"),
    Some("schema-l1"),
  )
  let mut caught_term_meta = false
  try {
    let _ : Unit? = tctx.try_speculate(fn() raise @elab.ElabFail {
      tctx.emit_diag(@elab.Diag::warning("speculative"))
      tctx.postpone_on_meta(
        ns="dsl.lang",
        key="L2",
        pkg="dep/other",
        span=sp,
        reason="need L2",
      )
    })
  } catch {
    @elab.ElabFail::PostponedMeta(
      "dep/other",
      "dsl.lang",
      "L2",
      csp,
      "need L2",
    ) => {
      assert_eq(csp, sp)
      caught_term_meta = true
    }
    _ => fail("expected PostponedMeta re-raised from TermCtx::try_speculate")
  }
  assert_true(caught_term_meta)
  assert_eq(diags.length(), 0)

  // IdeCtx::get_meta queries current and dependency packages.
  let ictx = @elab.IdeCtx::mock(
    pkg_name="demo/app",
    meta=[("", "dsl.lang", "L0", "ide-l0")],
  )
  assert_eq(
    ictx.get_meta(ns="dsl.lang", key="L0"),
    Some("ide-l0"),
  )
}

///|
test "elab: Ident::to_source, Ty::Meta::to_source, tokenize_raw_flat, and unescape_string_lit" {
  // Ident::to_source uses pkg_alias_segment (never illegal @a/b/c.Sym)
  assert_eq(
    @elab.Ident::pkg("graft-lang/std/elab", "Quote").to_source(),
    "@elab.Quote",
  )
  assert_eq(@elab.Ident::pkg("ui", "Button").to_source(), "@ui.Button")
  assert_eq(@elab.Ident::raw("local_x").to_source(), "local_x")

  // Ty::Meta(_) renders as "_" matching sema
  let meta_ty : @elab.Ty = Meta(id=42)
  assert_eq(meta_ty.to_source(), "_")
  let meta_arr : @elab.Ty = Named(@elab.TypeRef::new("", "Array"), [Meta(id=1)])
  assert_eq(meta_arr.to_source(), "Array[_]")

  // tokenize_raw_flat: UTF-16 surrogate pairs stay intact
  let emoji_stx = @elab.Syntax::from_raw("🚀 + 🎉")
  assert_eq(emoji_stx.tokens.length(), 3)
  guard emoji_stx.tokens[0] is Token(text="🚀", ..) else {
    fail("expected intact 🚀 surrogate pair token")
  }
  guard emoji_stx.tokens[2] is Token(text="🎉", ..) else {
    fail("expected intact 🎉 surrogate pair token")
  }

  // tokenize_raw_flat: #| and $| multiline string lines scan to EOL
  let ml_stx = @elab.Syntax::from_raw("#|hello (world)\n$|foo {bar}\nx")
  assert_eq(ml_stx.tokens.length(), 3)
  guard ml_stx.tokens[0] is Token(kind=StringLit, text="#|hello (world)", ..) else {
    fail("expected #| multiline StringLit token")
  }
  guard ml_stx.tokens[1] is Token(kind=StringLit, text="$|foo {bar}", ..) else {
    fail("expected $| multiline StringLit token")
  }
  guard ml_stx.tokens[2] is Token(kind=Ident, text="x", ..) else {
    fail("expected trailing ident token")
  }

  // tokenize_raw_flat: compound assign & range operators
  let ops_stx = @elab.Syntax::from_raw(
    "%= &= |= ^= >.. >=.. ..<= <<= >>= ..< ..=",
  )
  let op_texts = ops_stx.tokens.map(fn(t) {
    match t {
      Token(kind=Punct, text~, ..) => text
      _ => ""
    }
  })
  assert_eq(op_texts, [
    "%=", "&=", "|=", "^=", ">..", ">=..", "..<=", "<<=", ">>=", "..<", "..=",
  ])

  // unescape_string_lit: \b and 4-hex \uNNNN escapes (and reject surrogates)
  assert_eq(@elab.unescape_string_lit("\"a\\bb\""), Some("a\u{0008}b"))
  assert_eq(@elab.unescape_string_lit("\"\\u0041\\u3042\""), Some("Aあ"))
  assert_eq(@elab.unescape_string_lit("\"\\uD800\""), None)
  assert_eq(@elab.unescape_string_lit("\"\\u12\""), None)
}

///|
test "elab: write_token_trees #|/$| and punct_could_glue, iterative scan_quoted, bytes literals, and empty pkg alias" {
  // write_token_trees emits newline after #| and $| before Token, Group, and closing delim
  let ml_tok = @elab.Syntax::from_raw("#|hello\n$|world\nfoo")
  assert_eq(@elab.Syntax::from_tokens(ml_tok.tokens).raw, "#|hello\n$|world\nfoo")
  let ml_grp = @elab.Syntax::from_raw("#|hello\n(1 + 2)")
  assert_eq(@elab.Syntax::from_tokens(ml_grp.tokens).raw, "#|hello\n(1+2)")
  let ml_in_grp = @elab.Syntax::from_raw("(#|hello\n)")
  assert_eq(@elab.Syntax::from_tokens(ml_in_grp.tokens).raw, "(#|hello\n)")
  let sp = @elab.Span::empty()
  let sc = @elab.ScopeId::root()
  let pt = fn(t : String) -> @elab.TokenTree {
    Token(kind=Punct, text=t, scope=sc, span=sp)
  }
  // punct_could_glue separates #,| ; >,.. ; ..,< ; ..,= ; >=,.. ; ..,<=
  assert_eq(@elab.Syntax::from_tokens([pt("#"), pt("|")]).raw, "# |")
  assert_eq(@elab.Syntax::from_tokens([pt(">"), pt("..")]).raw, "> ..")
  assert_eq(@elab.Syntax::from_tokens([pt(".."), pt("<")]).raw, ".. <")
  assert_eq(@elab.Syntax::from_tokens([pt(".."), pt("=")]).raw, ".. =")
  assert_eq(@elab.Syntax::from_tokens([pt(">="), pt("..")]).raw, ">= ..")
  assert_eq(@elab.Syntax::from_tokens([pt(".."), pt("<=")]).raw, ".. <=")

  // b"\{...}" does NOT enter string interpolation mode
  let bytes_stx = @elab.Syntax::from_raw("b\"\\{unclosed\" + x")
  assert_eq(bytes_stx.tokens.length(), 3)
  guard bytes_stx.tokens[0] is Token(kind=BytesLit, text="b\"\\{unclosed\"", ..) else {
    fail("expected BytesLit without interpolation for b\"\\{unclosed\"")
  }
  guard bytes_stx.tokens[1] is Token(kind=Punct, text="+", ..) else {
    fail("expected + after BytesLit")
  }
  guard bytes_stx.tokens[2] is Token(kind=Ident, text="x", ..) else {
    fail("expected trailing ident x after BytesLit")
  }
  // Nested b"\{unclosed" inside a real string interpolation also works cleanly
  let nested_bytes_stx = @elab.Syntax::from_raw("\"outer \\{ b\"\\{unclosed\" } tail\" + y")
  assert_eq(nested_bytes_stx.tokens.length(), 3)
  guard nested_bytes_stx.tokens[0] is Token(kind=StringLit, ..) else {
    fail("expected single StringLit containing nested bytes literal")
  }
  assert_eq(@elab.split_csv_args("b\"\\{a,b\", c"), ["b\"\\{a,b\"", "c"])

  // Deeply nested "\{...}" does not overflow host stack
  let deep_raw = "\"\\{".repeat(5000) + "}\"".repeat(5000)
  let deep_stx = @elab.Syntax::from_raw(deep_raw)
  assert_eq(deep_stx.tokens.length(), 1)
  guard deep_stx.tokens[0] is Token(kind=StringLit, text~, ..) else {
    fail("expected single StringLit for deeply nested interpolation")
  }
  assert_eq(text.length(), deep_raw.length())

  // Ident::to_source() returns bare name when pkg_alias_segment is empty
  assert_eq(@elab.Ident::pkg("/", "Foo").to_source(), "Foo")
  assert_eq(@elab.Ident::pkg("a/b/", "Bar").to_source(), "Bar")
}

