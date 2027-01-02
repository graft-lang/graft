///|
/// Unique alpha-equivalent local variable identifier from the elaborator.
/// Two shadowed bindings named `x` have distinct `raw` IDs.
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
/// Generation-stamped handle to a pre-elaborated pattern in the active
/// `BodyElabCtx` pattern arena. Splicing via `QuoteBuilder::push_pat`
/// (or `$pat` in `@graft.quote!`) preserves all original `LocalId`s.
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
/// Metadata for a local variable bound by a `Let`, `LetPat`, `Match` arm,
/// `For`, or `ForEach` pattern.
#derive(Eq, Debug)
pub(all) struct LocalVar {
  id : LocalId
  ty : Ty
  mutable : Bool
  span : Span
}

///|
pub extend LocalVar with Eq::{equal, not_equal}

///|
pub extend LocalVar with Debug::{to_repr}

///|
/// Canonical reference to a resolved function, method, or constructor declaration.
#derive(Eq, Hash, Debug)
pub(all) struct DeclRef {
  pkg : String
  owner : String?
  name : String
}

///|
pub extend DeclRef with Eq::{equal, not_equal}

///|
pub extend DeclRef with Hash::{hash, hash_combine}

///|
pub extend DeclRef with Debug::{to_repr}

///|
/// Resolved callee metadata attached to `ExprView::Call` and `ExprView::MethodCall`.
/// `sig` is populated whenever the callee resolves to a known function or method
/// declaration in the sealed package environment (exposing `attrs`, `params`,
/// `ret_ty`, `err`, `is_async`).
#derive(Eq, Debug)
pub(all) struct CalleeRef {
  decl : DeclRef
  sig : FnSigView?
}

///|
pub extend CalleeRef with Eq::{equal, not_equal}

///|
pub extend CalleeRef with Debug::{to_repr}

///|
/// Single positional, labelled, or implicit `using` call argument.
#derive(Eq, Debug)
pub(all) struct CallArg {
  label : String?
  expr : ElabExpr
  is_using : Bool
}

///|
pub extend CallArg with Eq::{equal, not_equal}

///|
pub extend CallArg with Debug::{to_repr}

///|
/// Binder form in `ExprView::Let`.
#derive(Eq, Debug)
pub(all) enum LocalBinder {
  Var(id~ : LocalId, mutable~ : Bool, is_given~ : Bool)
  Pat(pat~ : PatId, pat_text~ : String, binders~ : Array[LocalVar])
}

///|
pub extend LocalBinder with Eq::{equal, not_equal}

///|
pub extend LocalBinder with Debug::{to_repr}

///|
/// Single match arm inside `ExprView::Match`.
#derive(Eq, Debug)
pub(all) struct MatchArmView {
  pat : PatId
  pat_text : String
  binders : Array[LocalVar]
  guard_expr : ElabExpr?
  body : ElabExpr
  span : Span
}

///|
pub extend MatchArmView with Eq::{equal, not_equal}

///|
pub extend MatchArmView with Debug::{to_repr}

///|
/// Loop form inside `ExprView::Loop`.
#derive(Eq, Debug)
pub(all) enum LoopView {
  While(cond~ : ElabExpr, body~ : ElabExpr)
  ForEach(
    pats~ : Array[PatId],
    binders~ : Array[LocalVar],
    iter~ : ElabExpr,
    body~ : ElabExpr,
    else_branch~ : ElabExpr?,
  )
  For(
    inits~ : Array[(LocalId, Ty, ElabExpr)],
    cond~ : ElabExpr?,
    steps~ : Array[(LocalId, ElabExpr)],
    body~ : ElabExpr,
    else_branch~ : ElabExpr?,
  )
}

///|
pub extend LoopView with Eq::{equal, not_equal}

///|
pub extend LoopView with Debug::{to_repr}

///|
/// Single parameter in `ExprView::Lambda`.
#derive(Eq, Debug)
pub(all) struct LambdaParam {
  id : LocalId
  ty : Ty
  style : FnParamStyle
  default_expr : ElabExpr?
  is_using : Bool
}

