///|
/// Structured cursor over a balanced `Array[@elab.TokenTree]` for building
/// macro argument and mini-DSL parsers with backtracking and span-anchored
/// error reporting.
pub struct TokenCursor {
  tokens : Array[@elab.TokenTree]
  mut pos : Int
  fallback_span : @elab.Span
}

///|
/// Creates a `TokenCursor` over `tokens`, using `span` as fallback when the
/// cursor is at EOF.
pub fn TokenCursor::new(
  tokens : Array[@elab.TokenTree],
  span~ : @elab.Span = @elab.Span::empty(),
) -> TokenCursor {
  { tokens, pos: 0, fallback_span: span }
}

///|
/// Creates a `TokenCursor` from a `Syntax` fragment (re-tokenizing `stx.raw`
/// if `stx.tokens` is empty).
pub fn TokenCursor::from_syntax(stx : @elab.Syntax) -> TokenCursor {
  let toks = if !stx.tokens.is_empty() {
    stx.tokens
  } else if !stx.raw.trim().is_empty() {
    @elab.Syntax::from_raw(stx.raw, kind=stx.kind, span=stx.span).tokens
  } else {
    []
  }
  { tokens: toks, pos: 0, fallback_span: stx.span }
}

///|
/// Tokenizes `raw` and creates a `TokenCursor` over the resulting token trees.
pub fn TokenCursor::from_raw(
  raw : String,
  span~ : @elab.Span = @elab.Span::empty(),
) -> TokenCursor {
  TokenCursor::from_syntax(@elab.Syntax::from_raw(raw, span~))
}

///|
/// Returns `true` when all tokens have been consumed.
pub fn TokenCursor::is_eof(self : TokenCursor) -> Bool {
  self.pos >= self.tokens.length()
}

///|
/// Returns the number of unconsumed top-level token tree nodes.
pub fn TokenCursor::remaining(self : TokenCursor) -> Int {
  let rem = self.tokens.length() - self.pos
  if rem < 0 { 0 } else { rem }
}

///|
/// Returns the current 0-based token index.
pub fn TokenCursor::pos(self : TokenCursor) -> Int {
  self.pos
}

///|
/// Saves the current cursor position for speculative parsing / backtracking.
pub fn TokenCursor::save(self : TokenCursor) -> Int {
  self.pos
}

///|
/// Restores the cursor to a position previously returned by `save()`.
pub fn TokenCursor::restore(self : TokenCursor, mark : Int) -> Unit {
  if mark < 0 {
    self.pos = 0
  } else if mark > self.tokens.length() {
    self.pos = self.tokens.length()
  } else {
    self.pos = mark
  }
}

///|
/// Peeks at the next token tree without advancing the cursor.
pub fn TokenCursor::peek(self : TokenCursor) -> @elab.TokenTree? {
  if self.pos < self.tokens.length() {
    Some(self.tokens[self.pos])
  } else {
    None
  }
}

///|
/// Peeks `offset` tokens ahead of the current position without advancing.
pub fn TokenCursor::peek_at(
  self : TokenCursor,
  offset : Int,
) -> @elab.TokenTree? {
  let idx = self.pos + offset
  if idx >= 0 && idx < self.tokens.length() {
    Some(self.tokens[idx])
  } else {
    None
  }
}

///|
/// Consumes and returns the next token tree, or `None` at EOF.
pub fn TokenCursor::next(self : TokenCursor) -> @elab.TokenTree? {
  if self.pos < self.tokens.length() {
    let tok = self.tokens[self.pos]
    self.pos = self.pos + 1
    Some(tok)
  } else {
    None
  }
}

///|
/// Returns the span of the next token, or the cursor's fallback span at EOF.
pub fn TokenCursor::span(self : TokenCursor) -> @elab.Span {
  match self.peek() {
    Some(tok) => tok.span()
    None =>
      if !self.tokens.is_empty() {
        self.tokens[self.tokens.length() - 1].span()
      } else {
        self.fallback_span
      }
  }
}

