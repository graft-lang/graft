///|
/// Lexical category of a leaf token inside a `TokenTree`.
#derive(Eq, Debug)
pub(all) enum TokenKind {
  Ident
  UpperIdent
  Keyword
  IntLit
  FloatLit
  StringLit
  CharLit
  BytesLit
  Punct
  DocComment
  Other
}

///|
pub extend TokenKind with Eq::{equal, not_equal}

///|
pub extend TokenKind with Debug::{to_repr}

///|
/// Delimiter pair kind for a balanced `TokenTree::Group`.
#derive(Eq, Debug)
pub(all) enum DelimKind {
  Paren
  Bracket
  Brace
}

///|
pub extend DelimKind with Eq::{equal, not_equal}

///|
pub extend DelimKind with Debug::{to_repr}

///|
/// Structured token tree node handed to elaborators.
#derive(Eq, Debug)
pub(all) enum TokenTree {
  Token(kind~ : TokenKind, text~ : String, scope~ : ScopeId, span~ : Span)
  Group(delim~ : DelimKind, inner~ : Array[TokenTree], span~ : Span)
}

///|
pub extend TokenTree with Eq::{equal, not_equal}

///|
pub extend TokenTree with Debug::{to_repr}

///|
/// Returns the source span covering this token tree node.
pub fn TokenTree::span(self : TokenTree) -> Span {
  match self {
    Token(span~, ..) | Group(span~, ..) => span
  }
}

///|
fn delim_open_str(delim : DelimKind) -> String {
  match delim {
    Paren => "("
    Bracket => "["
    Brace => "{"
  }
}

///|
fn delim_close_str(delim : DelimKind) -> String {
  match delim {
    Paren => ")"
    Bracket => "]"
    Brace => "}"
  }
}

///|
fn is_word_like_kind(kind : TokenKind) -> Bool {
  match kind {
    Ident | UpperIdent | Keyword | IntLit | FloatLit => true
    _ => false
  }
}

///|
fn punct_could_glue(prev : String, next : String) -> Bool {
  if prev.is_empty() || next.is_empty() {
    return false
  }
  let p = prev.code_unit_at(prev.length() - 1).to_int()
  let n = next.code_unit_at(0).to_int()
  if scan_two_char_punct(p, n) {
    return true
  }
  if prev == ">=" && next.has_prefix("..") {
    return true
  }
  match (p, n) {
    (0x2d, 0x2d)
    | (0x2f, 0x2f)
    | (0x2f, 0x2a)
    | (0x2a, 0x2f)
    | (0x23, 0x7c)
    | (0x24, 0x24)
    | (0x24, 0x7c)
    | (0x24, 0x22)
    | (0x3e, 0x2e)
    | (0x2e, 0x3c)
    | (0x2e, 0x3d) => true
    _ => false
  }
}

///|
fn is_line_terminated_tok(tok : (TokenKind, String)) -> Bool {
  match tok {
    (DocComment, _) => true
    (StringLit, pt) => pt.has_prefix("#|") || pt.has_prefix("$|")
    _ => false
  }
}

///|
fn write_token_trees(buf : StringBuilder, trees : Array[TokenTree]) -> Unit {
  let mut prev_tok : (TokenKind, String)? = None
  for i, tree in trees {
    match tree {
      Token(kind~, text~, ..) => {
        if i > 0 {
          match prev_tok {
            Some(prev) if is_line_terminated_tok(prev) => buf.write_char('\n')
            Some((pk, pt)) => {
              let need_space = if is_word_like_kind(pk) &&
                is_word_like_kind(kind) {
                true
              } else if (pk is Ident || pk is UpperIdent || pk is Keyword) &&
                (kind is StringLit || kind is CharLit || kind is BytesLit) {
                true
              } else if pk is Punct &&
                kind is Punct &&
                punct_could_glue(pt, text) {
                true
              } else {
                false
              }
              if need_space {
                buf.write_char(' ')
              }
            }
            None => ()
          }
        }
        buf.write_string(text)
        prev_tok = Some((kind, text))
      }
      Group(delim~, inner~, ..) => {
        if i > 0 {
          if prev_tok is Some(prev) && is_line_terminated_tok(prev) {
            buf.write_char('\n')
          }
        }
        buf.write_string(delim_open_str(delim))
        write_token_trees(buf, inner)
        if !inner.is_empty() &&
          inner[inner.length() - 1] is Token(kind~, text~, ..) &&
          is_line_terminated_tok((kind, text)) {
          buf.write_char('\n')
        }
        buf.write_string(delim_close_str(delim))
        prev_tok = None
      }
    }
  }
}

///|
/// Renders a token tree node back into compact source text.
pub fn TokenTree::to_source(self : TokenTree) -> String {
  let buf = StringBuilder()
  write_token_trees(buf, [self])
  buf.to_string()
}

///|
/// Classifies the syntactic role of a `Syntax` fragment.
#derive(Eq, Debug)
pub(all) enum SyntaxKind {
  AttrArgs
  Expr
  Type
  Pattern
  Block
  Decl
  TokenList
  Raw
}

///|
pub extend SyntaxKind with Eq::{equal, not_equal}

///|
pub extend SyntaxKind with Debug::{to_repr}

