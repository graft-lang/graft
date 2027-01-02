///|
test "parse/cursor: peek, next, save/restore, expect_ident/keyword/punct/string/int/bool/eof" {
  let cur = @parse.TokenCursor::from_raw(
    "extends = L0Expr, count = -42, flag = true, label = \"ok\\n\"",
  )
  assert_eq(cur.is_eof(), false)
  assert_eq(cur.pos(), 0)
  assert_true(cur.remaining() > 0)

  let (k1, _) = cur.expect_lower_ident()
  assert_eq(k1, "extends")
  let _ = cur.expect_punct("=")
  let mark = cur.save()
  let (ty_name, _) = cur.expect_upper_ident()
  assert_eq(ty_name, "L0Expr")
  cur.restore(mark)
  let (ty_name2, _) = cur.expect_ident()
  assert_eq(ty_name2, "L0Expr")
  assert_true(cur.eat_punct(","))

  let (k2, _) = cur.expect_ident()
  assert_eq(k2, "count")
  let _ = cur.expect_punct("=")
  let (n, _) = cur.expect_int()
  assert_eq(n, -42L)
  let _ = cur.expect_punct(",")

  let (k3, _) = cur.expect_ident()
  assert_eq(k3, "flag")
  let _ = cur.expect_punct("=")
  let (b, _) = cur.expect_bool()
  assert_eq(b, true)
  let _ = cur.expect_punct(",")

  let (k4, _) = cur.expect_ident()
  assert_eq(k4, "label")
  let _ = cur.expect_punct("=")
  let (s, _) = cur.expect_string()
  assert_eq(s, "ok\n")
  cur.expect_eof()
  assert_true(cur.is_eof())
}

///|
test "parse/cursor: parse_delimited and parse_kv_args for multi-pass DSL macro attributes" {
  let cur = @parse.TokenCursor::from_raw(
    "extends = L0Expr, drop = [LetRec, While], nonterminals = [(L0Arm, L1Arm), (L0Stmt, L1Stmt)], strict,",
  )
  let args = cur.parse_kv_args()
  assert_eq(args.length(), 4)

  guard args[0] is Kv(a0) else { fail("expected Kv for extends") }
  assert_eq(a0.key, "extends")
  assert_eq(a0.value.as_ident().unwrap().name, "L0Expr")

  guard args[1] is Kv(a1) else { fail("expected Kv for drop") }
  assert_eq(a1.key, "drop")
  let drop_names = @parse.TokenCursor::from_syntax(a1.value).parse_delimited(
    Bracket,
    ",",
    c => c.expect_upper_ident().0,
  )
  assert_eq(drop_names, ["LetRec", "While"])

  guard args[2] is Kv(a2) else { fail("expected Kv for nonterminals") }
  assert_eq(a2.key, "nonterminals")
  let pairs = @parse.TokenCursor::from_syntax(a2.value).parse_delimited(
    Bracket,
    ",",
    c => {
      let (inner, _) = c.expect_group(Paren)
      let (lhs, _) = inner.expect_upper_ident()
      let _ = inner.expect_punct(",")
      let (rhs, _) = inner.expect_upper_ident()
      inner.expect_eof()
      (lhs, rhs)
    },
  )
  assert_eq(pairs, [("L0Arm", "L1Arm"), ("L0Stmt", "L1Stmt")])

  guard args[3] is Pos(a3) else { fail("expected Pos for strict") }
  assert_eq(a3.as_ident().unwrap().name, "strict")
}

///|
test "parse/cursor: keyword expectations and diagnostic errors" {
  let cur = @parse.TokenCursor::from_raw("fn foo(x)")
  let _ = cur.expect_keyword("fn")
  assert_eq(cur.eat_keyword("pub"), false)
  let (name, _) = cur.expect_lower_ident()
  assert_eq(name, "foo")
  let rest = cur.rest_syntax()
  assert_eq(rest.raw, "(x)")

  let bad_kv = @parse.TokenCursor::from_raw("key =")
  let mut failed = false
  try {
    let _ = bad_kv.parse_kv_args()
  } catch {
    @elab.ElabFail::Failed(d) => {
      assert_true(d.message.contains("missing value"))
      failed = true
    }
    _ => ()
  }
  assert_true(failed)

  // expect_int after '-' must report span of the offending token ("abc"), not '-'
  let bad_int = @parse.TokenCursor::from_raw("-abc")
  let mut err_span : @elab.Span? = None
  try {
    let _ = bad_int.expect_int()
  } catch {
    @elab.ElabFail::Failed(d) => {
      assert_true(d.message.contains("abc"))
      err_span = Some(d.span)
    }
    _ => ()
  }
  assert_eq(bad_int.pos(), 0)
  match err_span {
    Some(sp) => {
      assert_eq(sp.start, 1)
      assert_eq(sp.end, 4)
    }
    None => fail("expected ElabFail for -abc")
  }

  // DSL keywords (Ident / UpperIdent) match expect_keyword and eat_keyword
  let dsl_cur = @parse.TokenCursor::from_raw("or SELECT fn")
  let _ = dsl_cur.expect_keyword("or")
  assert_true(dsl_cur.eat_keyword("SELECT"))
  assert_true(dsl_cur.eat_keyword("fn"))
  dsl_cur.expect_eof()

  // parse_separated guards against cursor rewind (self.pos <= before)
  let rw_cur = @parse.TokenCursor::from_raw("a b")
  let _ = rw_cur.next()
  let mut hit_rewind = false
  try {
    let _ = rw_cur.parse_separated("", fn(c) {
      c.restore(0)
      0
    })
  } catch {
    @elab.ElabFail::Failed(d) => hit_rewind = d.message.contains("no progress")
    _ => ()
  }
  assert_true(hit_rewind)
}
