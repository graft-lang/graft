///|
/// Parameter passing convention in a function signature.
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
/// Structured parameter view in a function signature.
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
/// Header-only view of a function or method declaration (never exposes bodies).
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
/// Structured view of a struct field.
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
/// Structured view of a record struct declaration.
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
/// Constructs the canonical self `Ty` for this struct (`Name` or `Name[T0, T1, ...]`).
pub fn StructView::self_ty(self : StructView) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  Named(TypeRef::new(self.pkg, self.name), args)
}

///|
/// Constructs the self `Ty` for this struct relative to `current_pkg`,
/// omitting the package qualifier when `self.pkg` is empty or equals `current_pkg`.
pub fn StructView::self_ty_in(self : StructView, current_pkg : String) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  let pkg = if self.pkg.is_empty() || self.pkg == current_pkg {
    ""
  } else {
    self.pkg
  }
  Named(TypeRef::new(pkg, self.name), args)
}

///|
/// Structured view of a tuple struct declaration (`struct Pair(A, B)`).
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
/// Constructs the canonical self `Ty` for this tuple struct.
pub fn TupleStructView::self_ty(self : TupleStructView) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  Named(TypeRef::new(self.pkg, self.name), args)
}

///|
/// Constructs the self `Ty` for this tuple struct relative to `current_pkg`.
pub fn TupleStructView::self_ty_in(
  self : TupleStructView,
  current_pkg : String,
) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  let pkg = if self.pkg.is_empty() || self.pkg == current_pkg {
    ""
  } else {
    self.pkg
  }
  Named(TypeRef::new(pkg, self.name), args)
}

///|
/// Structured view of a single payload field in an enum variant.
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
/// Binding metadata for a single payload field in a generated enum variant pattern.
#derive(Eq, Debug)
pub(all) struct VariantFieldBinder {
  index : Int
  label : String?
  binder : Ident
  ty : Ty
  mutable : Bool
}

///|
pub extend VariantFieldBinder with Eq::{equal, not_equal}

///|
pub extend VariantFieldBinder with Debug::{to_repr}

///|
/// Structured view of an enum or suberror variant.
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
/// Returns `true` when any payload field of this variant is declared `mut`.
pub fn VariantView::has_mutable_fields(self : VariantView) -> Bool {
  for f in self.fields {
    if f.mutable {
      return true
    }
  }
  false
}

///|
/// Builds deterministic pattern binders (`<prefix>0`, `<prefix>1`, ...) for every
/// payload field of this variant, preserving positional/labelled metadata and
/// `mutable` awareness. When `scope` is supplied, binders are hygienic.
pub fn VariantView::field_binders(
  self : VariantView,
  prefix~ : String = "__f",
  scope? : ScopeId,
) -> Array[VariantFieldBinder] {
  let out : Array[VariantFieldBinder] = []
  for i, f in self.fields {
    let bname = "\{prefix}\{i}"
    let binder = match scope {
      Some(sc) => Ident::hygienic(bname, sc)
      None => Ident::raw(bname)
    }
    out.push({ index: i, label: f.label, binder, ty: f.ty, mutable: f.mutable })
  }
  out
}

///|
/// Generates a MoonBit constructor match pattern `Quote` for this variant together
/// with its ordered `VariantFieldBinder` list. Handles payloadless, positional,
/// labelled, and mixed positional/labelled variants (using explicit `label=binder`
/// syntax to avoid shadowing outer bindings).
pub fn VariantView::match_pat(
  self : VariantView,
  prefix~ : String = "__f",
  scope? : ScopeId,
) -> (Quote, Array[VariantFieldBinder]) {
  let binders = self.field_binders(prefix~, scope?)
  let qb = QuoteBuilder::new()
  qb.push_ident(Ident::raw(self.name, span=self.span))
  if !binders.is_empty() {
    qb.push_tokens("(")
    for i, b in binders {
      if i > 0 {
        qb.push_tokens(", ")
      }
      match b.label {
        Some(lbl) => {
          qb.push_tokens("\{lbl}=")
          qb.push_ident(b.binder)
        }
        None => qb.push_ident(b.binder)
      }
    }
    qb.push_tokens(")")
  }
  (qb.finish(), binders)
}

///|
/// Structured view of an enum or suberror declaration.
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
/// Constructs the canonical self `Ty` for this enum (`Name` or `Name[T0, T1, ...]`).
pub fn EnumView::self_ty(self : EnumView) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  Named(TypeRef::new(self.pkg, self.name), args)
}