///|
/// Structured syntax fragment carrying balanced token trees, exact raw source,
/// provenance span, hygiene scope, and immutable host CST node handle.
#derive(Eq, Debug)
pub(all) struct Syntax {
  kind : SyntaxKind
  tokens : Array[TokenTree]
  raw : String
  span : Span
  scope : ScopeId
  host_node : Int
}

///|
pub extend Syntax with Eq::{equal, not_equal}

///|
pub extend Syntax with Debug::{to_repr}

///|
/// Returns the empty sentinel `Syntax`.
pub fn Syntax::empty() -> Syntax {
  {
    kind: Raw,
    tokens: [],
    raw: "",
    span: Span::empty(),
    scope: ScopeId::root(),
    host_node: -1,
  }
}

///|
fn is_ws_cu(cu : Int) -> Bool {
  cu == 0x20 || cu == 0x09 || cu == 0x0a || cu == 0x0d
}

///|
fn is_ascii_alpha(cu : Int) -> Bool {
  (cu >= 0x41 && cu <= 0x5a) || (cu >= 0x61 && cu <= 0x7a)
}

///|
fn is_ascii_digit(cu : Int) -> Bool {
  cu >= 0x30 && cu <= 0x39
}

///|
fn is_ident_start_cu(cu : Int) -> Bool {
  is_ascii_alpha(cu) || cu == 0x5f
}

///|
fn is_ident_part_cu(cu : Int) -> Bool {
  is_ascii_alpha(cu) || is_ascii_digit(cu) || cu == 0x5f
}

///|
fn is_moonbit_keyword(s : String) -> Bool {
  match s {
    "as"
    | "abstract"
    | "alias"
    | "all"
    | "and"
    | "assert"
    | "async"
    | "await"
    | "break"
    | "catch"
    | "const"
    | "continue"
    | "declare"
    | "defer"
    | "derive"
    | "do"
    | "dyn"
    | "else"
    | "enum"
    | "enumview"
    | "errdefer"
    | "extenum"
    | "extend"
    | "extern"
    | "false"
    | "final"
    | "fn"
    | "for"
    | "given"
    | "guard"
    | "if"
    | "impl"
    | "import"
    | "in"
    | "init"
    | "interface"
    | "is"
    | "let"
    | "letrec"
    | "lexmatch"
    | "lexscan"
    | "local"
    | "loop"
    | "macro"
    | "main"
    | "match"
    | "member"
    | "method"
    | "module"
    | "move"
    | "mut"
    | "namespace"
    | "new"
    | "nobreak"
    | "nocancel"
    | "noraise"
    | "open"
    | "override"
    | "package"
    | "priv"
    | "proof_assert"
    | "proof_let"
    | "pub"
    | "raise"
    | "readonly"
    | "ref"
    | "return"
    | "self"
    | "Self"
    | "static"
    | "struct"
    | "suberror"
    | "super"
    | "test"
    | "throw"
    | "trait"
    | "true"
    | "try"
    | "type"
    | "typeof"
    | "unsafe"
    | "use"
    | "using"
    | "var"
    | "virtual"
    | "where"
    | "while"
    | "with"
    | "yield" => true
    _ => false
  }
}

///|
priv enum QuoteScanFrame {
  InQuote(Int, Bool)
  InInterpBrace(Int)
}

///|
fn scan_quoted(
  raw : String,
  start : Int,
  quote_cu : Int,
  allow_interp~ : Bool,
) -> Int {
  let len = raw.length()
  let mut i = start + 1
  let stack : Array[QuoteScanFrame] = [InQuote(quote_cu, allow_interp)]
  while i < len && !stack.is_empty() {
    let top_idx = stack.length() - 1
    match stack[top_idx] {
      InQuote(qcu, interp) => {
        let cu = raw.code_unit_at(i).to_int()
        if cu == 0x5c && i + 1 < len {
          if interp && qcu == 0x22 && raw.code_unit_at(i + 1).to_int() == 0x7b {
            stack.push(InInterpBrace(1))
            i = i + 2
          } else {
            i = i + 2
          }
        } else if cu == qcu {
          ignore(stack.pop())
          i = i + 1
        } else {
          i = i + 1
        }
      }
      InInterpBrace(depth) => {
        let cu = raw.code_unit_at(i).to_int()
        if cu == 0x62 &&
          i + 1 < len &&
          (raw.code_unit_at(i + 1).to_int() == 0x22 ||
            raw.code_unit_at(i + 1).to_int() == 0x27) &&
          (i == 0 || !is_ident_part_cu(raw.code_unit_at(i - 1).to_int())) {
          let q = raw.code_unit_at(i + 1).to_int()
          stack.push(InQuote(q, false))
          i = i + 2
        } else if cu == 0x22 {
          stack.push(InQuote(0x22, true))
          i = i + 1
        } else if cu == 0x27 {
          stack.push(InQuote(0x27, false))
          i = i + 1
        } else if cu == 0x7b {
          stack[top_idx] = InInterpBrace(depth + 1)
          i = i + 1
        } else if cu == 0x7d {
          if depth == 1 {
            ignore(stack.pop())
          } else {
            stack[top_idx] = InInterpBrace(depth - 1)
          }
          i = i + 1
        } else {
          i = i + 1
        }
      }
    }
  }
  if stack.is_empty() { i } else { len }
}

///|
fn is_hex_digit_cu(cu : Int) -> Bool {
  is_ascii_digit(cu) ||
  (cu >= 0x61 && cu <= 0x66) ||
  (cu >= 0x41 && cu <= 0x46)
}

