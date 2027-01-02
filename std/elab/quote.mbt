///|
/// Typed literal spliced safely into a `Quote` without raw string injection.
#derive(Eq, Debug)
pub(all) enum Lit {
  StrLit(String)
  IntLit(Int)
  Int64Lit(Int64)
  UIntLit(UInt)
  UInt64Lit(UInt64)
  UInt64HexLit(UInt64)
  DoubleLit(Double)
  BoolLit(Bool)
  CharLit(Char)
  ByteLit(Byte)
  BytesLit(Bytes)
}

///|
pub extend Lit with Eq::{equal, not_equal}

///|
pub extend Lit with Debug::{to_repr}

///|
pub fn Lit::str(s : String) -> Lit {
  StrLit(s)
}

///|
pub fn Lit::int(n : Int) -> Lit {
  IntLit(n)
}

///|
pub fn Lit::int64(n : Int64) -> Lit {
  Int64Lit(n)
}

///|
pub fn Lit::uint(n : UInt) -> Lit {
  UIntLit(n)
}

///|
pub fn Lit::uint64(n : UInt64) -> Lit {
  UInt64Lit(n)
}

///|
/// Emits a `UInt64` literal formatted in uppercase hexadecimal (`0x...UL`).
pub fn Lit::u64_hex(n : UInt64) -> Lit {
  UInt64HexLit(n)
}

///|
pub fn Lit::double(d : Double) -> Lit {
  DoubleLit(d)
}

///|
pub fn Lit::bool(b : Bool) -> Lit {
  BoolLit(b)
}

///|
pub fn Lit::char(c : Char) -> Lit {
  CharLit(c)
}

///|
/// Emits a `Byte` literal (`b'\xNN'`).
pub fn Lit::byte(b : Byte) -> Lit {
  ByteLit(b)
}

///|
/// Emits a compact MoonBit `Bytes` literal (`b"..."`) from raw bytes.
pub fn Lit::bytes(bs : Bytes) -> Lit {
  BytesLit(bs)
}

///|
/// Emits a compact MoonBit `Bytes` literal (`b"..."`) from an `Array[Byte]`.
pub fn Lit::bytes_from_array(bs : Array[Byte]) -> Lit {
  BytesLit(Bytes::from_array(bs))
}

///|
fn hex_nibble_lower(n : Int) -> Char {
  let d = n & 0xf
  if d < 10 {
    (0x30 + d).unsafe_to_char()
  } else {
    (0x61 + d - 10).unsafe_to_char()
  }
}

///|
fn hex_nibble_upper(n : Int) -> Char {
  let d = n & 0xf
  if d < 10 {
    (0x30 + d).unsafe_to_char()
  } else {
    (0x41 + d - 10).unsafe_to_char()
  }
}

///|
fn format_byte_lit(b : Byte) -> String {
  let v = b.to_int()
  let buf = StringBuilder()
  buf.write_string("b'\\x")
  buf.write_char(hex_nibble_lower((v >> 4) & 0xf))
  buf.write_char(hex_nibble_lower(v & 0xf))
  buf.write_char('\'')
  buf.to_string()
}

