///|
test "custom_elab: plugin unit test with TermCtx::mock (zero graft/vm)" {
  let ctx = @elab.TermCtx::mock(
    expected_ty=@elab.Ty::Named({ pkg: "acme/demo", name: "RouteSpec", }, []),
    locals=[
      {
        name: "id",
        ty: @elab.Ty::Prim(@elab.PrimTy::Int),
        mutable: false,
        span: @elab.Span::empty(),
      },
      {
        name: "slug",
        ty: @elab.Ty::Prim(@elab.PrimTy::String),
        mutable: false,
        span: @elab.Span::empty(),
      },
    ],
  )
  let site = @elab.TermSite::Tag(
    macro_alias="http",
    name="route",
    delim="$\"",
    parts=[
      {
        site_id: 0,
        part_idx: 0,
        text: "/users/",
        span: @elab.Span::empty(),
      },
      {
        site_id: 0,
        part_idx: 1,
        text: "/posts/",
        span: @elab.Span::empty(),
      },
      { site_id: 0, part_idx: 2, text: "", span: @elab.Span::empty(), },
    ],
    splices=[
      @elab.Syntax::from_raw("id"),
      @elab.Syntax::from_raw("slug"),
    ],
    span=@elab.Span::empty(),
  )
  let out = @plugin.macro_route(ctx, site)
  guard out is Quoted(quote~, detail~, ..) else {
    abort("expected Quoted output")
  }
  assert_eq(detail, "2 param(s)")
  assert_true(
    quote.nodes.any(fn(n) {
      n == @elab.QuoteNode::Lit(@elab.Lit::str("/users/:id/posts/:slug"))
    }),
  )

  let dur_site = @elab.TermSite::Expr(
    macro_alias="units",
    name="dur",
    delim="paren",
    args=[@elab.Syntax::from_raw("5"), @elab.Syntax::from_raw("\"s\"")],
    raw_body="5, \"s\"",
    span=@elab.Span::empty(),
  )
  let dur_out = @plugin.macro_dur(ctx, dur_site)
  guard dur_out is Quoted(quote=dq, detail=dd, ..) else {
    abort("expected Quoted duration output")
  }
  assert_eq(dd, "5000ms")
  assert_eq(dq.nodes, [@elab.QuoteNode::Lit(@elab.Lit::int64(5000L))])
}