///|
/// Returns a copy of all unconsumed top-level token trees without advancing.
pub fn TokenCursor::rest_tokens(self : TokenCursor) -> Array[@elab.TokenTree] {
  let out : Array[@elab.TokenTree] = []
  for i in self.pos..<self.tokens.length() {
    out.push(self.tokens[i])
  }
  out
}

///|
/// Returns all unconsumed tokens packed into a `@elab.Syntax` fragment without
/// advancing.
pub fn TokenCursor::rest_syntax(self : TokenCursor) -> @elab.Syntax {
  @elab.Syntax::from_tokens(self.rest_tokens())
}

///|
fn describe_token(tok : @elab.TokenTree?) -> String {
  match tok {
    None => "end of input"
    Some(Token(text~, ..)) => "'\{text}'"
    Some(Group(delim=Paren, ..)) => "'(...)'"
    Some(Group(delim=Bracket, ..)) => "'[...]'"
    Some(Group(delim=Brace, ..)) => "'{...}'"
  }
}

///|
fn delim_name(delim : @elab.DelimKind) -> String {
  match delim {
    Paren => "'(...)'"
    Bracket => "'[...]'"
    Brace => "'{...}'"
  }
}

///|
/// Asserts that no unconsumed tokens remain, raising `@elab.ElabFail::Failed`
/// anchored at the first unexpected token otherwise.
pub fn TokenCursor::expect_eof(
  self : TokenCursor,
) -> Unit raise @elab.ElabFail {
  match self.peek() {
    None => ()
    Some(tok) =>
      raise @elab.ElabFail::error(
        "unexpected token \{describe_token(Some(tok))}, expected end of input",
        span=tok.span(),
      )
  }
}