///|
fn is_oct_digit_cu(cu : Int) -> Bool {
  cu >= 0x30 && cu <= 0x37
}

///|
fn is_bin_digit_cu(cu : Int) -> Bool {
  cu == 0x30 || cu == 0x31
}

///|
fn scan_two_char_punct(c0 : Int, c1 : Int) -> Bool {
  match (c0, c1) {
    (0x3d, 0x3d)
    | (0x21, 0x3d)
    | (0x3c, 0x3d)
    | (0x3e, 0x3d)
    | (0x3d, 0x3e)
    | (0x2d, 0x3e)
    | (0x3a, 0x3a)
    | (0x2e, 0x2e)
    | (0x26, 0x26)
    | (0x7c, 0x7c)
    | (0x3c, 0x3c)
    | (0x3e, 0x3e)
    | (0x7c, 0x3e)
    | (0x3c, 0x7c)
    | (0x2b, 0x3d)
    | (0x2d, 0x3d)
    | (0x2a, 0x3d)
    | (0x2f, 0x3d)
    | (0x25, 0x3d)
    | (0x26, 0x3d)
    | (0x7c, 0x3d)
    | (0x5e, 0x3d) => true
    _ => false
  }
}

///|
fn scan_punct_len(raw : String, i : Int) -> Int {
  let len = raw.length()
  let c0 = raw.code_unit_at(i).to_int()
  if i + 3 < len {
    let c1 = raw.code_unit_at(i + 1).to_int()
    let c2 = raw.code_unit_at(i + 2).to_int()
    let c3 = raw.code_unit_at(i + 3).to_int()
    // `..<=` and `>=..`
    if (c0 == 0x2e && c1 == 0x2e && c2 == 0x3c && c3 == 0x3d) ||
      (c0 == 0x3e && c1 == 0x3d && c2 == 0x2e && c3 == 0x2e) {
      return 4
    }
  }
  if i + 2 < len {
    let c1 = raw.code_unit_at(i + 1).to_int()
    let c2 = raw.code_unit_at(i + 2).to_int()
    // `..<`, `..=`, `>..`, `<<=`, `>>=`
    if (c0 == 0x2e && c1 == 0x2e && (c2 == 0x3c || c2 == 0x3d)) ||
      (c0 == 0x3e && c1 == 0x2e && c2 == 0x2e) ||
      (c0 == 0x3c && c1 == 0x3c && c2 == 0x3d) ||
      (c0 == 0x3e && c1 == 0x3e && c2 == 0x3d) {
      return 3
    }
  }
  if i + 1 < len {
    let c1 = raw.code_unit_at(i + 1).to_int()
    if scan_two_char_punct(c0, c1) {
      return 2
    }
    if c0 >= 0xd800 && c0 <= 0xdbff && c1 >= 0xdc00 && c1 <= 0xdfff {
      return 2
    }
  }
  1
}

