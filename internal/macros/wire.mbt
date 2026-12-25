///|
/// Self-contained elaborator ABI and pure structural `QuoteBuilder`
/// primitives for `graft/internal/macros` (zero dependency on `graft-lang/std`
/// or any sibling `graft` package).
pub const ABI_VERSION : Int = 1

///|
#derive(Eq, Hash, Debug)
pub(all) enum SpanOrigin {
  Empty
  File(Int)
  VirtualPart(site_id~ : Int, part_idx~ : Int)
}

///|
pub extend SpanOrigin with Eq::{equal, not_equal}

///|
pub extend SpanOrigin with Hash::{hash, hash_combine}

///|
pub extend SpanOrigin with Debug::{to_repr}

///|
#derive(Eq, Hash, Debug)
pub(all) struct Span {
  origin : SpanOrigin
  start : Int
  end : Int
}

///|
pub extend Span with Eq::{equal, not_equal}

///|
pub extend Span with Hash::{hash, hash_combine}

///|
pub extend Span with Debug::{to_repr}

///|
fn Span::empty() -> Span {
  { origin: Empty, start: 0, end: 0, }
}

///|
fn Span::new(origin : SpanOrigin, start : Int, end : Int) -> Span {
  { origin, start, end, }
}

///|
#derive(Eq, Hash, Debug)
pub(all) struct ScopeId {
  raw : Int
}

///|
pub extend ScopeId with Eq::{equal, not_equal}

///|
pub extend ScopeId with Hash::{hash, hash_combine}

///|
pub extend ScopeId with Debug::{to_repr}

///|
fn ScopeId::root() -> ScopeId {
  { raw: 0, }
}

///|
#derive(Eq, Hash, Debug)
pub(all) struct Ident {
  name : String
  pkg : String?
  scope : ScopeId
  span : Span
}

///|
pub extend Ident with Eq::{equal, not_equal}

///|
pub extend Ident with Hash::{hash, hash_combine}

///|
pub extend Ident with Debug::{to_repr}

///|
fn Ident::raw(name : String, span~ : Span = Span::empty()) -> Ident {
  { name, pkg: None, scope: ScopeId::root(), span, }
}

///|
fn Ident::hygienic(
  name : String,
  scope : ScopeId,
  span~ : Span = Span::empty(),
) -> Ident {
  { name, pkg: None, scope, span, }
}

///|
#derive(Eq, Debug)
pub(all) struct TextPart {
  site_id : Int
  part_idx : Int
  text : String
  span : Span
}

///|
pub extend TextPart with Eq::{equal, not_equal}

///|
pub extend TextPart with Debug::{to_repr}

///|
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
fn Syntax::from_raw(
  raw : String,
  kind~ : SyntaxKind = Raw,
  span? : Span,
) -> Syntax {
  let eff_span = match span {
    Some(sp) => sp
    None =>
      if raw.is_empty() {
        Span::empty()
      } else {
        Span::new(Empty, 0, raw.length())
      }
  }
  {
    kind,
    tokens: [],
    raw,
    span: eff_span,
    scope: ScopeId::root(),
    host_node: -1,
  }
}

///|
#derive(Eq, Hash, Debug)
pub(all) enum Visibility {
  Private
  Default
  Pub
  PubOpen
  PubAll
}

///|
pub extend Visibility with Eq::{equal, not_equal}

///|
pub extend Visibility with Hash::{hash, hash_combine}

///|
pub extend Visibility with Debug::{to_repr}

///|
fn Visibility::is_pub(self : Visibility) -> Bool {
  match self {
    Pub | PubOpen | PubAll => true
    Private | Default => false
  }
}

///|
#derive(Eq, Debug)
pub(all) struct AttrView {
  pkg : String
  name : String
  is_macro : Bool
  args : Syntax
  span : Span
}

///|
pub extend AttrView with Eq::{equal, not_equal}

///|
pub extend AttrView with Debug::{to_repr}

///|
#derive(Eq, Hash, Debug)
pub(all) enum PrimTy {
  Unit
  Bool
  Byte
  Char
  Int16
  UInt16
  Int
  Int64
  UInt
  UInt64
  Float
  Double
  String
  Bytes
}

///|
pub extend PrimTy with Eq::{equal, not_equal}

///|
pub extend PrimTy with Hash::{hash, hash_combine}

///|
pub extend PrimTy with Debug::{to_repr}

///|
#derive(Eq, Hash, Debug)
pub(all) struct TypeRef {
  pkg : String
  name : String
}

