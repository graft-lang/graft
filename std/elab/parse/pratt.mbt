///|
const MAX_PRATT_DEPTH : Int = 256

///|
priv struct PrefixRule[T] {
  op : String
  is_keyword : Bool
  r_bp : Int
  handler : (T, @elab.Span) -> T raise @elab.ElabFail
}

///|
priv struct InfixRule[T] {
  op : String
  is_keyword : Bool
  l_bp : Int
  r_bp : Int
  handler : (T, T, @elab.Span) -> T raise @elab.ElabFail
}

///|
priv struct PostfixRule[T] {
  op : String
  is_keyword : Bool
  l_bp : Int
  handler : (T, @elab.Span) -> T raise @elab.ElabFail
}

///|
priv struct CustomPostfixRule[T] {
  matcher : (TokenCursor) -> Int?
  handler : (T, TokenCursor, Pratt[T]) -> T raise @elab.ElabFail
}

///|
priv struct CustomInfixRule[T] {
  matcher : (TokenCursor) -> (Int, Int)?
  handler : (T, TokenCursor, Pratt[T], Int) -> T raise @elab.ElabFail
}

///|
/// Table-driven Pratt (top-down operator precedence) expression parser over
/// `TokenCursor` with span-anchored `@elab.ElabFail` diagnostics and a
/// built-in recursion depth guard (`MAX_PRATT_DEPTH = 256`).
///
/// All builder methods are immutable and return a new `Pratt[T]` without
/// mutating `self`, avoiding hidden aliasing when deriving sub-grammars.
///
/// ### Unified precedence scale
/// All builder methods, custom matchers (`postfix_custom`, `infix_custom`),
/// and `parse_bp` share a single precedence (`prec` / binding-power) scale:
/// - `infix_left` / `infix_keyword_left`: `(l_bp, r_bp) = (prec, prec + 1)`
/// - `infix_right` / `infix_keyword_right`: `(l_bp, r_bp) = (prec, prec)`
/// - `prefix` / `prefix_keyword`: `r_bp = prec`
/// - `postfix` / `postfix_keyword`: `l_bp = prec`
struct Pratt[T] {
  primary : (TokenCursor, Pratt[T]) -> T raise @elab.ElabFail
  prefixes : Array[PrefixRule[T]]
  infixes : Array[InfixRule[T]]
  postfixes : Array[PostfixRule[T]]
  custom_postfixes : Array[CustomPostfixRule[T]]
  custom_infixes : Array[CustomInfixRule[T]]
  depth : Int
}

///|
/// Creates a new `Pratt[T]` expression parser with the given `primary`
/// (atom/null-denotation) parser.
///
/// The `Pratt[T]` passed to `primary` carries the incremented recursion depth
/// so parenthesized sub-expressions (`pratt.parse(inner)`) are automatically
/// covered by the recursion depth guard.
pub fn[T] Pratt::new(
  primary : (TokenCursor, Pratt[T]) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  {
    primary,
    prefixes: [],
    infixes: [],
    postfixes: [],
    custom_postfixes: [],
    custom_infixes: [],
    depth: 0,
  }
}

///|
fn[T] with_prefix_rule(
  self : Pratt[T],
  rule : PrefixRule[T],
) -> Pratt[T] {
  let prefixes = self.prefixes.copy()
  let mut replaced = false
  for i in 0..<prefixes.length() {
    if prefixes[i].op == rule.op && prefixes[i].is_keyword == rule.is_keyword {
      prefixes[i] = rule
      replaced = true
      break
    }
  }
  if !replaced {
    prefixes.push(rule)
  }
  { ..self, prefixes }
}

///|
fn[T] with_infix_rule(
  self : Pratt[T],
  rule : InfixRule[T],
) -> Pratt[T] {
  let infixes = self.infixes.copy()
  let mut replaced = false
  for i in 0..<infixes.length() {
    if infixes[i].op == rule.op && infixes[i].is_keyword == rule.is_keyword {
      infixes[i] = rule
      replaced = true
      break
    }
  }
  if !replaced {
    infixes.push(rule)
  }
  { ..self, infixes }
}

///|
fn[T] with_postfix_rule(
  self : Pratt[T],
  rule : PostfixRule[T],
) -> Pratt[T] {
  let postfixes = self.postfixes.copy()
  let mut replaced = false
  for i in 0..<postfixes.length() {
    if postfixes[i].op == rule.op && postfixes[i].is_keyword == rule.is_keyword {
      postfixes[i] = rule
      replaced = true
      break
    }
  }
  if !replaced {
    postfixes.push(rule)
  }
  { ..self, postfixes }
}