///|
fn tokenize_raw_flat(
  raw : String,
  base_span : Span,
  scope : ScopeId,
) -> Array[TokenTree] {
  let out : Array[TokenTree] = []
  let len = raw.length()
  let mut i : Int = 0
  while i < len {
    let cu = raw.code_unit_at(i).to_int()
    if is_ws_cu(cu) {
      i = i + 1
      continue
    }
    if cu == 0x2f && i + 1 < len && raw.code_unit_at(i + 1).to_int() == 0x2f {
      let start = i
      let is_doc = i + 2 < len && raw.code_unit_at(i + 2).to_int() == 0x2f
      while i < len && raw.code_unit_at(i).to_int() != 0x0a {
        i = i + 1
      }
      if is_doc {
        let text = raw.clamped_view(start~, end=i).to_owned()
        out.push(
          Token(
            kind=DocComment,
            text~,
            scope~,
            span=base_span.subspan(start, i),
          ),
        )
      }
      continue
    }
    if (cu == 0x23 || cu == 0x24) &&
      i + 1 < len &&
      raw.code_unit_at(i + 1).to_int() == 0x7c {
      let start = i
      i = i + 2
      while i < len &&
            raw.code_unit_at(i).to_int() != 0x0a &&
            raw.code_unit_at(i).to_int() != 0x0d {
        i = i + 1
      }
      let text = raw.clamped_view(start~, end=i).to_owned()
      out.push(
        Token(kind=StringLit, text~, scope~, span=base_span.subspan(start, i)),
      )
      continue
    }
    if cu == 0x62 &&
      i + 1 < len &&
      (raw.code_unit_at(i + 1).to_int() == 0x22 ||
        raw.code_unit_at(i + 1).to_int() == 0x27) {
      let q = raw.code_unit_at(i + 1).to_int()
      let end = scan_quoted(raw, i + 1, q, allow_interp=false)
      let text = raw.clamped_view(start=i, end~).to_owned()
      out.push(
        Token(kind=BytesLit, text~, scope~, span=base_span.subspan(i, end)),
      )
      i = end
      continue
    }
    if cu == 0x22 {
      let end = scan_quoted(raw, i, 0x22, allow_interp=true)
      let text = raw.clamped_view(start=i, end~).to_owned()
      out.push(
        Token(kind=StringLit, text~, scope~, span=base_span.subspan(i, end)),
      )
      i = end
      continue
    }
    if cu == 0x27 {
      let end = scan_quoted(raw, i, 0x27, allow_interp=false)
      let text = raw.clamped_view(start=i, end~).to_owned()
      out.push(
        Token(kind=CharLit, text~, scope~, span=base_span.subspan(i, end)),
      )
      i = end
      continue
    }
    if is_ascii_digit(cu) {
      let start = i
      let mut is_float = false
      let mut radix = 10
      if cu == 0x30 && i + 1 < len {
        let n = raw.code_unit_at(i + 1).to_int()
        if n == 0x78 || n == 0x58 {
          radix = 16
          i = i + 2
        } else if n == 0x62 || n == 0x42 {
          radix = 2
          i = i + 2
        } else if n == 0x6f || n == 0x4f {
          radix = 8
          i = i + 2
        }
      }
      while i < len {
        let c = raw.code_unit_at(i).to_int()
        let valid_digit = if radix == 16 {
          is_hex_digit_cu(c)
        } else if radix == 8 {
          is_oct_digit_cu(c)
        } else if radix == 2 {
          is_bin_digit_cu(c)
        } else {
          is_ascii_digit(c)
        }
        if valid_digit || c == 0x5f {
          i = i + 1
        } else if radix == 10 &&
          c == 0x2e &&
          !is_float &&
          i + 1 < len &&
          is_ascii_digit(raw.code_unit_at(i + 1).to_int()) {
          is_float = true
          i = i + 1
        } else {
          break
        }
      }
      if radix == 10 && i < len {
        let ec = raw.code_unit_at(i).to_int()
        if ec == 0x65 || ec == 0x45 {
          let mut j = i + 1
          if j < len {
            let sc = raw.code_unit_at(j).to_int()
            if sc == 0x2b || sc == 0x2d {
              j = j + 1
            }
          }
          if j < len && is_ascii_digit(raw.code_unit_at(j).to_int()) {
            is_float = true
            i = j
            while i < len {
              let dc = raw.code_unit_at(i).to_int()
              if is_ascii_digit(dc) || dc == 0x5f {
                i = i + 1
              } else {
                break
              }
            }
          }
        }
      }
      while i < len {
        let c = raw.code_unit_at(i).to_int()
        if is_float {
          if c == 0x46 {
            i = i + 1
          } else {
            break
          }
        } else if c == 0x55 || c == 0x4c || c == 0x4e {
          i = i + 1
        } else {
          break
        }
      }
      let text = raw.clamped_view(start~, end=i).to_owned()
      let kind : TokenKind = if is_float { FloatLit } else { IntLit }
      out.push(Token(kind~, text~, scope~, span=base_span.subspan(start, i)))
      continue
    }
    if is_ident_start_cu(cu) {
      let start = i
      while i < len && is_ident_part_cu(raw.code_unit_at(i).to_int()) {
        i = i + 1
      }
      let text = raw.clamped_view(start~, end=i).to_owned()
      let kind : TokenKind = if is_moonbit_keyword(text) {
        Keyword
      } else if cu >= 0x41 && cu <= 0x5a { UpperIdent } else { Ident }
      out.push(Token(kind~, text~, scope~, span=base_span.subspan(start, i)))
      continue
    }
    let step = scan_punct_len(raw, i)
    let end = i + step
    let text = raw.clamped_view(start=i, end~).to_owned()
    out.push(Token(kind=Punct, text~, scope~, span=base_span.subspan(i, end)))
    i = end
  }
  out
}

///|
fn open_delim_of(text : String) -> DelimKind? {
  match text {
    "(" => Some(Paren)
    "[" => Some(Bracket)
    "{" => Some(Brace)
    _ => None
  }
}

///|
fn close_delim_of(text : String) -> DelimKind? {
  match text {
    ")" => Some(Paren)
    "]" => Some(Bracket)
    "}" => Some(Brace)
    _ => None
  }
}

///|
fn group_flat_tokens(flat : Array[TokenTree]) -> Array[TokenTree] {
  let frames : Array[(DelimKind, Span, TokenTree, Array[TokenTree])] = []
  let mut cur : Array[TokenTree] = []
  for tok in flat {
    match tok {
      Token(kind=Punct, text~, span~, ..) =>
        match open_delim_of(text) {
          Some(delim) => {
            frames.push((delim, span, tok, cur))
            cur = []
          }
          None =>
            match close_delim_of(text) {
              Some(close_d) =>
                if !frames.is_empty() &&
                  frames[frames.length() - 1].0 == close_d {
                  let (delim, open_span, _, parent) = frames.pop().unwrap()
                  let group = Group(
                    delim~,
                    inner=cur,
                    span=open_span.merge(span),
                  )
                  cur = parent
                  cur.push(group)
                } else {
                  cur.push(tok)
                }
              None => cur.push(tok)
            }
        }
      _ => cur.push(tok)
    }
  }
  while !frames.is_empty() {
    let (_, _, open_tok, parent) = frames.pop().unwrap()
    parent.push(open_tok)
    for item in cur {
      parent.push(item)
    }
    cur = parent
  }
  cur
}

///|
fn merge_token_spans(tokens : Array[TokenTree], fallback : Span) -> Span {
  if tokens.is_empty() {
    return fallback
  }
  let mut acc = tokens[0].span()
  for i in 1..<tokens.length() {
    acc = acc.merge(tokens[i].span())
  }
  acc
}