///|
pub extend TypeRef with Eq::{equal, not_equal}

///|
pub extend TypeRef with Hash::{hash, hash_combine}

///|
pub extend TypeRef with Debug::{to_repr}

///|
fn TypeRef::new(pkg : String, name : String) -> TypeRef {
  { pkg, name, }
}

///|
#derive(Eq, Hash, Debug)
pub(all) struct TraitRef {
  pkg : String
  name : String
}

///|
pub extend TraitRef with Eq::{equal, not_equal}

///|
pub extend TraitRef with Hash::{hash, hash_combine}

///|
pub extend TraitRef with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum ErrView {
  NoRaise
  RaiseAny
  RaisePoly
  RaisePolyTy(Ty)
  RaiseTy(Ty)
}

///|
pub extend ErrView with Eq::{equal, not_equal}

///|
pub extend ErrView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum Ty {
  Prim(PrimTy)
  Named(TypeRef, Array[Ty])
  Option(Ty)
  Tuple(Array[Ty])
  NamedTuple(Array[(String, Ty)])
  Arrow(
    params~ : Array[Ty],
    using_tys~ : Array[Ty],
    ret~ : Ty,
    err~ : ErrView,
    is_async~ : Bool,
    is_nocancel~ : Bool,
  )
  TraitObj(TraitRef)
  Label(String)
  ConstInt(Int64)
  ConstBool(Bool)
  Param(String)
  Quant(Int)
  Skolem(id~ : Int, name~ : String, level~ : Int)
  Opaque(kind~ : String, source~ : String, handle~ : Int)
  Meta(id~ : Int)
  Error
}

///|
pub extend Ty with Eq::{equal, not_equal}

///|
pub extend Ty with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum FnParamStyle {
  Positional
  Labelled
  Optional
  Defaulted(Syntax)
}

///|
pub extend FnParamStyle with Eq::{equal, not_equal}

///|
pub extend FnParamStyle with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct FnParamView {
  name : String
  ty : Ty
  style : FnParamStyle
  is_using : Bool
  span : Span
}

///|
pub extend FnParamView with Eq::{equal, not_equal}