///|
/// Registers a punctuation prefix unary operator `op` at precedence `prec`
/// (`r_bp = prec`).
pub fn[T] Pratt::prefix(
  self : Pratt[T],
  op : String,
  prec : Int,
  f : (T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_prefix_rule(self, { op, is_keyword: false, r_bp: prec, handler: f })
}

///|
/// Registers a keyword/word prefix unary operator `kw` (matching `Keyword`,
/// `Ident`, or `UpperIdent`, e.g. `not x`) at precedence `prec`
/// (`r_bp = prec`).
pub fn[T] Pratt::prefix_keyword(
  self : Pratt[T],
  kw : String,
  prec : Int,
  f : (T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_prefix_rule(self, { op: kw, is_keyword: true, r_bp: prec, handler: f })
}

///|
/// Registers a left-associative punctuation infix binary operator `op` at
/// precedence `prec` (`l_bp = prec`, `r_bp = prec + 1`).
pub fn[T] Pratt::infix_left(
  self : Pratt[T],
  op : String,
  prec : Int,
  f : (T, T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_infix_rule(self, {
    op,
    is_keyword: false,
    l_bp: prec,
    r_bp: prec + 1,
    handler: f,
  })
}

///|
/// Registers a right-associative punctuation infix binary operator `op` at
/// precedence `prec` (`l_bp = prec`, `r_bp = prec`).
pub fn[T] Pratt::infix_right(
  self : Pratt[T],
  op : String,
  prec : Int,
  f : (T, T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_infix_rule(self, {
    op,
    is_keyword: false,
    l_bp: prec,
    r_bp: prec,
    handler: f,
  })
}

///|
/// Registers a left-associative keyword/word infix binary operator `kw`
/// (matching `Keyword`, `Ident`, or `UpperIdent`, e.g. `a and b`, `a or b`) at
/// precedence `prec` (`l_bp = prec`, `r_bp = prec + 1`).
pub fn[T] Pratt::infix_keyword_left(
  self : Pratt[T],
  kw : String,
  prec : Int,
  f : (T, T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_infix_rule(self, {
    op: kw,
    is_keyword: true,
    l_bp: prec,
    r_bp: prec + 1,
    handler: f,
  })
}

///|
/// Registers a right-associative keyword/word infix binary operator `kw`
/// (matching `Keyword`, `Ident`, or `UpperIdent`) at precedence `prec`
/// (`l_bp = prec`, `r_bp = prec`).
pub fn[T] Pratt::infix_keyword_right(
  self : Pratt[T],
  kw : String,
  prec : Int,
  f : (T, T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_infix_rule(self, {
    op: kw,
    is_keyword: true,
    l_bp: prec,
    r_bp: prec,
    handler: f,
  })
}

///|
/// Registers a punctuation postfix unary operator `op` at precedence `prec`
/// (`l_bp = prec`).
pub fn[T] Pratt::postfix(
  self : Pratt[T],
  op : String,
  prec : Int,
  f : (T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_postfix_rule(self, { op, is_keyword: false, l_bp: prec, handler: f })
}

///|
/// Registers a keyword/word postfix unary operator `kw` (matching `Keyword`,
/// `Ident`, or `UpperIdent`, e.g. `x nullable`) at precedence `prec`
/// (`l_bp = prec`).
pub fn[T] Pratt::postfix_keyword(
  self : Pratt[T],
  kw : String,
  prec : Int,
  f : (T, @elab.Span) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  with_postfix_rule(self, { op: kw, is_keyword: true, l_bp: prec, handler: f })
}

///|
/// Registers a custom postfix operator (such as indexing `a[i]`, calls
/// `f(x, y)`, or field access `a.b`).
///
/// `matcher` inspects the cursor without consuming (the cursor is automatically
/// restored after calling `matcher`) and returns `Some(prec)` on the shared
/// precedence scale if this postfix form applies. When `prec >= min_bp`,
/// `f(lhs, cur, p)` is invoked and must advance `cur`.
pub fn[T] Pratt::postfix_custom(
  self : Pratt[T],
  matcher : (TokenCursor) -> Int?,
  f : (T, TokenCursor, Pratt[T]) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  let custom_postfixes = self.custom_postfixes.copy()
  custom_postfixes.push({ matcher, handler: f })
  { ..self, custom_postfixes }
}

///|
/// Registers a custom infix / mixfix operator (such as ternary `c ? t : e` or
/// multi-token operators).
///
/// `matcher` inspects the cursor without consuming (the cursor is automatically
/// restored after calling `matcher`) and returns `Some((l_bp, r_bp))` on the
/// shared precedence scale (e.g. `(prec, prec + 1)` for left-associative or
/// `(prec, prec)` for right-associative). When `l_bp >= min_bp`,
/// `f(lhs, cur, p, r_bp)` is invoked and must advance `cur`.
pub fn[T] Pratt::infix_custom(
  self : Pratt[T],
  matcher : (TokenCursor) -> (Int, Int)?,
  f : (T, TokenCursor, Pratt[T], Int) -> T raise @elab.ElabFail,
) -> Pratt[T] {
  let custom_infixes = self.custom_infixes.copy()
  custom_infixes.push({ matcher, handler: f })
  { ..self, custom_infixes }
}

///|
fn is_word_token_kind(kind : @elab.TokenKind) -> Bool {
  match kind {
    Keyword | Ident | UpperIdent => true
    _ => false
  }
}

///|
fn[T] Pratt::find_prefix(
  self : Pratt[T],
  tok : @elab.TokenTree?,
) -> (PrefixRule[T], @elab.Span)? {
  match tok {
    Some(Token(kind~, text~, span~, ..)) => {
      let is_punct = kind is Punct
      let is_word = is_word_token_kind(kind)
      if !is_punct && !is_word {
        return None
      }
      for rule in self.prefixes {
        if rule.op == text &&
          ((rule.is_keyword && is_word) || (!rule.is_keyword && is_punct)) {
          return Some((rule, span))
        }
      }
      None
    }
    _ => None
  }
}

///|
fn[T] Pratt::find_postfix(
  self : Pratt[T],
  tok : @elab.TokenTree?,
) -> (PostfixRule[T], @elab.Span)? {
  match tok {
    Some(Token(kind~, text~, span~, ..)) => {
      let is_punct = kind is Punct
      let is_word = is_word_token_kind(kind)
      if !is_punct && !is_word {
        return None
      }
      for rule in self.postfixes {
        if rule.op == text &&
          ((rule.is_keyword && is_word) || (!rule.is_keyword && is_punct)) {
          return Some((rule, span))
        }
      }
      None
    }
    _ => None
  }
}

///|
fn[T] Pratt::find_infix(
  self : Pratt[T],
  tok : @elab.TokenTree?,
) -> (InfixRule[T], @elab.Span)? {
  match tok {
    Some(Token(kind~, text~, span~, ..)) => {
      let is_punct = kind is Punct
      let is_word = is_word_token_kind(kind)
      if !is_punct && !is_word {
        return None
      }
      for rule in self.infixes {
        if rule.op == text &&
          ((rule.is_keyword && is_word) || (!rule.is_keyword && is_punct)) {
          return Some((rule, span))
        }
      }
      None
    }
    _ => None
  }
}

///|
/// Parses a single expression from `cur` starting at minimum binding power `0`.
pub fn[T] Pratt::parse(
  self : Pratt[T],
  cur : TokenCursor,
) -> T raise @elab.ElabFail {
  self.parse_bp(cur, 0)
}

///|
/// Parses a single expression from `cur` whose top-level infix/postfix
/// operators all have left binding power `>= min_bp`.
///
/// Strictly maintains the peek-before-consume invariant: any operator token
/// with `l_bp < min_bp` (or any unrecognized delimiter such as `,`, `;`, `)`)
/// is left unconsumed on `cur`.
pub fn[T] Pratt::parse_bp(
  self : Pratt[T],
  cur : TokenCursor,
  min_bp : Int,
) -> T raise @elab.ElabFail {
  if self.depth >= MAX_PRATT_DEPTH {
    raise @elab.ElabFail::error(
      "expression nesting depth limit (\{MAX_PRATT_DEPTH}) exceeded",
      span=cur.span(),
    )
  }
  let child : Pratt[T] = { ..self, depth: self.depth + 1 }
  let mut lhs : T = match self.find_prefix(cur.peek()) {
    Some((rule, span)) => {
      ignore(cur.next())
      let rhs = child.parse_bp(cur, rule.r_bp)
      (rule.handler)(rhs, span)
    }
    None => (self.primary)(cur, child)
  }
  while true {
    let mut matched = false
    for rule in self.custom_postfixes {
      let mark = cur.save()
      let bp_opt = (rule.matcher)(cur)
      cur.restore(mark)
      match bp_opt {
        Some(l_bp) if l_bp >= min_bp => {
          let before = cur.pos()
          lhs = (rule.handler)(lhs, cur, child)
          if cur.pos() <= before {
            raise @elab.ElabFail::error(
              "custom postfix operator handler made no progress at \{describe_token(cur.peek())}",
              span=cur.span(),
            )
          }
          matched = true
          break
        }
        _ => ()
      }
    }
    if matched {
      continue
    }
    match self.find_postfix(cur.peek()) {
      Some((rule, span)) if rule.l_bp >= min_bp => {
        ignore(cur.next())
        lhs = (rule.handler)(lhs, span)
        continue
      }
      _ => ()
    }
    for rule in self.custom_infixes {
      let mark = cur.save()
      let bp_opt = (rule.matcher)(cur)
      cur.restore(mark)
      match bp_opt {
        Some((l_bp, r_bp)) if l_bp >= min_bp => {
          let before = cur.pos()
          lhs = (rule.handler)(lhs, cur, child, r_bp)
          if cur.pos() <= before {
            raise @elab.ElabFail::error(
              "custom infix operator handler made no progress at \{describe_token(cur.peek())}",
              span=cur.span(),
            )
          }
          matched = true
          break
        }
        _ => ()
      }
    }
    if matched {
      continue
    }
    match self.find_infix(cur.peek()) {
      Some((rule, span)) if rule.l_bp >= min_bp => {
        ignore(cur.next())
        let rhs = child.parse_bp(cur, rule.r_bp)
        lhs = (rule.handler)(lhs, rhs, span)
        continue
      }
      _ => ()
    }
    break
  }
  lhs
}