///|
/// Expects an identifier (`Ident` or `UpperIdent`), returning `(name, span)`.
pub fn TokenCursor::expect_ident(
  self : TokenCursor,
) -> (String, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=Ident | UpperIdent, text~, span~, ..)) => {
      self.pos = self.pos + 1
      (text, span)
    }
    other =>
      raise @elab.ElabFail::error(
        "expected identifier, got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Expects a lowercase identifier (`TokenKind::Ident`), returning `(name, span)`.
pub fn TokenCursor::expect_lower_ident(
  self : TokenCursor,
) -> (String, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=Ident, text~, span~, ..)) => {
      self.pos = self.pos + 1
      (text, span)
    }
    other =>
      raise @elab.ElabFail::error(
        "expected lowercase identifier, got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Expects an uppercase identifier (`TokenKind::UpperIdent`), returning
/// `(name, span)`.
pub fn TokenCursor::expect_upper_ident(
  self : TokenCursor,
) -> (String, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=UpperIdent, text~, span~, ..)) => {
      self.pos = self.pos + 1
      (text, span)
    }
    other =>
      raise @elab.ElabFail::error(
        "expected uppercase identifier, got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Expects exact keyword `kw` (matching `Keyword`, `Ident`, or `UpperIdent`),
/// returning its span.
pub fn TokenCursor::expect_keyword(
  self : TokenCursor,
  kw : String,
) -> @elab.Span raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=Keyword | Ident | UpperIdent, text~, span~, ..)) if text == kw => {
      self.pos = self.pos + 1
      span
    }
    other =>
      raise @elab.ElabFail::error(
        "expected keyword '\{kw}', got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Consumes keyword `kw` (matching `Keyword`, `Ident`, or `UpperIdent`) if
/// present at the cursor and returns `true`, else returns `false` without
/// advancing.
pub fn TokenCursor::eat_keyword(self : TokenCursor, kw : String) -> Bool {
  match self.peek() {
    Some(Token(kind=Keyword | Ident | UpperIdent, text~, ..)) if text == kw => {
      self.pos = self.pos + 1
      true
    }
    _ => false
  }
}

///|
/// Expects exact punctuation token `text`, returning its span.
pub fn TokenCursor::expect_punct(
  self : TokenCursor,
  text : String,
) -> @elab.Span raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=Punct, text=t, span~, ..)) if t == text => {
      self.pos = self.pos + 1
      span
    }
    other =>
      raise @elab.ElabFail::error(
        "expected '\{text}', got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Consumes punctuation token `text` if present at the cursor and returns
/// `true`, else returns `false` without advancing.
pub fn TokenCursor::eat_punct(self : TokenCursor, text : String) -> Bool {
  match self.peek() {
    Some(Token(kind=Punct, text=t, ..)) if t == text => {
      self.pos = self.pos + 1
      true
    }
    _ => false
  }
}

///|
/// Expects a double-quoted string literal, returning `(unescaped_value, span)`.
pub fn TokenCursor::expect_string(
  self : TokenCursor,
) -> (String, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=StringLit, text~, span~, ..)) =>
      match @elab.unescape_string_lit(text) {
        Some(decoded) => {
          self.pos = self.pos + 1
          (decoded, span)
        }
        None =>
          raise @elab.ElabFail::error(
            "invalid string literal \{text}",
            span~,
          )
      }
    other =>
      raise @elab.ElabFail::error(
        "expected string literal, got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Expects a signed 64-bit integer literal (optionally prefixed with `+` or
/// `-`), returning `(value, span)`.
pub fn TokenCursor::expect_int(
  self : TokenCursor,
) -> (Int64, @elab.Span) raise @elab.ElabFail {
  let mark = self.save()
  let mut sign_prefix = ""
  let mut start_span : @elab.Span? = None
  match self.peek() {
    Some(Token(kind=Punct, text="-", span~, ..)) => {
      sign_prefix = "-"
      start_span = Some(span)
      self.pos = self.pos + 1
    }
    Some(Token(kind=Punct, text="+", span~, ..)) => {
      start_span = Some(span)
      self.pos = self.pos + 1
    }
    _ => ()
  }
  match self.peek() {
    Some(Token(kind=IntLit, text~, span~, ..)) => {
      let full_text = sign_prefix + text
      let full_span = match start_span {
        Some(s) => s.merge(span)
        None => span
      }
      match @elab.parse_int64_lit(full_text) {
        Some(v) => {
          self.pos = self.pos + 1
          (v, full_span)
        }
        None => {
          self.restore(mark)
          raise @elab.ElabFail::error(
            "invalid integer literal '\{full_text}'",
            span=full_span,
          )
        }
      }
    }
    other => {
      let err_span = self.span()
      self.restore(mark)
      raise @elab.ElabFail::error(
        "expected integer literal, got \{describe_token(other)}",
        span=err_span,
      )
    }
  }
}

///|
/// Expects a boolean literal (`true` or `false`), returning `(value, span)`.
pub fn TokenCursor::expect_bool(
  self : TokenCursor,
) -> (Bool, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Token(kind=Keyword | Ident, text="true", span~, ..)) => {
      self.pos = self.pos + 1
      (true, span)
    }
    Some(Token(kind=Keyword | Ident, text="false", span~, ..)) => {
      self.pos = self.pos + 1
      (false, span)
    }
    other =>
      raise @elab.ElabFail::error(
        "expected boolean literal ('true' or 'false'), got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Expects a delimited token group (`(...)`, `[...]`, or `{...}`), returning a
/// fresh `TokenCursor` over its inner tokens together with the group's span.
pub fn TokenCursor::expect_group(
  self : TokenCursor,
  delim : @elab.DelimKind,
) -> (TokenCursor, @elab.Span) raise @elab.ElabFail {
  match self.peek() {
    Some(Group(delim=d, inner~, span~)) if d == delim => {
      self.pos = self.pos + 1
      (TokenCursor::new(inner, span~), span)
    }
    other =>
      raise @elab.ElabFail::error(
        "expected \{delim_name(delim)}, got \{describe_token(other)}",
        span=self.span(),
      )
  }
}

///|
/// Parses zero or more items separated by punctuation `sep` until EOF (allowing
/// an optional trailing `sep`).
pub fn[T] TokenCursor::parse_separated(
  self : TokenCursor,
  sep : String,
  item : (TokenCursor) -> T raise @elab.ElabFail,
) -> Array[T] raise @elab.ElabFail {
  let out : Array[T] = []
  while !self.is_eof() {
    let before = self.pos
    out.push(item(self))
    if self.is_eof() {
      break
    }
    if !sep.is_empty() {
      let _ = self.expect_punct(sep)
    } else if self.pos <= before {
      raise @elab.ElabFail::error(
        "parser made no progress at \{describe_token(self.peek())}",
        span=self.span(),
      )
    }
  }
  out
}

///|
/// Expects a delimited group matching `delim` and parses its inner tokens as
/// `sep`-separated items (allowing an optional trailing separator).
pub fn[T] TokenCursor::parse_delimited(
  self : TokenCursor,
  delim : @elab.DelimKind,
  sep : String,
  item : (TokenCursor) -> T raise @elab.ElabFail,
) -> Array[T] raise @elab.ElabFail {
  let (inner, _) = self.expect_group(delim)
  inner.parse_separated(sep, item)
}

///|
/// Consumes tokens until top-level punctuation `stop` (which is NOT consumed)
/// or EOF, packing the consumed tokens into a `@elab.Syntax`.
pub fn TokenCursor::parse_until_punct(
  self : TokenCursor,
  stop : String,
) -> @elab.Syntax {
  let chunk : Array[@elab.TokenTree] = []
  while !self.is_eof() {
    match self.peek() {
      Some(Token(kind=Punct, text~, ..)) if text == stop => break
      Some(tok) => {
        chunk.push(tok)
        self.pos = self.pos + 1
      }
      None => break
    }
  }
  @elab.Syntax::from_tokens(chunk)
}

///|
/// Named `key = value` argument parsed by `TokenCursor::parse_kv_args`.
#derive(Eq, Debug)
pub(all) struct KvArg {
  key : String
  key_span : @elab.Span
  value : @elab.Syntax
  span : @elab.Span
}

///|
pub extend KvArg with Eq::{equal, not_equal}

///|
pub extend KvArg with Debug::{to_repr}

///|
/// Single positional or `key = value` argument parsed by
/// `TokenCursor::parse_kv_args`.
#derive(Eq, Debug)
pub(all) enum ParsedArg {
  Pos(@elab.Syntax)
  Kv(KvArg)
}

///|
pub extend ParsedArg with Eq::{equal, not_equal}

///|
pub extend ParsedArg with Debug::{to_repr}

///|
/// Parses a comma-separated list of positional and `key = value` arguments
/// (supporting nested groups `[...]`, `(...)`, `{...}` in values and an
/// optional trailing comma).
pub fn TokenCursor::parse_kv_args(
  self : TokenCursor,
) -> Array[ParsedArg] raise @elab.ElabFail {
  self.parse_separated(",", cur => {
    match (cur.peek_at(0), cur.peek_at(1)) {
      (
        Some(Token(kind=Ident | UpperIdent | Keyword, text=key, span=key_span, ..)),
        Some(Token(kind=Punct, text="=", span=eq_span, ..)),
      ) => {
        cur.pos = cur.pos + 2
        let value = cur.parse_until_punct(",")
        if value.tokens.is_empty() {
          raise @elab.ElabFail::error(
            "missing value after '=' for key '\{key}'",
            span=key_span.merge(eq_span),
          )
        }
        Kv({ key, key_span, value, span: key_span.merge(value.span) })
      }
      (Some(Token(kind=Punct, text="=", span=eq_span, ..)), _) =>
        raise @elab.ElabFail::error("missing key before '='", span=eq_span)
      _ => {
        let stx = cur.parse_until_punct(",")
        if stx.tokens.is_empty() {
          raise @elab.ElabFail::error("empty argument", span=cur.span())
        }
        Pos(stx)
      }
    }
  })
}