///|
/// Constructs a `Syntax` from raw source text, eagerly tokenizing it into
/// balanced `TokenTree`s so token-tree queries work identically in unit tests
/// and host-elaborated runs. When `span` is omitted (empty) and `raw` is
/// non-empty, `span` defaults to `Span::new(Empty, 0, raw.length())` so it
/// matches the child token spans.
pub fn Syntax::from_raw(
  raw : String,
  kind~ : SyntaxKind = Raw,
  span~ : Span = Span::empty(),
) -> Syntax {
  let eff_span = if span.origin is Empty && span.is_empty() && !raw.is_empty() {
    { origin: Empty, start: 0, end: raw.length(), }
  } else {
    span
  }
  let scope = ScopeId::root()
  let flat = tokenize_raw_flat(raw, eff_span, scope)
  let tokens = group_flat_tokens(flat)
  { kind, tokens, raw, span: eff_span, scope, host_node: -1, }
}

///|
/// Constructs a `Syntax` directly from a balanced token-tree slice.
pub fn Syntax::from_tokens(
  tokens : Array[TokenTree],
  kind~ : SyntaxKind = TokenList,
  scope~ : ScopeId = ScopeId::root(),
) -> Syntax {
  let buf = StringBuilder()
  write_token_trees(buf, tokens)
  let span = merge_token_spans(tokens, Span::empty())
  { kind, tokens, raw: buf.to_string(), span, scope, host_node: -1, }
}

///|
fn effective_tokens(stx : Syntax) -> Array[TokenTree] {
  if !stx.tokens.is_empty() {
    stx.tokens
  } else if !stx.raw.trim().is_empty() {
    group_flat_tokens(tokenize_raw_flat(stx.raw, stx.span, stx.scope))
  } else {
    []
  }
}

///|
fn slice_syntax_from_tokens(
  parent : Syntax,
  chunk : Array[TokenTree],
) -> Syntax {
  let span = merge_token_spans(chunk, Span::empty())
  let raw = if !parent.raw.is_empty() &&
    parent.span.end - parent.span.start == parent.raw.length() &&
    span.origin == parent.span.origin &&
    span.start >= parent.span.start &&
    span.end <= parent.span.end &&
    span.end > span.start {
    let rel_s = span.start - parent.span.start
    let rel_e = span.end - parent.span.start
    parent.raw.clamped_view(start=rel_s, end=rel_e).to_owned()
  } else {
    let buf = StringBuilder()
    write_token_trees(buf, chunk)
    buf.to_string()
  }
  {
    kind: TokenList,
    tokens: chunk,
    raw,
    span,
    scope: parent.scope,
    host_node: -1,
  }
}

///|
/// Splits top-level token trees on every top-level token whose text equals
/// `sep`. Nested delimited groups are never split. Empty segments are omitted.
pub fn Syntax::split_top_level(self : Syntax, sep : String) -> Array[Syntax] {
  let toks = effective_tokens(self)
  let out : Array[Syntax] = []
  let mut cur : Array[TokenTree] = []
  for tok in toks {
    match tok {
      Token(text~, ..) if text == sep =>
        if !cur.is_empty() {
          out.push(slice_syntax_from_tokens(self, cur))
          cur = []
        }
      _ => cur.push(tok)
    }
  }
  if !cur.is_empty() {
    out.push(slice_syntax_from_tokens(self, cur))
  }
  out
}

///|
fn unwrap_paren_tokens(tokens : Array[TokenTree]) -> Array[TokenTree] {
  let mut cur = tokens
  while cur.length() == 1 {
    match cur[0] {
      Group(delim=Paren, inner~, ..) => cur = inner
      _ => break
    }
  }
  cur
}

///|
/// Extracts a bare or package-qualified identifier (`ident` or `@pkg.ident`)
/// from this syntax fragment.
pub fn Syntax::as_ident(self : Syntax) -> Ident? {
  let toks = unwrap_paren_tokens(effective_tokens(self))
  if toks.length() == 1 {
    match toks[0] {
      Token(kind=Ident | UpperIdent, text~, scope~, span~) =>
        return Some({ name: text, pkg: None, scope, span, })
      _ => return None
    }
  }
  if toks.length() == 4 {
    match (toks[0], toks[1], toks[2], toks[3]) {
      (
        Token(kind=Punct, text="@", span=s0, ..),
        Token(kind=Ident | UpperIdent, text=pkg, ..),
        Token(kind=Punct, text=".", ..),
        Token(kind=Ident | UpperIdent, text=name, scope~, span=s3),
      ) => return Some({ name, pkg: Some(pkg), scope, span: s0.merge(s3), })
      _ => ()
    }
  }
  None
}

///|
/// Extracts and unescapes a static string literal (unwrapping any grouping
/// parentheses).
pub fn Syntax::as_str_lit(self : Syntax) -> String? {
  let toks = unwrap_paren_tokens(effective_tokens(self))
  if toks.length() == 1 {
    match toks[0] {
      Token(kind=StringLit, text~, ..) => return unescape_string_lit(text)
      _ => ()
    }
  }
  None
}

