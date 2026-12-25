///|
fn build_sexpr_pratt() -> @parse.Pratt[String] {
  let primary = (
    cur : @parse.TokenCursor,
    pratt : @parse.Pratt[String],
  ) => {
    match cur.peek() {
      Some(Token(kind=IntLit, text~, ..)) => {
        ignore(cur.next())
        text
      }
      Some(Token(kind=Ident | UpperIdent, text~, ..)) => {
        ignore(cur.next())
        text
      }
      Some(Group(delim=Paren, ..)) => {
        let (inner, _) = cur.expect_group(Paren)
        let e = pratt.parse(inner)
        inner.expect_eof()
        e
      }
      _ =>
        raise @elab.ElabFail::error(
          "expected primary expression",
          span=cur.span(),
        )
    }
  }
  @parse.Pratt::new(primary)
  .infix_keyword_left("or", 10, (l, r, _) => "(or \{l} \{r})")
  .infix_keyword_left("and", 20, (l, r, _) => "(and \{l} \{r})")
  .infix_keyword_right("implies", 5, (l, r, _) => "(implies \{l} \{r})")
  .prefix_keyword("not", 30, (e, _) => "(not \{e})")
  .infix_left("+", 40, (l, r, _) => "(+ \{l} \{r})")
  .infix_left("-", 40, (l, r, _) => "(- \{l} \{r})")
  .infix_left("*", 50, (l, r, _) => "(* \{l} \{r})")
  .infix_left("/", 50, (l, r, _) => "(/ \{l} \{r})")
  .infix_right("^", 60, (l, r, _) => "(^ \{l} \{r})")
  .prefix("-", 70, (e, _) => "(neg \{e})")
  .prefix("!", 70, (e, _) => "(! \{e})")
  .postfix("?", 80, (e, _) => "(try \{e})")
}

///|
test "parse/pratt: arithmetic precedence and left vs right associativity" {
  let p = build_sexpr_pratt()

  let c1 = @parse.TokenCursor::from_raw("1 + 2 * 3 - 4 / 2")
  assert_eq(p.parse(c1), "(- (+ 1 (* 2 3)) (/ 4 2))")
  c1.expect_eof()

  // Left-associative subtraction
  let c2 = @parse.TokenCursor::from_raw("1 - 2 - 3")
  assert_eq(p.parse(c2), "(- (- 1 2) 3)")
  c2.expect_eof()

  // Right-associative exponentiation: 2 ^ 3 ^ 2 == 2 ^ (3 ^ 2)
  let c3 = @parse.TokenCursor::from_raw("2 ^ 3 ^ 2")
  assert_eq(p.parse(c3), "(^ 2 (^ 3 2))")
  c3.expect_eof()

  // Interaction between * and ^
  let c4 = @parse.TokenCursor::from_raw("a * b ^ c ^ d * e")
  assert_eq(p.parse(c4), "(* (* a (^ b (^ c d))) e)")
  c4.expect_eof()
}

///|
test "parse/pratt: prefix, postfix, and parenthesized subexpressions" {
  let p = build_sexpr_pratt()

  // -a? => -(a?) because postfix ? (prec 80) binds tighter than prefix - (prec 70)
  let c1 = @parse.TokenCursor::from_raw("-a?")
  assert_eq(p.parse(c1), "(neg (try a))")
  c1.expect_eof()

  // !a + b => (!a) + b
  let c2 = @parse.TokenCursor::from_raw("!a + b")
  assert_eq(p.parse(c2), "(+ (! a) b)")
  c2.expect_eof()

  // a + -b => a + (-b)
  let c3 = @parse.TokenCursor::from_raw("a + -b")
  assert_eq(p.parse(c3), "(+ a (neg b))")
  c3.expect_eof()

  // Chained prefix and postfix
  let c4 = @parse.TokenCursor::from_raw("--a??")
  assert_eq(p.parse(c4), "(neg (neg (try (try a))))")
  c4.expect_eof()

  // Parenthesized subexpressions override precedence
  let c5 = @parse.TokenCursor::from_raw("-(a + b)? * (c - d)")
  assert_eq(p.parse(c5), "(* (neg (try (+ a b))) (- c d))")
  c5.expect_eof()
}

///|
test "parse/pratt: keyword operators (not, and, or, right-assoc implies)" {
  let p = build_sexpr_pratt()

  let c1 = @parse.TokenCursor::from_raw("not a and b or c and not d")
  assert_eq(p.parse(c1), "(or (and (not a) b) (and c (not d)))")
  c1.expect_eof()

  let c2 = @parse.TokenCursor::from_raw("a implies b implies c")
  assert_eq(p.parse(c2), "(implies a (implies b c))")
  c2.expect_eof()

  let c3 = @parse.TokenCursor::from_raw("x + 1 and y * 2 or z")
  assert_eq(p.parse(c3), "(or (and (+ x 1) (* y 2)) z)")
  c3.expect_eof()

  let p_post_kw = p.postfix_keyword("nullable", 80, (e, _) => "(nullable \{e})")
  let c4 = @parse.TokenCursor::from_raw("-a nullable + b")
  assert_eq(p_post_kw.parse(c4), "(+ (neg (nullable a)) b)")
  c4.expect_eof()
}

