///|
test "tokens_preserved_cst rejects dropping comma from 1-ary tuples while allowing trailing comma normalization on 2-ary tuples" {
  let expr1_ok = @cst.parse_cst("fn f(x : Int) -> (Int,) { (x,) }\n")
  let expr1_bad_expr = @cst.parse_cst("fn f(x : Int) -> (Int,) { (x) }\n")
  let expr1_bad_ty = @cst.parse_cst("fn f(x : Int) -> (Int) { (x,) }\n")
  assert_true(tokens_preserved_cst(expr1_ok.root, expr1_ok.root))
  assert_false(tokens_preserved_cst(expr1_ok.root, expr1_bad_expr.root))
  assert_false(tokens_preserved_cst(expr1_ok.root, expr1_bad_ty.root))

  let pat1_ok = @cst.parse_cst("fn f(t : (Int,)) -> Int { let (x,) = t; x }\n")
  let pat1_bad = @cst.parse_cst("fn f(t : (Int,)) -> Int { let (x) = t; x }\n")
  assert_false(tokens_preserved_cst(pat1_ok.root, pat1_bad.root))

  // 2-ary tuples still allow optional trailing comma normalization
  let tup2_no_trail = @cst.parse_cst("fn f() { (1, 2) }\n")
  let tup2_trail = @cst.parse_cst("fn f() { (1, 2,) }\n")
  assert_true(tokens_preserved_cst(tup2_no_trail.root, tup2_trail.root))
}

///|
test "format_gmbt formats @graft.quote! blocks with splices idempotently" {
  let single =
    #|pub fn q(x : Quote, xs : Array[Quote]) -> Quote {
    #|  @graft.quote!{ $x + $(foo(1)) + $*(xs, ", ") + $$ }
    #|}
    #|
  let fmt1 = format_gmbt(single)
  assert_true(fmt1.contains("@graft.quote! {"))
  assert_true(fmt1.contains("$x"))
  assert_true(fmt1.contains("$(foo(1))"))
  assert_true(fmt1.contains("$*(xs, \", \")"))
  assert_true(fmt1.contains("$$"))
  assert_eq(format_gmbt(fmt1), fmt1)

  let multi =
    #|pub fn gen(name : Ident, body : Quote, params : Array[Quote]) -> Quote {
    #|  @graft.quote!{
    #|      pub fn $name($*(params, ", ")) -> Int {
    #|        $(body)
    #|      }
    #|  }
    #|}
    #|
  let mfmt1 = format_gmbt(multi)
  assert_true(
    mfmt1.contains(
      "@graft.quote! {\n    pub fn $name($*(params, \", \")) -> Int {\n      $(body)\n    }\n  }",
    ),
  )
  assert_eq(format_gmbt(mfmt1), mfmt1)
}