///|
/// Constructs the self `Ty` for this enum relative to `current_pkg`,
/// omitting the package qualifier when `self.pkg` is empty or equals `current_pkg`.
pub fn EnumView::self_ty_in(self : EnumView, current_pkg : String) -> Ty {
  let args : Array[Ty] = []
  for i, tp in self.type_params {
    args.push(Skolem(id=i, name=tp, level=0))
  }
  let pkg = if self.pkg.is_empty() || self.pkg == current_pkg {
    ""
  } else {
    self.pkg
  }
  Named(TypeRef::new(pkg, self.name), args)
}

///|
/// Returns the subset of `self.type_params` actually referenced by any variant
/// payload field, preserving declaration order (excluding phantom parameters).
pub fn EnumView::used_type_params(self : EnumView) -> Array[String] {
  if self.type_params.is_empty() {
    return []
  }
  let referenced : Array[String] = []
  for v in self.variants {
    for f in v.fields {
      for sk in f.ty.collect_skolems() {
        if !referenced.contains(sk) {
          referenced.push(sk)
        }
      }
    }
  }
  let out : Array[String] = []
  for tp in self.type_params {
    if referenced.contains(tp) {
      out.push(tp)
    }
  }
  out
}

///|
/// Structured view of a top-level `const` declaration.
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
/// Structured view of a top-level `let` binding.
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
/// Structured view of a `type` alias declaration.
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
/// Structured view of a method declared inside a `trait`.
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
/// Structured view of a `trait` declaration.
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
/// Structured view of a `trait` `impl` declaration.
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
/// Structured view of an `extern` function declaration.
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
/// Package-level declaration view exposed by `QueryView` and `DeclSite`.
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
/// Returns the declared symbol name.
pub fn DeclView::name(self : DeclView) -> String {
  match self {
    Struct(s) => s.name
    TupleStruct(ts) => ts.name
    Enum(e) => e.name
    Fn(f) => f.name
    Const(c) => c.name
    Let(l) => l.name
    TypeAlias(t) => t.name
    Trait(tr) => tr.name
    Impl(im) =>
      if im.method_name.is_empty() {
        im.trait_ref.name
      } else {
        im.method_name
      }
    ExternFunc(ef) => ef.name
  }
}

///|
/// Returns the canonical package path owning this declaration.
pub fn DeclView::pkg(self : DeclView) -> String {
  match self {
    Struct(s) => s.pkg
    TupleStruct(ts) => ts.pkg
    Enum(e) => e.pkg
    Fn(f) => f.pkg
    Const(c) => c.pkg
    Let(l) => l.pkg
    TypeAlias(t) => t.pkg
    Trait(tr) => tr.pkg
    Impl(im) => im.pkg
    ExternFunc(ef) => ef.pkg
  }
}

///|
/// Returns the visibility modifier of this declaration.
pub fn DeclView::vis(self : DeclView) -> Visibility {
  match self {
    Struct(s) => s.vis
    TupleStruct(ts) => ts.vis
    Enum(e) => e.vis
    Fn(f) => f.vis
    Const(c) => c.vis
    Let(l) => l.vis
    TypeAlias(t) => t.vis
    Trait(tr) => tr.vis
    Impl(im) => im.vis
    ExternFunc(ef) => ef.vis
  }
}

///|
/// Returns all attributes attached to this declaration.
pub fn DeclView::attrs(self : DeclView) -> Array[AttrView] {
  match self {
    Struct(s) => s.attrs
    TupleStruct(ts) => ts.attrs
    Enum(e) => e.attrs
    Fn(f) => f.attrs
    Const(c) => c.attrs
    Let(l) => l.attrs
    TypeAlias(t) => t.attrs
    Trait(tr) => tr.attrs
    Impl(im) => im.attrs
    ExternFunc(ef) => ef.attrs
  }
}

///|
/// Returns the source span of this declaration.
pub fn DeclView::span(self : DeclView) -> Span {
  match self {
    Struct(s) => s.span
    TupleStruct(ts) => ts.span
    Enum(e) => e.span
    Fn(f) => f.span
    Const(c) => c.span
    Let(l) => l.span
    TypeAlias(t) => t.span
    Trait(tr) => tr.span
    Impl(im) => im.span
    ExternFunc(ef) => ef.span
  }
}

///|
/// Result of inspecting a nominal ADT through `QueryView::inspect_adt` or
/// `QueryView::lookup_adt_def`, enforcing parametricity
/// (`RejectedSkolem`/`RejectedMeta`) and cross-package encapsulation
/// (`OpaqueSealed`).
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
/// Trait implementation query outcome returned by `TermCtx::has_impl`.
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
/// Generation-stamped affine handle to a pre-elaborated expression in the
/// active `BodyElabCtx` arena.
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
/// Result of elaborating a sub-expression via `TermCtx::elab_expr`.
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
/// Result of resolving a `using`/`given` instance via `TermCtx::lookup_given`.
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
/// Lexical local binding visible at the current elaboration or cursor site.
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