///|
test "parse/pratt: custom postfix (indexing, calls, field access) and custom infix (ternary)" {
  let base = build_sexpr_pratt()
  let p = @parse.Pratt::new((cur, pratt) => {
      match cur.peek() {
        Some(Token(kind=IntLit, text~, ..)) => {
          ignore(cur.next())
          text
        }
        Some(Token(kind=Ident | UpperIdent, text~, ..)) => {
          ignore(cur.next())
          text
        }
        Some(Group(delim=Paren, ..)) => {
          let (inner, _) = cur.expect_group(Paren)
          let e = pratt.parse(inner)
          inner.expect_eof()
          e
        }
        _ =>
          raise @elab.ElabFail::error("expected expression", span=cur.span())
      }
    })
    .infix_left("+", 40, (l, r, _) => "(+ \{l} \{r})")
    .infix_left("*", 50, (l, r, _) => "(* \{l} \{r})")
    .prefix("-", 70, (e, _) => "(neg \{e})")
    // Indexing a[i] at prec = 80 (tighter than prefix `-` prec = 70)
    .postfix_custom(
      cur => match cur.peek() {
        Some(Group(delim=Bracket, ..)) => Some(80)
        _ => None
      },
      (lhs, cur, pratt) => {
        let (inner, _) = cur.expect_group(Bracket)
        let idx = pratt.parse(inner)
        inner.expect_eof()
        "(idx \{lhs} \{idx})"
      },
    )
    // Call f(x, y) at prec = 80
    .postfix_custom(
      cur => match cur.peek() {
        Some(Group(delim=Paren, ..)) => Some(80)
        _ => None
      },
      (lhs, cur, pratt) => {
        let args = cur.parse_delimited(Paren, ",", c => pratt.parse(c))
        let joined = args.join(" ")
        if args.is_empty() {
          "(call \{lhs})"
        } else {
          "(call \{lhs} \{joined})"
        }
      },
    )
    // Field access a.b at prec = 80
    .postfix_custom(
      cur => match cur.peek() {
        Some(Token(kind=Punct, text=".", ..)) => Some(80)
        _ => None
      },
      (lhs, cur, _pratt) => {
        let _ = cur.expect_punct(".")
        let (field, _) = cur.expect_ident()
        "(field \{lhs} \{field})"
      },
    )
    // Ternary c ? t : e at (l_bp = 5, r_bp = 5) (right-associative, looser than `+` at 40)
    .infix_custom(
      cur => match cur.peek() {
        Some(Token(kind=Punct, text="?", ..)) => Some((5, 5))
        _ => None
      },
      (cond, cur, pratt, r_bp) => {
        let _ = cur.expect_punct("?")
        let then_e = pratt.parse(cur)
        let _ = cur.expect_punct(":")
        let else_e = pratt.parse_bp(cur, r_bp)
        "(?: \{cond} \{then_e} \{else_e})"
      },
    )

  let c1 = @parse.TokenCursor::from_raw("-f(1 + 2, x)[i].val")
  assert_eq(p.parse(c1), "(neg (field (idx (call f (+ 1 2) x) i) val))")
  c1.expect_eof()

  // Ternary precedence vs + and right-associativity
  let c2 = @parse.TokenCursor::from_raw("a + 1 ? b * 2 : c ? d : e + 3")
  assert_eq(p.parse(c2), "(?: (+ a 1) (* b 2) (?: c d (+ e 3)))")
  c2.expect_eof()

  // Verify immutability: overriding `+` on a derived Pratt does not mutate `base`
  let derived = base.infix_right("+", 40, (l, r, _) => "(+r \{l} \{r})")
  let c3 = @parse.TokenCursor::from_raw("1 + 2 + 3")
  assert_eq(base.parse(c3), "(+ (+ 1 2) 3)")
  let c4 = @parse.TokenCursor::from_raw("1 + 2 + 3")
  assert_eq(derived.parse(c4), "(+r 1 (+r 2 3))")
}