///|
pub extend FnParamView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct FnSigView {
  name : String
  owner : String?
  pkg : String
  vis : Visibility
  type_params : Array[String]
  params : Array[FnParamView]
  ret_ty : Ty
  err : ErrView
  is_async : Bool
  is_nocancel : Bool
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend FnSigView with Eq::{equal, not_equal}

///|
pub extend FnSigView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct FieldView {
  name : String
  ty : Ty
  mutable : Bool
  vis : Visibility
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend FieldView with Eq::{equal, not_equal}

///|
pub extend FieldView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct StructView {
  name : String
  pkg : String
  vis : Visibility
  type_params : Array[String]
  fields : Array[FieldView]
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend StructView with Eq::{equal, not_equal}

///|
pub extend StructView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct TupleStructView {
  name : String
  pkg : String
  vis : Visibility
  type_params : Array[String]
  fields : Array[Ty]
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend TupleStructView with Eq::{equal, not_equal}

///|
pub extend TupleStructView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct VariantFieldView {
  label : String?
  ty : Ty
  mutable : Bool
  span : Span
}

///|
pub extend VariantFieldView with Eq::{equal, not_equal}

///|
pub extend VariantFieldView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct VariantView {
  name : String
  fields : Array[VariantFieldView]
  tag : String?
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend VariantView with Eq::{equal, not_equal}

///|
pub extend VariantView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct EnumView {
  name : String
  pkg : String
  vis : Visibility
  is_error : Bool
  type_params : Array[String]
  variants : Array[VariantView]
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend EnumView with Eq::{equal, not_equal}

///|
pub extend EnumView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct ConstDeclView {
  name : String
  pkg : String
  vis : Visibility
  ty : Ty?
  attrs : Array[AttrView]
  parts : Array[TextPart]
  raw_body : String
  meta : Array[(String, String)]
  doc : String
  span : Span
}

///|
pub extend ConstDeclView with Eq::{equal, not_equal}

///|
pub extend ConstDeclView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct LetDeclView {
  name : String
  pkg : String
  vis : Visibility
  ty : Ty?
  mutable : Bool
  attrs : Array[AttrView]
  span : Span
}

///|
pub extend LetDeclView with Eq::{equal, not_equal}

///|
pub extend LetDeclView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct TypeAliasView {
  name : String
  pkg : String
  vis : Visibility
  type_params : Array[String]
  rhs : Ty
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend TypeAliasView with Eq::{equal, not_equal}

///|
pub extend TypeAliasView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct TraitMethodView {
  name : String
  type_params : Array[String]
  params : Array[FnParamView]
  ret_ty : Ty
  err : ErrView
  is_async : Bool
  is_nocancel : Bool
  has_default : Bool
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend TraitMethodView with Eq::{equal, not_equal}

///|
pub extend TraitMethodView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct TraitView {
  name : String
  pkg : String
  vis : Visibility
  type_params : Array[String]
  supers : Array[TraitRef]
  methods : Array[TraitMethodView]
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend TraitView with Eq::{equal, not_equal}

///|
pub extend TraitView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct ImplView {
  trait_ref : TraitRef
  self_ty : Ty
  pkg : String
  vis : Visibility
  type_params : Array[String]
  method_name : String
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend ImplView with Eq::{equal, not_equal}

///|
pub extend ImplView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct ExternFuncView {
  name : String
  pkg : String
  vis : Visibility
  lang : String
  params : Array[FnParamView]
  ret_ty : Ty
  attrs : Array[AttrView]
  doc : String
  span : Span
}

///|
pub extend ExternFuncView with Eq::{equal, not_equal}

///|
pub extend ExternFuncView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum DeclView {
  Struct(StructView)
  TupleStruct(TupleStructView)
  Enum(EnumView)
  Fn(FnSigView)
  Const(ConstDeclView)
  Let(LetDeclView)
  TypeAlias(TypeAliasView)
  Trait(TraitView)
  Impl(ImplView)
  ExternFunc(ExternFuncView)
}

///|
pub extend DeclView with Eq::{equal, not_equal}

///|
pub extend DeclView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum AdtView {
  Struct(StructView)
  TupleStruct(TupleStructView)
  Enum(EnumView)
  Newtype(
    name~ : String,
    pkg~ : String,
    vis~ : Visibility,
    type_params~ : Array[String],
    inner_ty~ : Ty,
    attrs~ : Array[AttrView],
    doc~ : String,
    span~ : Span,
  )
  OpaqueSealed(TypeRef)
  RejectedSkolem(String)
  RejectedMeta(Int)
  NotFound(TypeRef)
}

///|
pub extend AdtView with Eq::{equal, not_equal}

///|
pub extend AdtView with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum ImplStatus {
  Found
  NotFound
  Stuck(Array[Int])
}

///|
pub extend ImplStatus with Eq::{equal, not_equal}

///|
pub extend ImplStatus with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct ExprId {
  index : Int
  slot_gen : Int
  body_gen : Int
}

///|
pub extend ExprId with Eq::{equal, not_equal}

///|
pub extend ExprId with Debug::{to_repr}

///|
#derive(Eq, Hash, Debug)
pub(all) struct LocalId {
  raw : Int
  name : String
}

///|
pub extend LocalId with Eq::{equal, not_equal}

///|
pub extend LocalId with Hash::{hash, hash_combine}

///|
pub extend LocalId with Debug::{to_repr}

///|
#derive(Eq, Hash, Debug)
pub(all) struct PatId {
  index : Int
  slot_gen : Int
  body_gen : Int
}

///|
pub extend PatId with Eq::{equal, not_equal}

///|
pub extend PatId with Hash::{hash, hash_combine}

///|
pub extend PatId with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct ElabExpr {
  id : ExprId
  ty : Ty
  span : Span
  is_postponed : Bool
}

///|
pub extend ElabExpr with Eq::{equal, not_equal}

///|
pub extend ElabExpr with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum GivenLookup {
  Found(ElabExpr)
  NotFound
  Ambiguous
  Stuck(Array[Int])
}

///|
pub extend GivenLookup with Eq::{equal, not_equal}

///|
pub extend GivenLookup with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct LocalBinding {
  name : String
  ty : Ty
  mutable : Bool
  span : Span
}

///|
pub extend LocalBinding with Eq::{equal, not_equal}

///|
pub extend LocalBinding with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum DiagSeverity {
  Error
  Warning
  Info
  Hint
}

///|
pub extend DiagSeverity with Eq::{equal, not_equal}

///|
pub extend DiagSeverity with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum SuggestionApplicability {
  MachineApplicable
  MaybeIncorrect
  HasPlaceholders
}

///|
pub extend SuggestionApplicability with Eq::{equal, not_equal}

///|
pub extend SuggestionApplicability with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct Suggestion {
  message : String
  replacement : String
  span : Span
  applicability : SuggestionApplicability
}

///|
pub extend Suggestion with Eq::{equal, not_equal}

///|
pub extend Suggestion with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct Diag {
  severity : DiagSeverity
  message : String
  span : Span
  notes : Array[String]
  suggestions : Array[Suggestion]
}

///|
pub extend Diag with Eq::{equal, not_equal}

///|
pub extend Diag with Debug::{to_repr}

///|
fn Diag::error(message : String, span~ : Span = Span::empty()) -> Diag {
  { severity: Error, message, span, notes: [], suggestions: [], }
}

///|
#derive(Eq, Debug)
pub(all) struct SymbolRef {
  span : Span
  target_pkg : String
  target_item : String
  target_member : String
  kind : String
}

///|
pub extend SymbolRef with Eq::{equal, not_equal}

///|
pub extend SymbolRef with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct HoverTip {
  span : Span
  markdown : String
}

///|
pub extend HoverTip with Eq::{equal, not_equal}

///|
pub extend HoverTip with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct SemanticToken {
  span : Span
  token_type : String
  modifiers : Array[String]
}

///|
pub extend SemanticToken with Eq::{equal, not_equal}

///|
pub extend SemanticToken with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum WakeCond {
  WaitAll(Array[Int])
  WaitAny(Array[Int])
}

///|
pub extend WakeCond with Eq::{equal, not_equal}

///|
pub extend WakeCond with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) suberror ElabFail {
  Failed(Diag)
  Postponed(WakeCond, Ty?, Span, String)
  PostponedType(String, Span, String)
  PostponedMeta(String, String, String, Span, String)
  StaleHandle(String)
}

///|
pub extend ElabFail with Eq::{equal, not_equal}

///|
pub extend ElabFail with Debug::{to_repr}

///|
fn ElabFail::error(
  message : String,
  span~ : Span = Span::empty(),
) -> ElabFail {
  Failed(Diag::error(message, span~))
}

///|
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
pub fn Lit::byte(b : Byte) -> Lit {
  ByteLit(b)
}

///|
pub fn Lit::bytes(bs : Bytes) -> Lit {
  BytesLit(bs)
}

///|
pub fn Lit::bytes_from_array(bs : Array[Byte]) -> Lit {
  BytesLit(Bytes::from_array(bs))
}

///|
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
  Spanned(
    origin~ : Span,
    caps~ : Int,
    exact~ : Bool,
    inner~ : Array[QuoteNode],
  )
}

///|
pub extend QuoteNode with Eq::{equal, not_equal}

///|
pub extend QuoteNode with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct Quote {
  nodes : Array[QuoteNode]
}

///|
pub extend Quote with Eq::{equal, not_equal}

///|
pub extend Quote with Debug::{to_repr}

///|
priv struct QuoteBuilder {
  nodes : Array[QuoteNode]
}

///|
fn QuoteBuilder::new() -> QuoteBuilder {
  { nodes: [], }
}

///|
fn QuoteBuilder::push_tokens(self : QuoteBuilder, tokens : String) -> Unit {
  if !tokens.is_empty() {
    self.nodes.push(Tokens(tokens))
  }
}

///|
fn QuoteBuilder::push_ident(self : QuoteBuilder, id : Ident) -> Unit {
  self.nodes.push(Ident(id))
}

///|
fn QuoteBuilder::push_elab_expr(
  self : QuoteBuilder,
  expr : ElabExpr,
) -> Unit {
  self.nodes.push(SpliceExpr(expr.id))
}

///|
fn QuoteBuilder::push_ty(self : QuoteBuilder, ty : Ty) -> Unit {
  self.nodes.push(SpliceTy(ty))
}

///|
fn QuoteBuilder::push_syntax(self : QuoteBuilder, stx : Syntax) -> Unit {
  self.nodes.push(SpliceSyntax(stx))
}

///|
fn QuoteBuilder::push_lit(self : QuoteBuilder, lit : Lit) -> Unit {
  self.nodes.push(Lit(lit))
}

///|
fn QuoteBuilder::push_doc(self : QuoteBuilder, doc : String) -> Unit {
  self.nodes.push(Doc(doc))
}

///|
fn QuoteBuilder::push_item_sep(self : QuoteBuilder) -> Unit {
  self.nodes.push(ItemSep)
}

///|
fn QuoteBuilder::finish(self : QuoteBuilder) -> Quote {
  { nodes: self.nodes.copy(), }
}

///|
#derive(Eq, Debug)
pub(all) enum DeclSite {
  Attr(
    macro_alias~ : String,
    name~ : String,
    target~ : DeclView,
    args~ : Syntax,
    span~ : Span,
  )
  ConstExpr(
    macro_alias~ : String,
    name~ : String,
    const_name~ : String,
    is_pub~ : Bool,
    delim~ : String,
    args~ : Array[Syntax],
    raw_body~ : String,
    span~ : Span,
  )
  ConstTag(
    macro_alias~ : String,
    name~ : String,
    const_name~ : String,
    is_pub~ : Bool,
    delim~ : String,
    parts~ : Array[TextPart],
    splices~ : Array[Syntax],
    span~ : Span,
  )
  ItemMacro(
    macro_alias~ : String,
    name~ : String,
    vis~ : Visibility,
    attrs~ : Array[AttrView],
    delim~ : String,
    body~ : Syntax,
    raw_body~ : String,
    span~ : Span,
  )
}

///|
pub extend DeclSite with Eq::{equal, not_equal}

///|
pub extend DeclSite with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct DeclOut {
  items : Quote
  const_meta : Array[(String, String)]
  detail : String
  embedded_language : String?
}

///|
pub extend DeclOut with Eq::{equal, not_equal}

///|
pub extend DeclOut with Debug::{to_repr}

///|
fn DeclOut::items(
  items : Quote,
  const_meta~ : Array[(String, String)] = [],
  detail~ : String = "",
  embedded_language? : String,
) -> DeclOut {
  { items, const_meta, detail, embedded_language, }
}

///|
#derive(Eq, Debug)
pub(all) enum BodyOut {
  Unchanged
  Replace(Quote)
  ReplaceWithHelpers(body~ : Quote, helpers~ : Array[Quote])
}

///|
pub extend BodyOut with Eq::{equal, not_equal}

///|
pub extend BodyOut with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum TermSite {
  Expr(
    macro_alias~ : String,
    name~ : String,
    delim~ : String,
    args~ : Array[Syntax],
    raw_body~ : String,
    span~ : Span,
  )
  Tag(
    macro_alias~ : String,
    name~ : String,
    delim~ : String,
    parts~ : Array[TextPart],
    splices~ : Array[Syntax],
    span~ : Span,
  )
}

///|
pub extend TermSite with Eq::{equal, not_equal}

///|
pub extend TermSite with Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) enum TermOut {
  Expr(ExprId)
  Quoted(
    quote~ : Quote,
    ty~ : Ty?,
    detail~ : String,
    embedded_language~ : String?,
  )
  Recovered(
    fallback_ty~ : Ty?,
    keep_splices~ : Array[ExprId],
    embedded_language~ : String?,
  )
}

///|
pub extend TermOut with Eq::{equal, not_equal}

///|
pub extend TermOut with Debug::{to_repr}

///|
fn TermOut::quote(
  q : Quote,
  ty? : Ty,
  detail~ : String = "",
  embedded_language? : String,
) -> TermOut {
  Quoted(quote=q, ty~, detail~, embedded_language~)
}

///|
pub(all) struct QueryView {
  pkg_name_fn : () -> String
  lookup_decl_fn : (String, String) -> DeclView?
  pkg_decls_fn : (String) -> Array[DeclView]
  resolve_type_fn : (Syntax) -> Ty
  inspect_adt_fn : (Ty) -> AdtView
  lookup_adt_def_fn : (TypeRef) -> AdtView
  get_meta_fn : (String, String, String) -> String?
}

///|
pub(all) struct DeclCtx {
  query_view : QueryView
  fresh_scope_fn : () -> ScopeId
  emit_diag_fn : (Diag) -> Unit
  record_hover_fn : (HoverTip) -> Unit
  record_symref_fn : (SymbolRef) -> Unit
  record_semtok_fn : (SemanticToken) -> Unit
  postpone_on_type_fn : (String, Span, String) -> Unit raise ElabFail
  put_meta_fn : (String, String, String) -> Unit
  postpone_on_meta_fn : (String, String, String, Span, String) -> Unit raise ElabFail
}

///|
fn DeclCtx::fresh_scope(self : DeclCtx) -> ScopeId {
  (self.fresh_scope_fn)()
}

///|
fn DeclCtx::resolve_type(self : DeclCtx, stx : Syntax) -> Ty {
  (self.query_view.resolve_type_fn)(stx)
}

///|
pub(all) struct TermCtx {
  query_view : QueryView
  expected_ty_fn : () -> Ty?
  result_meta_fn : () -> Int
  elab_expr_fn : (Syntax, Ty?) -> ElabExpr raise ElabFail
  elab_type_fn : (Syntax) -> Ty raise ElabFail
  fresh_meta_fn : (String) -> Ty
  zonk_fn : (Ty) -> Ty
  unify_fn : (Ty, Ty, Span) -> Unit raise ElabFail
  try_unify_fn : (Ty, Ty) -> Bool
  checkpoint_fn : () -> Int
  commit_fn : (Int) -> Unit
  rollback_fn : (Int) -> Unit
  postpone_fn : (WakeCond, Ty?, Span, String) -> Unit raise ElabFail
  locals_fn : () -> Array[LocalBinding]
  lookup_given_fn : (Ty) -> GivenLookup
  has_impl_fn : (Ty, TraitRef) -> ImplStatus
  error_expr_fn : (Ty?, Span) -> ExprId
  discard_expr_fn : (ExprId) -> Unit raise ElabFail
  fresh_scope_fn : () -> ScopeId
  emit_diag_fn : (Diag) -> Unit
  record_hover_fn : (HoverTip) -> Unit
  record_symref_fn : (SymbolRef) -> Unit
  record_semtok_fn : (SemanticToken) -> Unit
  postpone_on_meta_fn : (String, String, String, Span, String) -> Unit raise ElabFail
}

///|
fn TermCtx::elab_expr(
  self : TermCtx,
  stx : Syntax,
  expected? : Ty,
) -> ElabExpr raise ElabFail {
  (self.elab_expr_fn)(stx, expected)
}

///|
fn TermCtx::fresh_scope(self : TermCtx) -> ScopeId {
  (self.fresh_scope_fn)()
}

///|
fn is_ascii_upper(cu : Int) -> Bool {
  cu >= 0x41 && cu <= 0x5a
}

///|
fn is_ascii_lower(cu : Int) -> Bool {
  cu >= 0x61 && cu <= 0x7a
}

///|
fn is_ascii_digit(cu : Int) -> Bool {
  cu >= 0x30 && cu <= 0x39
}

///|
fn is_ident_start_cu(cu : Int) -> Bool {
  is_ascii_lower(cu) || is_ascii_upper(cu) || cu == 0x5f
}

///|
fn is_ident_cont_cu(cu : Int) -> Bool {
  is_ident_start_cu(cu) || is_ascii_digit(cu)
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
fn is_valid_ident(s : String) -> Bool {
  if s.is_empty() || is_moonbit_keyword(s) {
    return false
  }
  if !is_ident_start_cu(s.code_unit_at(0).to_int()) {
    return false
  }
  for i in 1..<s.length() {
    if !is_ident_cont_cu(s.code_unit_at(i).to_int()) {
      return false
    }
  }
  true
}

///|
fn to_ascii_lower_cu(cu : Int) -> Char {
  if is_ascii_upper(cu) {
    (cu + 32).unsafe_to_char()
  } else {
    cu.unsafe_to_char()
  }
}

///|
fn to_ascii_upper_cu(cu : Int) -> Char {
  if is_ascii_lower(cu) {
    (cu - 32).unsafe_to_char()
  } else {
    cu.unsafe_to_char()
  }
}

///|
/// Converts a `PascalCase` or acronym-bearing variant name into `snake_case`.
fn pascal_to_snake(name : String) -> String {
  let len = name.length()
  let buf = StringBuilder()
  let mut prev_underscore = false
  for i in 0..<len {
    let cu = name.code_unit_at(i).to_int()
    if cu == 0x5f {
      if !prev_underscore && i > 0 {
        buf.write_char('_')
        prev_underscore = true
      }
      continue
    }
    if is_ascii_upper(cu) {
      if i > 0 && !prev_underscore {
        let prev = name.code_unit_at(i - 1).to_int()
        let next_is_lower = i + 1 < len &&
          is_ascii_lower(name.code_unit_at(i + 1).to_int())
        if is_ascii_lower(prev) ||
          is_ascii_digit(prev) ||
          (is_ascii_upper(prev) && next_is_lower) {
          buf.write_char('_')
        }
      }
      buf.write_char(to_ascii_lower_cu(cu))
      prev_underscore = false
    } else {
      buf.write_char(cu.unsafe_to_char())
      prev_underscore = false
    }
  }
  buf.to_string()
}

///|
/// Converts a `PascalCase` identifier into `SCREAMING_SNAKE_CASE`.
fn pascal_to_screaming_snake(name : String) -> String {
  let snake = pascal_to_snake(name)
  let buf = StringBuilder()
  for i in 0..<snake.length() {
    buf.write_char(to_ascii_upper_cu(snake.code_unit_at(i).to_int()))
  }
  buf.to_string()
}

///|
fn hex_digit_val(cu : Int) -> Int? {
  if cu >= 0x30 && cu <= 0x39 {
    Some(cu - 0x30)
  } else if cu >= 0x61 && cu <= 0x66 {
    Some(10 + (cu - 0x61))
  } else if cu >= 0x41 && cu <= 0x46 {
    Some(10 + (cu - 0x41))
  } else {
    None
  }
}

///|
fn write_utf16_scalar(buf : StringBuilder, s : String, i : Int) -> Int {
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
fn unescape_string_lit(raw : String) -> String? {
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
          match
            (
              hex_digit_val(s.code_unit_at(i + 2).to_int()),
              hex_digit_val(s.code_unit_at(i + 3).to_int()),
            ) {
            (Some(hi), Some(lo)) => {
              buf.write_char(((hi << 4) | lo).unsafe_to_char())
              i = i + 4
            }
            _ => return None
          }
        }
        0x75 => {
          if i + 2 >= end || s.code_unit_at(i + 2).to_int() != 0x7b {
            return None
          }
          let mut j = i + 3
          let mut cp : Int = 0
          let mut digits : Int = 0
          while j < end && s.code_unit_at(j).to_int() != 0x7d {
            match hex_digit_val(s.code_unit_at(j).to_int()) {
              Some(d) => {
                cp = (cp << 4) | d
                digits = digits + 1
                if digits > 6 {
                  return None
                }
                j = j + 1
              }
              None => return None
            }
          }
          if digits == 0 || j >= end || s.code_unit_at(j).to_int() != 0x7d {
            return None
          }
          if cp > 0x10ffff || (cp >= 0xd800 && cp <= 0xdfff) {
            return None
          }
          buf.write_char(cp.unsafe_to_char())
          i = j + 1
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
fn strip_grouping_parens(raw : String) -> String {
  let mut cur = raw.trim().to_owned()
  while cur.length() >= 2 &&
        cur.code_unit_at(0).to_int() == 0x28 &&
        cur.code_unit_at(cur.length() - 1).to_int() == 0x29 {
    let mut depth = 0
    let mut in_str = false
    let mut esc = false
    let mut wraps_all = true
    let len = cur.length()
    for i in 0..<len {
      let cu = cur.code_unit_at(i).to_int()
      if in_str {
        if esc {
          esc = false
        } else if cu == 0x5c {
          esc = true
        } else if cu == 0x22 {
          in_str = false
        }
      } else if cu == 0x22 {
        in_str = true
      } else if cu == 0x28 {
        depth = depth + 1
      } else if cu == 0x29 {
        depth = depth - 1
        if depth == 0 && i < len - 1 {
          wraps_all = false
          break
        }
      }
    }
    if wraps_all && depth == 0 {
      cur = cur.clamped_view(start=1, end=len - 1).to_owned().trim().to_owned()
    } else {
      break
    }
  }
  cur
}

///|
fn split_top_level_csv(raw : String) -> Array[String] {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return []
  }
  let out : Array[String] = []
  let len = s.length()
  let mut start = 0
  let mut depth = 0
  let mut in_str = false
  let mut in_chr = false
  let mut esc = false
  for i in 0..<len {
    let cu = s.code_unit_at(i).to_int()
    if in_str {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x22 {
        in_str = false
      }
    } else if in_chr {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x27 {
        in_chr = false
      }
    } else if cu == 0x22 {
      in_str = true
    } else if cu == 0x27 {
      in_chr = true
    } else if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if cu == 0x2c && depth == 0 {
      let part = s.clamped_view(start~, end=i).to_owned().trim().to_owned()
      if !part.is_empty() {
        out.push(part)
      }
      start = i + 1
    }
  }
  let tail = s.clamped_view(start~, end=len).to_owned().trim().to_owned()
  if !tail.is_empty() {
    out.push(tail)
  }
  out
}

///|
fn find_top_level_eq(entry : String) -> Int? {
  let len = entry.length()
  let mut depth = 0
  let mut in_str = false
  let mut esc = false
  for i in 0..<len {
    let cu = entry.code_unit_at(i).to_int()
    if in_str {
      if esc {
        esc = false
      } else if cu == 0x5c {
        esc = true
      } else if cu == 0x22 {
        in_str = false
      }
    } else if cu == 0x22 {
      in_str = true
    } else if cu == 0x28 || cu == 0x5b || cu == 0x7b {
      depth = depth + 1
    } else if cu == 0x29 || cu == 0x5d || cu == 0x7d {
      if depth > 0 {
        depth = depth - 1
      }
    } else if cu == 0x3d && depth == 0 {
      let prev = if i > 0 { entry.code_unit_at(i - 1).to_int() } else { 0 }
      let next = if i + 1 < len {
        entry.code_unit_at(i + 1).to_int()
      } else {
        0
      }
      if prev != 0x3d &&
        prev != 0x21 &&
        prev != 0x3c &&
        prev != 0x3e &&
        next != 0x3d &&
        next != 0x3e {
        return Some(i)
      }
    }
  }
  None
}

///|
fn parse_nonneg_int(raw : String) -> Int? {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return None
  }
  let mut acc : Int = 0
  let mut digits = 0
  for i in 0..<s.length() {
    let cu = s.code_unit_at(i).to_int()
    if cu == 0x5f {
      continue
    }
    if !is_ascii_digit(cu) {
      return None
    }
    if acc > 100_000_000 {
      return None
    }
    acc = acc * 10 + (cu - 0x30)
    digits = digits + 1
  }
  if digits == 0 {
    None
  } else {
    Some(acc)
  }
}

///|
fn emit_item_header(
  qb : QuoteBuilder,
  has_items : Ref[Bool],
  doc : String,
  is_pub~ : Bool,
  hidden~ : Bool = false,
) -> Unit {
  if has_items.val {
    qb.push_item_sep()
  }
  has_items.val = true
  if !doc.is_empty() {
    qb.push_doc(doc)
  }
  if hidden {
    qb.push_tokens("#doc(hidden)\n")
  }
  if !is_pub {
    qb.push_tokens("#warnings(\"-unused_value\")\n")
  }
}

///|
fn emit_fn_vis(qb : QuoteBuilder, is_pub : Bool) -> Unit {
  if is_pub {
    qb.push_tokens("pub ")
  }
}

///|
fn emit_generic_params(qb : QuoteBuilder, type_params : Array[String]) -> Unit {
  if type_params.is_empty() {
    return
  }
  qb.push_tokens("[")
  for i, tp in type_params {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_ident(Ident::raw(tp))
  }
  qb.push_tokens("]")
}

///|
fn emit_generic_self_ty(
  qb : QuoteBuilder,
  type_name : String,
  type_params : Array[String],
) -> Unit {
  qb.push_ident(Ident::raw(type_name))
  emit_generic_params(qb, type_params)
}

///|
fn emit_variant_match_pat(qb : QuoteBuilder, v : VariantView) -> Unit {
  qb.push_ident(Ident::raw(v.name))
  if v.fields.is_empty() {
    return
  }
  let mut pos_count = 0
  let mut has_labelled = false
  for f in v.fields {
    match f.label {
      Some(_) => has_labelled = true
      None => pos_count = pos_count + 1
    }
  }
  qb.push_tokens("(")
  for i in 0..<pos_count {
    if i > 0 {
      qb.push_tokens(", ")
    }
    qb.push_tokens("_")
  }
  if has_labelled {
    if pos_count > 0 {
      qb.push_tokens(", ")
    }
    qb.push_tokens("..")
  }
  qb.push_tokens(")")
}

///|
fn decl_macro_label(
  macro_alias : String,
  name : String,
  fallback : String,
) -> String {
  let al = if macro_alias.is_empty() { "graft_macros" } else { macro_alias }
  let nm = if name.is_empty() { fallback } else { name }
  "#@\{al}.\{nm}"
}

///|
fn term_macro_label(
  macro_alias : String,
  name : String,
  fallback : String,
) -> String {
  let al = if macro_alias.is_empty() { "graft_macros" } else { macro_alias }
  let nm = if name.is_empty() { fallback } else { name }
  "@\{al}.\{nm}!"
}

///|
fn decl_kind_name(d : DeclView) -> String {
  match d {
    Struct(_) => "struct"
    TupleStruct(_) => "tuple struct"
    Enum(_) => "enum"
    Fn(_) => "fn"
    Const(_) => "const"
    Let(_) => "let"
    TypeAlias(_) => "type"
    Trait(_) => "trait"
    Impl(_) => "impl"
    ExternFunc(_) => "extern fn"
  }
}
