///|
test "testing: builders, harnesses, and quote/failure/postpone assertions" {
  let e = @testing.mk_enum(
    "L0Expr",
    [
      @testing.mk_variant("Lit", fields=[@testing.mk_variant_field(Prim(Int))]),
      @testing.mk_variant("Var", fields=[@testing.mk_variant_field(Prim(String))]),
    ],
    attrs=[@testing.mk_attr("derive", is_macro=false, args="Eq, Debug")],
  )
  let h = @testing.DeclTestHarness::new(decls=[Enum(e)])
  assert_true(
    h.ctx.lookup_adt_def(@elab.TypeRef::new("", "L0Expr")) is Enum(_),
  )

  let site = @testing.mk_decl_attr_site(
    Enum(e),
    name="dialect",
    macro_alias="nanopass",
    args="extends=L0Expr",
  )
  assert_true(site is Attr(name="dialect", ..))

  let q = @elab.Quote::raw_tokens("pub(all) enum L1Expr { Lit(Int) }")
  @testing.assert_quote_contains(q, "enum L1Expr")
  @testing.assert_quote_not_contains(q, "Var")
  @testing.assert_decl_items_contains(@elab.DeclOut::items(q), "L1Expr")
  @testing.assert_decl_replace_contains(@elab.DeclOut::replace(q), "Lit(Int)")

  @testing.assert_elab_fails_with(
    fn() -> Unit raise @elab.ElabFail { h.ctx.fail("missing variant") },
    "missing variant",
  )
  @testing.assert_postpones_on_type(
    fn() -> Unit raise @elab.ElabFail { h.ctx.postpone_on_type("L1Expr") },
    "L1Expr",
  )

  let pat_id : @elab.PatId = { index: 0, slot_gen: 0, body_gen: 0 }
  let th = @testing.TermTestHarness::new(
    inspect_pat=fn(_id) { Wildcard(span=@elab.Span::empty()) },
  )
  assert_eq(th.ctx.inspect_pat(pat_id), Wildcard(span=@elab.Span::empty()))
}