///|
test "parse/pratt: stops cleanly at outer delimiters and preserves peek-before-consume" {
  let p = build_sexpr_pratt()

  // Comma-separated expression list
  let c1 = @parse.TokenCursor::from_raw("1 + 2, 3 * 4, -x?")
  let items = c1.parse_separated(",", cur => p.parse(cur))
  assert_eq(items, ["(+ 1 2)", "(* 3 4)", "(neg (try x))"])
  c1.expect_eof()

  // Stops at ';' without consuming it
  let c2 = @parse.TokenCursor::from_raw("a + b; c")
  assert_eq(p.parse(c2), "(+ a b)")
  let _ = c2.expect_punct(";")
  assert_eq(p.parse(c2), "c")
  c2.expect_eof()

  // parse_bp leaves lower-precedence operators unconsumed
  let c3 = @parse.TokenCursor::from_raw("1 * 2 + 3")
  // `*` has prec = 50, `+` has prec = 40; parsing at min_bp = 45 stops before `+`
  assert_eq(p.parse_bp(c3, 45), "(* 1 2)")
  assert_true(c3.eat_punct("+"))
  assert_eq(p.parse(c3), "3")
  c3.expect_eof()

  // Custom matcher that advances cursor must still preserve peek-before-consume when l_bp < min_bp
  let p_custom = build_sexpr_pratt().infix_custom(
    cur => if cur.eat_punct("*") && cur.eat_punct("*") {
      Some((60, 60))
    } else {
      None
    },
    (lhs, cur, pratt, r_bp) => {
      let _ = cur.expect_punct("*")
      let _ = cur.expect_punct("*")
      let rhs = pratt.parse_bp(cur, r_bp)
      "(** \{lhs} \{rhs})"
    },
  )
  // Custom multi-token `**` must take priority over builtin `*` at min_bp = 0
  let c_pow = @parse.TokenCursor::from_raw("2 ** 3")
  assert_eq(p_custom.parse(c_pow), "(** 2 3)")
  c_pow.expect_eof()

  // Right-associativity and tighter precedence of `**` over `*`
  let c_pow_mix = @parse.TokenCursor::from_raw("2 * 3 ** 2 ** 4 * 5")
  assert_eq(p_custom.parse(c_pow_mix), "(* (* 2 (** 3 (** 2 4))) 5)")
  c_pow_mix.expect_eof()

  let c4 = @parse.TokenCursor::from_raw("2 ** 3")
  // min_bp = 100 > 60 => must NOT consume `*`!
  let mark_after_two = {
    let e = p_custom.parse_bp(c4, 100)
    assert_eq(e, "2")
    c4.pos()
  }
  assert_eq(mark_after_two, 1)
  let _ = c4.expect_punct("*")
  let _ = c4.expect_punct("*")
  assert_eq(p_custom.parse(c4), "3")
  c4.expect_eof()

  // Custom postfix takes priority over builtin postfix (`??` alongside `?`)
  let p_post = build_sexpr_pratt().postfix_custom(
    cur => if cur.eat_punct("?") && cur.eat_punct("?") {
      Some(90)
    } else {
      None
    },
    (lhs, cur, _pratt) => {
      let _ = cur.expect_punct("?")
      let _ = cur.expect_punct("?")
      "(unwrap2 \{lhs})"
    },
  )
  let c5 = @parse.TokenCursor::from_raw("a?? + b?")
  assert_eq(p_post.parse(c5), "(+ (unwrap2 a) (try b))")
  c5.expect_eof()

  // A low-bp postfix does not stop a higher-bp custom infix from matching at intermediate min_bp
  let p_mixed = @parse.Pratt::new((cur, _p) => {
      let (name, _) = cur.expect_ident()
      name
    })
    .postfix("?", 10, (e, _) => "(post \{e})")
    .infix_custom(
      cur => if cur.eat_punct("?") && cur.eat_punct("?") {
        Some((50, 51))
      } else {
        None
      },
      (lhs, cur, pratt, r_bp) => {
        let _ = cur.expect_punct("?")
        let _ = cur.expect_punct("?")
        let rhs = pratt.parse_bp(cur, r_bp)
        "(coalesce \{lhs} \{rhs})"
      },
    )
  let c6 = @parse.TokenCursor::from_raw("a ?? b")
  assert_eq(p_mixed.parse_bp(c6, 25), "(coalesce a b)")
  c6.expect_eof()
}