///|
fn format_bytes_lit(bs : Bytes) -> String {
  let buf = StringBuilder()
  buf.write_string("b\"")
  for i in 0..<bs.length() {
    let v = bs[i].to_int()
    match v {
      0x22 => buf.write_string("\\\"")
      0x5c => buf.write_string("\\\\")
      0x0a => buf.write_string("\\n")
      0x0d => buf.write_string("\\r")
      0x09 => buf.write_string("\\t")
      _ if v >= 0x20 && v <= 0x7e => buf.write_char(v.unsafe_to_char())
      _ => {
        buf.write_string("\\x")
        buf.write_char(hex_nibble_lower((v >> 4) & 0xf))
        buf.write_char(hex_nibble_lower(v & 0xf))
      }
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
fn format_u64_hex_lit(n : UInt64) -> String {
  if n == 0UL {
    return "0x0UL"
  }
  let digits : Array[Char] = []
  let mut cur = n
  while cur != 0UL {
    digits.push(hex_nibble_upper((cur & 0xfUL).to_int()))
    cur = cur >> 4
  }
  let buf = StringBuilder()
  buf.write_string("0x")
  let mut i = digits.length() - 1
  while i >= 0 {
    buf.write_char(digits[i])
    i -= 1
  }
  buf.write_string("UL")
  buf.to_string()
}

///|
/// Emits a zero-allocation MoonBit `ReadOnlyArray[Int]` static table literal.
pub fn Lit::readonly_array_int(xs : Array[Int]) -> Quote {
  let buf = StringBuilder()
  buf.write_string("([")
  for i, x in xs {
    if i > 0 {
      buf.write_string(", ")
    }
    buf.write_string(x.to_string())
  }
  buf.write_string("] : ReadOnlyArray[Int])")
  Quote::raw_tokens(buf.to_string())
}

///|
/// Emits a zero-allocation MoonBit `ReadOnlyArray[Int64]` static table literal.
pub fn Lit::readonly_array_int64(xs : Array[Int64]) -> Quote {
  let buf = StringBuilder()
  buf.write_string("([")
  for i, x in xs {
    if i > 0 {
      buf.write_string(", ")
    }
    buf.write_string("\{x}L")
  }
  buf.write_string("] : ReadOnlyArray[Int64])")
  Quote::raw_tokens(buf.to_string())
}

///|
/// Emits a zero-allocation MoonBit `ReadOnlyArray[Byte]` static table literal.
pub fn Lit::readonly_array_byte(xs : Array[Byte]) -> Quote {
  let buf = StringBuilder()
  buf.write_string("([")
  for i, x in xs {
    if i > 0 {
      buf.write_string(", ")
    }
    buf.write_string(format_byte_lit(x))
  }
  buf.write_string("] : ReadOnlyArray[Byte])")
  Quote::raw_tokens(buf.to_string())
}

///|
/// Emits a zero-allocation MoonBit `ReadOnlyArray[String]` static table literal.
pub fn Lit::readonly_array_str(xs : Array[String]) -> Quote {
  let buf = StringBuilder()
  buf.write_string("([")
  for i, x in xs {
    if i > 0 {
      buf.write_string(", ")
    }
    buf.write_string(escape_string_lit(x))
  }
  buf.write_string("] : ReadOnlyArray[String])")
  Quote::raw_tokens(buf.to_string())
}

///|
/// Renders this literal as valid MoonBit source syntax.
pub fn Lit::to_source(self : Lit) -> String {
  match self {
    StrLit(s) => escape_string_lit(s)
    IntLit(n) => n.to_string()
    Int64Lit(n) => "\{n}L"
    UIntLit(n) => "\{n}U"
    UInt64Lit(n) => "\{n}UL"
    UInt64HexLit(n) => format_u64_hex_lit(n)
    DoubleLit(d) =>
      if d != d {
        "(0.0 / 0.0)"
      } else if !d.is_finite() {
        if d > 0.0 {
          "(1.0 / 0.0)"
        } else {
          "(-1.0 / 0.0)"
        }
      } else {
        let s = d.to_string()
        if s.contains(".") || s.contains("e") || s.contains("E") {
          s
        } else {
          "\{s}.0"
        }
      }
    BoolLit(b) => if b { "true" } else { "false" }
    CharLit(c) => escape_char_lit(c)
    ByteLit(b) => format_byte_lit(b)
    BytesLit(bs) => format_bytes_lit(bs)
  }
}

///|
/// Atomic node inside a hygienic `Quote`.
#derive(Eq, Debug)
pub(all) enum QuoteNode {
  Tokens(String)
  Ident(Ident)
  SpliceExpr(ExprId)
  SpliceLocal(LocalId)
  SplicePat(PatId)
  SpliceTy(Ty)
  SpliceSyntax(Syntax)
  Lit(Lit)
  Doc(String)
  ItemSep
  Spanned(origin~ : Span, caps~ : Int, exact~ : Bool, inner~ : Array[QuoteNode])
}

///|
pub extend QuoteNode with Eq::{equal, not_equal}

///|
pub extend QuoteNode with Debug::{to_repr}

///|
/// Hygienic code quotation emitted by `decl_elab`, `body_elab`, and `term_elab`.
#derive(Eq, Debug)
pub(all) struct Quote {
  nodes : Array[QuoteNode]
}

///|
pub extend Quote with Eq::{equal, not_equal}

///|
pub extend Quote with Debug::{to_repr}

///|
/// Returns an empty `Quote`.
pub fn Quote::empty() -> Quote {
  { nodes: [], }
}

///|
/// Returns `true` when this `Quote` contains no nodes.
pub fn Quote::is_empty(self : Quote) -> Bool {
  self.nodes.is_empty()
}

///|
/// Wraps raw source tokens into a `Quote`.
pub fn Quote::raw_tokens(tokens : String) -> Quote {
  if tokens.is_empty() {
    Quote::empty()
  } else {
    { nodes: [Tokens(tokens)], }
  }
}

///|
/// Joins multiple top-level item quotes with `QuoteNode::ItemSep` (`///|`),
/// skipping empty quotes.
pub fn Quote::items(items : Array[Quote]) -> Quote {
  let nodes : Array[QuoteNode] = []
  let mut first = true
  for item in items {
    if item.nodes.is_empty() {
      continue
    }
    if !first {
      nodes.push(ItemSep)
    }
    first = false
    for n in item.nodes {
      nodes.push(n)
    }
  }
  { nodes, }
}

///|
/// Builds a single doc-comment `Quote`.
pub fn Quote::doc(text : String) -> Quote {
  { nodes: [Doc(text)], }
}

///|
/// Attaches source span provenance and IDE capability flags to `inner`.
pub fn Quote::spanned(
  origin : Span,
  inner : Quote,
  caps~ : Int = SPAN_CAP_VERIFY,
  exact~ : Bool = false,
) -> Quote {
  { nodes: [Spanned(origin~, caps~, exact~, inner=inner.nodes)], }
}

///|
/// Concatenates `items` inserting `sep` tokens between adjacent elements.
pub fn Quote::join(items : Array[Quote], sep : String) -> Quote {
  let nodes : Array[QuoteNode] = []
  for i, item in items {
    if i > 0 && !sep.is_empty() {
      nodes.push(Tokens(sep))
    }
    for n in item.nodes {
      nodes.push(n)
    }
  }
  { nodes, }
}

///|
/// Formats an unbounded generic type-parameter bracket list (`[A, B]`), or an
/// empty `Quote` when `tps` is empty (preventing invalid `fn[]` / `impl[]`).
pub fn Quote::type_params(tps : Array[String]) -> Quote {
  if tps.is_empty() {
    return Quote::empty()
  }
  let qb = QuoteBuilder::new()
  qb.push_tokens("[")
  for i, tp in tps {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_ident(Ident::raw(tp))
  }
  qb.push_tokens("]")
  qb.finish()
}

///|
/// Formats a generic type-parameter bracket list with a uniform trait bound
/// (`[A : Bound, B : Bound]`), or an empty `Quote` when `tps` is empty
/// (preventing invalid `impl[]` / `fn[]`). If `bound` is empty, omits `: bound`.
pub fn Quote::type_params_with_bound(
  tps : Array[String],
  bound : Quote,
) -> Quote {
  if tps.is_empty() {
    return Quote::empty()
  }
  if bound.is_empty() {
    return Quote::type_params(tps)
  }
  let qb = QuoteBuilder::new()
  qb.push_tokens("[")
  for i, tp in tps {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_ident(Ident::raw(tp))
    qb.push_tokens(" : ")
    qb.push_quote(bound)
  }
  qb.push_tokens("]")
  qb.finish()
}

///|
fn render_quote_nodes(buf : StringBuilder, nodes : Array[QuoteNode]) -> Unit {
  for node in nodes {
    match node {
      Tokens(s) => buf.write_string(s)
      Ident(id) => buf.write_string(id.to_source())
      SpliceExpr(id) => buf.write_string("<expr#\{id.index}>")
      SpliceLocal(id) => buf.write_string("<local#\{id.raw}:\{id.name}>")
      SplicePat(id) => buf.write_string("<pat#\{id.index}>")
      SpliceTy(ty) => buf.write_string(ty.to_source())
      SpliceSyntax(stx) => buf.write_string(stx.raw)
      Lit(lit) => buf.write_string(lit.to_source())
      Doc(text) => {
        for line in text.split("\n") {
          let line_str = line.to_owned()
          if line_str.is_empty() {
            buf.write_string("///\n")
          } else {
            buf.write_string("/// \{line_str}\n")
          }
        }
      }
      ItemSep => buf.write_string("\n///|\n")
      Spanned(inner~, ..) => render_quote_nodes(buf, inner)
    }
  }
}

///|
/// Renders a deterministic human-readable representation of this `Quote` for
/// inspection and pure unit testing.
pub fn Quote::render_debug(self : Quote) -> String {
  let buf = StringBuilder()
  render_quote_nodes(buf, self.nodes)
  buf.to_string()
}

///|
/// Imperative builder for assembling hygienic `Quote` trees.
struct QuoteBuilder {
  nodes : Array[QuoteNode]
}

///|
/// Creates an empty `QuoteBuilder`.
pub fn QuoteBuilder::new() -> QuoteBuilder {
  { nodes: [], }
}

///|
/// Appends raw MoonBit source tokens (no-op when empty).
pub fn QuoteBuilder::push_tokens(self : QuoteBuilder, tokens : String) -> Unit {
  if !tokens.is_empty() {
    self.nodes.push(Tokens(tokens))
  }
}

///|
/// Appends all nodes from `q`.
pub fn QuoteBuilder::push_quote(self : QuoteBuilder, q : Quote) -> Unit {
  for n in q.nodes {
    self.nodes.push(n)
  }
}

///|
/// Appends a hygienic or package-anchored `Ident`.
pub fn QuoteBuilder::push_ident(self : QuoteBuilder, id : Ident) -> Unit {
  self.nodes.push(Ident(id))
}

///|
/// Appends a package-anchored identifier (`Ident::pkg(pkg, name)`).
pub fn QuoteBuilder::push_pkg_ident(
  self : QuoteBuilder,
  pkg : String,
  name : String,
) -> Unit {
  self.nodes.push(Ident(Ident::pkg(pkg, name)))
}

///|
/// Splices a pre-elaborated affine `ExprId`.
pub fn QuoteBuilder::push_expr(self : QuoteBuilder, id : ExprId) -> Unit {
  self.nodes.push(SpliceExpr(id))
}

///|
/// Splices the affine `ExprId` of an elaborated expression.
pub fn QuoteBuilder::push_elab_expr(
  self : QuoteBuilder,
  expr : ElabExpr,
) -> Unit {
  self.nodes.push(SpliceExpr(expr.id))
}

///|
/// Splices an alpha-equivalent `LocalId` in binder or expression position.
pub fn QuoteBuilder::push_local(self : QuoteBuilder, id : LocalId) -> Unit {
  self.nodes.push(SpliceLocal(id))
}

///|
/// Splices a pre-elaborated `PatId` in pattern position, preserving all
/// original `LocalId` bindings.
pub fn QuoteBuilder::push_pat(self : QuoteBuilder, id : PatId) -> Unit {
  self.nodes.push(SplicePat(id))
}

///|
/// Splices a canonical `Ty`.
pub fn QuoteBuilder::push_ty(self : QuoteBuilder, ty : Ty) -> Unit {
  self.nodes.push(SpliceTy(ty))
}

///|
/// Splices an unelaborated `Syntax` fragment.
pub fn QuoteBuilder::push_syntax(self : QuoteBuilder, stx : Syntax) -> Unit {
  self.nodes.push(SpliceSyntax(stx))
}

///|
/// Splices a typed `Lit`.
pub fn QuoteBuilder::push_lit(self : QuoteBuilder, lit : Lit) -> Unit {
  self.nodes.push(Lit(lit))
}

///|
/// Appends a doc-comment block.
pub fn QuoteBuilder::push_doc(self : QuoteBuilder, doc : String) -> Unit {
  self.nodes.push(Doc(doc))
}

///|
/// Appends a top-level item separator (`///|`).
pub fn QuoteBuilder::push_item_sep(self : QuoteBuilder) -> Unit {
  self.nodes.push(ItemSep)
}

///|
/// Renders a visibility modifier as a `Quote` (`"pub "`, `"pub(all) "`, etc.,
/// or empty for `Default`).
pub fn Quote::vis(vis : Visibility) -> Quote {
  Quote::raw_tokens(vis.to_source())
}

///|
/// Renders a single attribute followed by a newline (`#derive(...)\n` or
/// `#@pkg.attr(...)\n`).
pub fn Quote::attr(attr : AttrView) -> Quote {
  Quote::raw_tokens("\{attr.to_source()}\n")
}

///|
/// Renders a list of attributes, each terminated by a newline. An empty array
/// produces an empty `Quote` with zero blank lines.
pub fn Quote::attrs(attrs : Array[AttrView]) -> Quote {
  if attrs.is_empty() {
    return Quote::empty()
  }
  let qb = QuoteBuilder::new()
  qb.push_attrs(attrs)
  qb.finish()
}

///|
/// Splices an optional `Quote`, emitting an empty `Quote` for `None`.
pub fn Quote::opt(q : Quote?) -> Quote {
  match q {
    Some(inner) => inner
    None => Quote::empty()
  }
}

///|
/// Appends a visibility modifier prefix (`$vis` in `@graft.quote!`).
pub fn QuoteBuilder::push_vis(self : QuoteBuilder, vis : Visibility) -> Unit {
  self.push_tokens(vis.to_source())
}

///|
/// Appends a single attribute line (`$#attr` in `@graft.quote!`).
pub fn QuoteBuilder::push_attr(self : QuoteBuilder, attr : AttrView) -> Unit {
  self.push_tokens("\{attr.to_source()}\n")
}

///|
/// Appends zero or more attribute lines (`$#*attrs` in `@graft.quote!`).
/// An empty array emits no tokens and no blank line.
pub fn QuoteBuilder::push_attrs(
  self : QuoteBuilder,
  attrs : Array[AttrView],
) -> Unit {
  for a in attrs {
    self.push_attr(a)
  }
}

///|
/// Appends an optional sub-quote (`$?opt` in `@graft.quote!`), doing nothing
/// when `q` is `None`.
pub fn QuoteBuilder::push_opt_quote(self : QuoteBuilder, q : Quote?) -> Unit {
  match q {
    Some(inner) => self.push_quote(inner)
    None => ()
  }
}

///|
/// Appends a spanned sub-quote with provenance and IDE capabilities.
pub fn QuoteBuilder::push_spanned(
  self : QuoteBuilder,
  origin : Span,
  inner : Quote,
  caps~ : Int = SPAN_CAP_VERIFY,
  exact~ : Bool = false,
) -> Unit {
  self.nodes.push(Spanned(origin~, caps~, exact~, inner=inner.nodes))
}

///|
/// Consumes the builder's accumulated nodes into a `Quote`.
pub fn QuoteBuilder::finish(self : QuoteBuilder) -> Quote {
  { nodes: self.nodes.copy(), }
}