///|
/// Extracts a signed 64-bit integer literal (supporting optional leading
/// `+`/`-`, `_` separators, decimal/hex/binary/octal prefixes, and `L`/`U`/`UL`
/// suffixes).
pub fn Syntax::as_int_lit(self : Syntax) -> Int64? {
  let toks = unwrap_paren_tokens(effective_tokens(self))
  if toks.length() == 1 {
    match toks[0] {
      Token(kind=IntLit, text~, ..) => return parse_int64_lit(text)
      _ => return None
    }
  }
  if toks.length() == 2 {
    match (toks[0], toks[1]) {
      (Token(kind=Punct, text="-", ..), Token(kind=IntLit, text~, ..)) =>
        return parse_int64_lit("-\{text}")
      (Token(kind=Punct, text="+", ..), Token(kind=IntLit, text~, ..)) =>
        return parse_int64_lit(text)
      _ => ()
    }
  }
  None
}

///|
/// Extracts a boolean literal (`true` or `false`, unwrapping any grouping
/// parentheses).
pub fn Syntax::as_bool_lit(self : Syntax) -> Bool? {
  let toks = unwrap_paren_tokens(effective_tokens(self))
  if toks.length() == 1 {
    match toks[0] {
      Token(kind=Keyword | Ident, text="true", ..) => return Some(true)
      Token(kind=Keyword | Ident, text="false", ..) => return Some(false)
      _ => ()
    }
  }
  None
}

///|
/// If this syntax fragment consists of a single delimited group matching
/// `delim`, returns its inner token trees.
pub fn Syntax::as_group(self : Syntax, delim : DelimKind) -> Array[TokenTree]? {
  let toks = effective_tokens(self)
  if toks.length() == 1 {
    match toks[0] {
      Group(delim=d, inner~, ..) if d == delim => return Some(inner)
      _ => ()
    }
  }
  None
}

///|
fn hex_nibble_char(v : Int) -> Char {
  let n = v & 0x0f
  if n < 10 {
    (0x30 + n).unsafe_to_char()
  } else {
    (0x61 + (n - 10)).unsafe_to_char()
  }
}

///|
fn hex_digit_val(cu : Int) -> Int? {
  if cu >= 0x30 && cu <= 0x39 {
    Some(cu - 0x30)
  } else if cu >= 0x61 && cu <= 0x66 {
    Some(10 + (cu - 0x61))
  } else if cu >= 0x41 && cu <= 0x46 { Some(10 + (cu - 0x41)) } else { None }
}

///|
/// Escapes `s` as a valid MoonBit double-quoted string literal, iterating
/// Unicode scalar values so non-BMP characters pass through intact.
pub fn escape_string_lit(s : String) -> String {
  let buf = StringBuilder()
  buf.write_char('"')
  for ch in s {
    let cp = ch.to_int()
    match ch {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      '\u{0}' => buf.write_string("\\u{0}")
      _ =>
        if cp < 0x20 || cp == 0x7f {
          buf.write_string("\\x")
          buf.write_char(hex_nibble_char(cp >> 4))
          buf.write_char(hex_nibble_char(cp & 0x0f))
        } else {
          buf.write_char(ch)
        }
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
/// Escapes `ch` as a valid MoonBit character literal.
pub fn escape_char_lit(ch : Char) -> String {
  let cp = ch.to_int()
  match ch {
    '\'' => "'\\''"
    '\\' => "'\\\\'"
    '\n' => "'\\n'"
    '\r' => "'\\r'"
    '\t' => "'\\t'"
    '\u{0}' => "'\\u{0}'"
    _ =>
      if cp < 0x20 || cp == 0x7f {
        let buf = StringBuilder()
        buf.write_string("'\\x")
        buf.write_char(hex_nibble_char(cp >> 4))
        buf.write_char(hex_nibble_char(cp & 0x0f))
        buf.write_char('\'')
        buf.to_string()
      } else {
        "'\{ch}'"
      }
  }
}

///|
/// Appends a single Unicode scalar value (decoding valid UTF-16 surrogate pairs)
/// from `s` starting at UTF-16 offset `i`, returning the next UTF-16 offset.
pub fn write_utf16_scalar(buf : StringBuilder, s : String, i : Int) -> Int {
  let len = s.length()
  let cu = s.code_unit_at(i).to_int()
  if cu >= 0xd800 && cu <= 0xdbff && i + 1 < len {
    let lo = s.code_unit_at(i + 1).to_int()
    if lo >= 0xdc00 && lo <= 0xdfff {
      let cp = 0x10000 + ((cu - 0xd800) << 10) + (lo - 0xdc00)
      buf.write_char(cp.unsafe_to_char())
      return i + 2
    }
  }
  if cu >= 0xd800 && cu <= 0xdfff {
    buf.write_char('\u{FFFD}')
  } else {
    buf.write_char(cu.unsafe_to_char())
  }
  i + 1
}

///|
/// Unescapes a MoonBit double-quoted string literal (`"..."`), handling
/// standard escapes (`\"`, `\'`, `\\`, `\n`, `\r`, `\t`, `\0`, `\xHH`,
/// `\u{...}`) and non-BMP Unicode scalars.
pub fn unescape_string_lit(raw : String) -> String? {
  let s = raw.trim().to_owned()
  let len = s.length()
  if len < 2 ||
    s.code_unit_at(0).to_int() != 0x22 ||
    s.code_unit_at(len - 1).to_int() != 0x22 {
    return None
  }
  let buf = StringBuilder()
  let mut i : Int = 1
  let end = len - 1
  while i < end {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0x22 {
      return None
    }
    if cu == 0x5c {
      if i + 1 >= end {
        return None
      }
      let next = s.code_unit_at(i + 1).to_int()
      match next {
        0x22 => {
          buf.write_char('"')
          i = i + 2
        }
        0x27 => {
          buf.write_char('\'')
          i = i + 2
        }
        0x5c => {
          buf.write_char('\\')
          i = i + 2
        }
        0x62 => {
          buf.write_char('\u{0008}')
          i = i + 2
        }
        0x6e => {
          buf.write_char('\n')
          i = i + 2
        }
        0x72 => {
          buf.write_char('\r')
          i = i + 2
        }
        0x74 => {
          buf.write_char('\t')
          i = i + 2
        }
        0x30 => {
          buf.write_char('\u{0}')
          i = i + 2
        }
        0x78 => {
          if i + 3 >= end {
            return None
          }
          guard hex_digit_val(s.code_unit_at(i + 2).to_int()) is Some(hi) else {
            return None
          }
          guard hex_digit_val(s.code_unit_at(i + 3).to_int()) is Some(lo) else {
            return None
          }
          buf.write_char(((hi << 4) | lo).unsafe_to_char())
          i = i + 4
        }
        0x75 =>
          if i + 2 < end && s.code_unit_at(i + 2).to_int() == 0x7b {
            let mut j = i + 3
            let mut code : Int = 0
            let mut digits : Int = 0
            while j < end && s.code_unit_at(j).to_int() != 0x7d {
              guard hex_digit_val(s.code_unit_at(j).to_int()) is Some(d) else {
                return None
              }
              if digits >= 6 {
                return None
              }
              code = (code << 4) | d
              digits = digits + 1
              j = j + 1
            }
            if j >= end ||
              digits == 0 ||
              code > 0x10ffff ||
              (code >= 0xd800 && code <= 0xdfff) {
              return None
            }
            buf.write_char(code.unsafe_to_char())
            i = j + 1
          } else if i + 5 < end {
            guard hex_digit_val(s.code_unit_at(i + 2).to_int()) is Some(d0) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 3).to_int()) is Some(d1) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 4).to_int()) is Some(d2) else {
              return None
            }
            guard hex_digit_val(s.code_unit_at(i + 5).to_int()) is Some(d3) else {
              return None
            }
            let code = (d0 << 12) | (d1 << 8) | (d2 << 4) | d3
            if code >= 0xd800 && code <= 0xdfff {
              return None
            }
            buf.write_char(code.unsafe_to_char())
            i = i + 6
          } else {
            return None
          }
        _ => return None
      }
    } else {
      i = write_utf16_scalar(buf, s, i)
    }
  }
  Some(buf.to_string())
}