///|
test "parse/pratt: operator spans, error diagnostics, no-progress guard, and recursion depth guard" {
  // Verify exact operator spans handed to prefix / infix / postfix callbacks
  let spans : Array[(String, Int, Int)] = []
  let sp_pratt = @parse.Pratt::new((cur, _p) => {
      let (name, _) = cur.expect_ident()
      name
    })
    .prefix("-", 30, (e, sp) => {
      spans.push(("-", sp.start, sp.end))
      "(-\{e})"
    })
    .infix_left("+", 10, (l, r, sp) => {
      spans.push(("+", sp.start, sp.end))
      "(\{l}+\{r})"
    })
    .postfix("?", 40, (e, sp) => {
      spans.push(("?", sp.start, sp.end))
      "(\{e}?)"
    })
  let sc = @parse.TokenCursor::from_raw("-a? + b")
  assert_eq(sp_pratt.parse(sc), "((-(a?))+b)")
  assert_eq(spans, [("?", 2, 3), ("-", 0, 1), ("+", 4, 5)])

  let p = build_sexpr_pratt()

  // Missing RHS after '+' reports span anchored at '+'
  let bad = @parse.TokenCursor::from_raw("1 +")
  let mut err_diag : @elab.Diag? = None
  try {
    let _ = p.parse(bad)
  } catch {
    @elab.ElabFail::Failed(d) => err_diag = Some(d)
    _ => ()
  }
  match err_diag {
    Some(d) => {
      assert_true(d.message.contains("expected primary"))
      assert_eq(d.span.start, 2)
      assert_eq(d.span.end, 3)
    }
    None => fail("expected ElabFail for '1 +'")
  }

  // Custom postfix handler that makes no progress raises ElabFail instead of looping
  let stuck_p = build_sexpr_pratt().postfix_custom(
    cur => match cur.peek() {
      Some(Token(kind=Punct, text="@", ..)) => Some(200)
      _ => None
    },
    (lhs, _cur, _pratt) => lhs,
  )
  let stuck_cur = @parse.TokenCursor::from_raw("a@")
  let mut hit_stuck = false
  try {
    let _ = stuck_p.parse(stuck_cur)
  } catch {
    @elab.ElabFail::Failed(d) =>
      if d.message.contains("no progress") {
        hit_stuck = true
      }
    _ => ()
  }
  assert_true(hit_stuck)

  // Custom infix handler that rewinds the cursor also triggers the no-progress guard
  let rewind_p = build_sexpr_pratt().infix_custom(
    cur => match cur.peek() {
      Some(Token(kind=Punct, text="@", ..)) => Some((200, 201))
      _ => None
    },
    (lhs, cur, _pratt, _r_bp) => {
      cur.restore(0)
      lhs
    },
  )
  let rewind_cur = @parse.TokenCursor::from_raw("a@b")
  let mut hit_rewind = false
  try {
    let _ = rewind_p.parse(rewind_cur)
  } catch {
    @elab.ElabFail::Failed(d) =>
      if d.message.contains("no progress") {
        hit_rewind = true
      }
    _ => ()
  }
  assert_true(hit_rewind)

  // Flat left-associative chain of 300 additions must NOT hit depth limit
  let flat_sb = StringBuilder()
  flat_sb.write_string("1")
  for _ in 0..<300 {
    flat_sb.write_string(" + 1")
  }
  let flat_cur = @parse.TokenCursor::from_raw(flat_sb.to_string())
  let flat_res = p.parse(flat_cur)
  assert_true(flat_res.has_prefix("(+"))
  flat_cur.expect_eof()

  // Deeply nested parentheses (300 levels) must trigger depth guard cleanly
  let nested_sb = StringBuilder()
  for _ in 0..<300 {
    nested_sb.write_string("(")
  }
  nested_sb.write_string("1")
  for _ in 0..<300 {
    nested_sb.write_string(")")
  }
  let nested_cur = @parse.TokenCursor::from_raw(nested_sb.to_string())
  let mut hit_depth = false
  try {
    let _ = p.parse(nested_cur)
  } catch {
    @elab.ElabFail::Failed(d) =>
      if d.message.contains("depth limit") {
        hit_depth = true
      }
    _ => ()
  }
  assert_true(hit_depth)

  // Deeply nested prefix chain (300 '-') must also trigger depth guard cleanly
  let prefix_sb = StringBuilder()
  for _ in 0..<300 {
    prefix_sb.write_string("- ")
  }
  prefix_sb.write_string("1")
  let prefix_cur = @parse.TokenCursor::from_raw(prefix_sb.to_string())
  let mut hit_prefix_depth = false
  try {
    let _ = p.parse(prefix_cur)
  } catch {
    @elab.ElabFail::Failed(d) =>
      if d.message.contains("depth limit") {
        hit_prefix_depth = true
      }
    _ => ()
  }
  assert_true(hit_prefix_depth)

  // Deeply nested right-associative chain (300 '^') must also trigger depth guard cleanly
  let right_sb = StringBuilder()
  right_sb.write_string("2")
  for _ in 0..<300 {
    right_sb.write_string(" ^ 2")
  }
  let right_cur = @parse.TokenCursor::from_raw(right_sb.to_string())
  let mut hit_right_depth = false
  try {
    let _ = p.parse(right_cur)
  } catch {
    @elab.ElabFail::Failed(d) =>
      if d.message.contains("depth limit") {
        hit_right_depth = true
      }
    _ => ()
  }
  assert_true(hit_right_depth)
}