///|
pub extend LambdaParam with Eq::{equal, not_equal}

///|
pub extend LambdaParam with Debug::{to_repr}

///|
/// Resolved identifier target in `ExprView::Ident`.
#derive(Eq, Debug)
pub(all) enum IdentRef {
  Local(id~ : LocalId, mutable~ : Bool)
  Global(pkg~ : String, name~ : String)
  MethodRef(pkg~ : String, owner~ : String, name~ : String)
}

///|
pub extend IdentRef with Eq::{equal, not_equal}

///|
pub extend IdentRef with Debug::{to_repr}

///|
/// Field projection kind in `ExprView::Field`.
#derive(Eq, Hash, Debug)
pub(all) enum FieldAccess {
  Named(String)
  TupleIndex(Int)
}

///|
pub extend FieldAccess with Eq::{equal, not_equal}

///|
pub extend FieldAccess with Hash::{hash, hash_combine}

///|
pub extend FieldAccess with Debug::{to_repr}

///|
/// Literal value reflected in `ExprView::Lit`.
#derive(Eq, Debug)
pub(all) enum ExprLit {
  Unit
  Bool(Bool)
  Int(Int64, raw~ : String)
  UInt(UInt64, raw~ : String)
  Float(Double, raw~ : String)
  Char(String)
  Byte(String)
  String(String)
  Bytes(String)
}

///|
pub extend ExprLit with Eq::{equal, not_equal}

///|
pub extend ExprLit with Debug::{to_repr}

///|
/// Single segment inside `ExprView::StringInterp`.
#derive(Eq, Debug)
pub(all) enum InterpPartView {
  Text(String)
  Expr(ElabExpr)
}

///|
pub extend InterpPartView with Eq::{equal, not_equal}

///|
pub extend InterpPartView with Debug::{to_repr}

///|
/// Aggregate construction / update form in `ExprView::Composite`.
#derive(Eq, Debug)
pub(all) enum CompositeView {
  Tuple(Array[ElabExpr])
  NamedTuple(fields~ : Array[(String, ElabExpr)], base~ : ElabExpr?)
  Array(Array[ElabExpr])
  Record(
    type_ref~ : TypeRef,
    fields~ : Array[(String, ElabExpr)],
    base~ : ElabExpr?,
  )
  Ctor(type_ref~ : TypeRef, name~ : String, args~ : Array[CallArg])
}

///|
pub extend CompositeView with Eq::{equal, not_equal}

///|
pub extend CompositeView with Debug::{to_repr}

///|
/// Curated, stable semantic view of a single elaborated expression node
/// returned by `TermCtx::inspect_expr(ExprId)`.
///
/// Children are pre-typed `ElabExpr` handles (`{ id, ty, span, is_postponed }`)
/// unfolded lazily one level at a time.
#derive(Eq, Debug)
pub(all) enum ExprView {
  Block(stmts~ : Array[ElabExpr], last~ : ElabExpr)
  Let(binder~ : LocalBinder, ty~ : Ty, init~ : ElabExpr, body~ : ElabExpr)
  Assign(target~ : ElabExpr, op~ : String, value~ : ElabExpr)
  If(cond~ : ElabExpr, then_branch~ : ElabExpr, else_branch~ : ElabExpr?)
  Match(scrutinee~ : ElabExpr, arms~ : Array[MatchArmView])
  Loop(LoopView)
  Call(callee~ : ElabExpr, resolved~ : CalleeRef?, args~ : Array[CallArg])
  MethodCall(
    receiver~ : ElabExpr,
    name~ : String,
    resolved~ : CalleeRef?,
    args~ : Array[CallArg],
    cascade~ : Bool,
  )
  Lambda(
    params~ : Array[LambdaParam],
    body~ : ElabExpr,
    is_async~ : Bool,
    is_nocancel~ : Bool,
  )
  Ident(IdentRef)
  Field(target~ : ElabExpr, access~ : FieldAccess)
  Index(target~ : ElabExpr, index~ : ElabExpr)
  BinOp(op~ : String, lhs~ : ElabExpr, rhs~ : ElabExpr)
  UnaryOp(op~ : String, expr~ : ElabExpr)
  Lit(ExprLit)
  StringInterp(parts~ : Array[InterpPartView])
  Composite(CompositeView)
  Other(kind~ : String, id~ : ExprId)
}