///|
/// Parses a strictly positive base-10 ASCII integer (`>= 1`), rejecting empty
/// strings, signs, non-digits, zero, and 32-bit signed overflow.
pub fn parse_positive_int(raw : String) -> Int? {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return None
  }
  let mut acc : Int = 0
  for i in 0..<s.length() {
    let cu = s.code_unit_at(i).to_int()
    if cu < 0x30 || cu > 0x39 {
      return None
    }
    let d = cu - 0x30
    if acc > (2147483647 - d) / 10 {
      return None
    }
    acc = acc * 10 + d
  }
  if acc <= 0 {
    None
  } else {
    Some(acc)
  }
}

///|
/// Parses a non-negative base-10 ASCII integer (`>= 0`), rejecting empty
/// strings, signs, non-digits, and 32-bit signed overflow.
pub fn parse_non_neg_int(raw : String) -> Int? {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return None
  }
  let mut acc : Int = 0
  for i in 0..<s.length() {
    let cu = s.code_unit_at(i).to_int()
    if cu < 0x30 || cu > 0x39 {
      return None
    }
    let d = cu - 0x30
    if acc > (2147483647 - d) / 10 {
      return None
    }
    acc = acc * 10 + d
  }
  Some(acc)
}

///|
/// Parses a signed 32-bit base-10 ASCII integer (`-2147483648..=2147483647`),
/// supporting an optional leading `+` or `-` and rejecting empty strings,
/// non-digits, and 32-bit signed overflow.
pub fn parse_signed_i32(raw : String) -> Int? {
  let s = raw.trim().to_owned()
  let len = s.length()
  if len == 0 {
    return None
  }
  let mut i : Int = 0
  let mut neg = false
  let first = s.code_unit_at(0).to_int()
  if first == 0x2d {
    neg = true
    i = 1
  } else if first == 0x2b {
    i = 1
  }
  if i >= len {
    return None
  }
  let min_limit = if neg { -2147483648 } else { -2147483647 }
  let mut acc : Int = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    if cu < 0x30 || cu > 0x39 {
      return None
    }
    let d = cu - 0x30
    if acc < (min_limit + d) / 10 {
      return None
    }
    acc = acc * 10 - d
    i = i + 1
  }
  if neg {
    Some(acc)
  } else {
    Some(-acc)
  }
}