///|
pub extend ExprView with Eq::{equal, not_equal}

///|
pub extend ExprView with Debug::{to_repr}

///|
/// Free variable (outer lexical local/param or package global) referenced by
/// an elaborated expression, returned in deterministic left-to-right pre-order
/// by `TermCtx::free_vars(ExprId)`.
#derive(Eq, Debug)
pub(all) struct FreeVar {
  id : LocalId?
  pkg : String
  name : String
  ty : Ty
  mutable : Bool
  is_read : Bool
  is_mutated : Bool
  is_local : Bool
  is_fn : Bool
  span : Span
}

///|
pub extend FreeVar with Eq::{equal, not_equal}

///|
pub extend FreeVar with Debug::{to_repr}

///|
/// Unclosed control-flow effects contained inside an elaborated expression
/// (effects caught by an internal lambda/loop/try inside the expression are
/// already masked out). Used to predict `G0708` barrier eligibility before
/// relocating an `ExprId` into a closure, loop, or `try` block.
#derive(Eq, Debug)
pub(all) struct ExprEffects {
  has_return : Bool
  has_break_or_continue : Bool
  has_raise : Bool
  has_async : Bool
}

///|
pub extend ExprEffects with Eq::{equal, not_equal}

///|
pub extend ExprEffects with Debug::{to_repr}

///|
/// Returns an `ExprEffects` value with no unclosed control-flow effects.
pub fn ExprEffects::none() -> ExprEffects {
  {
    has_return: false,
    has_break_or_continue: false,
    has_raise: false,
    has_async: false,
  }
}

///|
/// Returns `true` when the expression contains no unclosed control-flow effects
/// and can be safely relocated into a synchronous non-raising closure `fn() { ... }`
/// without triggering `G0708`.
pub fn ExprEffects::can_move_into_closure(self : ExprEffects) -> Bool {
  !self.has_return &&
  !self.has_break_or_continue &&
  !self.has_raise &&
  !self.has_async
}

///|
/// Structured recursive view of an elaborated match/let pattern returned by
/// `TermCtx::inspect_pat(PatId)`.
#derive(Eq, Debug)
pub(all) enum PatView {
  Wildcard(span~ : Span)
  Var(id~ : LocalId, ty~ : Ty, mutable~ : Bool, span~ : Span)
  Ctor(
    type_ref~ : TypeRef,
    name~ : String,
    args~ : Array[(String?, PatView)],
    is_open~ : Bool,
    span~ : Span,
  )
  Or(lhs~ : PatView, rhs~ : PatView, span~ : Span)
  Lit(lit~ : ExprLit, span~ : Span)
  Tuple(elems~ : Array[PatView], span~ : Span)
  Record(
    type_ref~ : TypeRef,
    fields~ : Array[(String, PatView)],
    is_open~ : Bool,
    span~ : Span,
  )
  As(inner~ : PatView, id~ : LocalId, ty~ : Ty, span~ : Span)
  Array(
    prefix~ : Array[PatView],
    rest~ : LocalId?,
    suffix~ : Array[PatView],
    span~ : Span,
  )
  Range(start~ : PatView?, end~ : PatView?, inclusive~ : Bool, span~ : Span)
  Error(span~ : Span)
}

///|
pub extend PatView with Eq::{equal, not_equal}

///|
pub extend PatView with Debug::{to_repr}

///|
/// Returns the source span covering this pattern view.
pub fn PatView::span(self : PatView) -> Span {
  match self {
    Wildcard(span~)
    | Var(span~, ..)
    | Ctor(span~, ..)
    | Or(span~, ..)
    | Lit(span~, ..)
    | Tuple(span~, ..)
    | Record(span~, ..)
    | As(span~, ..)
    | Array(span~, ..)
    | Range(span~, ..)
    | Error(span~) => span
  }
}