///|
/// Parses a signed 64-bit integer literal supporting optional `+`/`-`,
/// `0x`/`0b`/`0o` radix prefixes, `_` digit separators, and `L`/`U`/`UL`
/// suffixes.
pub fn parse_int64_lit(raw : String) -> Int64? {
  let s = raw.trim().to_owned()
  let mut len = s.length()
  if len == 0 {
    return None
  }
  while len > 0 {
    let last = s.code_unit_at(len - 1).to_int()
    if last == 0x4c || last == 0x55 {
      len = len - 1
    } else {
      break
    }
  }
  if len == 0 {
    return None
  }
  let mut i : Int = 0
  let mut neg = false
  let first = s.code_unit_at(0).to_int()
  if first == 0x2d {
    neg = true
    i = 1
  } else if first == 0x2b {
    i = 1
  }
  if i >= len {
    return None
  }
  let mut base : Int64 = 10L
  if i + 1 < len && s.code_unit_at(i).to_int() == 0x30 {
    let pfx = s.code_unit_at(i + 1).to_int()
    if pfx == 0x78 || pfx == 0x58 {
      base = 16L
      i = i + 2
    } else if pfx == 0x62 || pfx == 0x42 {
      base = 2L
      i = i + 2
    } else if pfx == 0x6f || pfx == 0x4f {
      base = 8L
      i = i + 2
    }
  }
  let min_limit : Int64 = if neg {
    -9223372036854775808L
  } else {
    -9223372036854775807L
  }
  let mut acc : Int64 = 0L
  let mut digits = 0
  while i < len {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0x5f {
      i = i + 1
      continue
    }
    let d_opt = hex_digit_val(cu)
    guard d_opt is Some(d_int) && d_int.to_int64() < base else { return None }
    let d = d_int.to_int64()
    if acc < (min_limit + d) / base {
      return None
    }
    acc = acc * base - d
    digits = digits + 1
    i = i + 1
  }
  if digits == 0 {
    return None
  }
  if neg {
    Some(acc)
  } else {
    Some(-acc)
  }
}

///|
/// Parses an exact MoonBit boolean literal (`"true"` or `"false"`, trimmed).
pub fn parse_bool_lit(raw : String) -> Bool? {
  match raw.trim().to_owned() {
    "true" => Some(true)
    "false" => Some(false)
    _ => None
  }
}

///|
/// Sanitizes arbitrary Unicode text into a valid MoonBit identifier, replacing
/// non-identifier characters with `_`, prefixing leading digits with `_`, and
/// escaping reserved keywords with a trailing `_`.
pub fn sanitize_ident(raw : String) -> String {
  let trimmed = raw.trim().to_owned()
  if trimmed.is_empty() {
    return "_"
  }
  let buf = StringBuilder()
  let mut first = true
  for ch in trimmed {
    let cp = ch.to_int()
    let is_alpha = (cp >= 0x61 && cp <= 0x7a) || (cp >= 0x41 && cp <= 0x5a)
    let is_digit = cp >= 0x30 && cp <= 0x39
    if first && is_digit {
      buf.write_char('_')
    }
    first = false
    if is_alpha || is_digit || cp == 0x5f {
      buf.write_char(ch)
    } else {
      buf.write_char('_')
    }
  }
  let res = buf.to_string()
  if res.is_empty() {
    "_"
  } else if is_moonbit_keyword(res) { "\{res}_" } else { res }
}

///|
fn push_trimmed_slice(
  out : Array[String],
  raw : String,
  start : Int,
  end : Int,
) -> Unit {
  let piece = raw.clamped_view(start~, end~).to_owned().trim().to_owned()
  if !piece.is_empty() {
    out.push(piece)
  }
}

///|
/// Splits a comma-separated argument string at top-level commas only,
/// respecting nested `(...)`, `[...]`, `{...}`, string literals `"..."`, and
/// character literals `'...'`. Empty segments are omitted.
pub fn split_csv_args(raw : String) -> Array[String] {
  let out : Array[String] = []
  let len = raw.length()
  let mut start : Int = 0
  let mut paren : Int = 0
  let mut bracket : Int = 0
  let mut brace : Int = 0
  let mut i : Int = 0
  while i < len {
    let cu = raw.code_unit_at(i).to_int()
    if cu == 0x62 &&
      i + 1 < len &&
      (raw.code_unit_at(i + 1).to_int() == 0x22 ||
        raw.code_unit_at(i + 1).to_int() == 0x27) &&
      (i == 0 || !is_ident_part_cu(raw.code_unit_at(i - 1).to_int())) {
      let q = raw.code_unit_at(i + 1).to_int()
      i = scan_quoted(raw, i + 1, q, allow_interp=false)
      continue
    }
    if cu == 0x22 {
      i = scan_quoted(raw, i, 0x22, allow_interp=true)
      continue
    }
    if cu == 0x27 {
      i = scan_quoted(raw, i, 0x27, allow_interp=false)
      continue
    }
    if cu == 0x28 {
      paren = paren + 1
    } else if cu == 0x29 {
      if paren > 0 {
        paren = paren - 1
      }
    } else if cu == 0x5b {
      bracket = bracket + 1
    } else if cu == 0x5d {
      if bracket > 0 {
        bracket = bracket - 1
      }
    } else if cu == 0x7b {
      brace = brace + 1
    } else if cu == 0x7d {
      if brace > 0 {
        brace = brace - 1
      }
    } else if cu == 0x2c && paren == 0 && bracket == 0 && brace == 0 {
      push_trimmed_slice(out, raw, start, i)
      start = i + 1
    }
    i = i + 1
  }
  push_trimmed_slice(out, raw, start, len)
  out
}
