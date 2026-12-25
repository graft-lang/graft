///|
/// Invocation site handed to `#graft.decl_elab`.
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
/// Returns the invocation span of this `DeclSite`.
pub fn DeclSite::span(self : DeclSite) -> Span {
  match self {
    Attr(span~, ..)
    | ConstExpr(span~, ..)
    | ConstTag(span~, ..)
    | ItemMacro(span~, ..) => span
  }
}

///|
/// Output produced by `#graft.decl_elab`.
#derive(Eq, Debug)
pub(all) enum DeclOut {
  Items(
    items~ : Quote,
    const_meta~ : Array[(String, String)],
    detail~ : String,
    embedded_language~ : String?,
  )
  Replace(Quote)
}

///|
pub extend DeclOut with Eq::{equal, not_equal}

///|
pub extend DeclOut with Debug::{to_repr}

///|
/// Returns an empty `DeclOut`.
pub fn DeclOut::empty() -> DeclOut {
  Items(
    items=Quote::empty(),
    const_meta=[],
    detail="",
    embedded_language=None,
  )
}

///|
/// Constructs a `DeclOut::Items` emitting top-level items and optional metadata.
pub fn DeclOut::items(
  items : Quote,
  const_meta~ : Array[(String, String)] = [],
  detail~ : String = "",
  embedded_language? : String,
) -> DeclOut {
  Items(items~, const_meta~, detail~, embedded_language~)
}

///|
/// Constructs a `DeclOut::Replace` replacing the annotated declaration in-place.
pub fn DeclOut::replace(item : Quote) -> DeclOut {
  Replace(item)
}

///|
/// Invocation site handed to `#graft.body_elab`.
#derive(Eq, Debug)
pub(all) struct BodySite {
  macro_alias : String
  name : String
  fn_sig : FnSigView
  args : Syntax
  body : Syntax
  span : Span
}

///|
pub extend BodySite with Eq::{equal, not_equal}

///|
pub extend BodySite with Debug::{to_repr}

///|
/// Output produced by `#graft.body_elab`. At most one `Replace` or
/// `ReplaceWithHelpers` is allowed per function (`G0704`); `Unchanged`
/// supports unlimited read-only body lints.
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
/// Constructs a `BodyOut::Replace` when `helpers` is empty, or
/// `BodyOut::ReplaceWithHelpers` when companion private helper items are
/// emitted alongside the replaced function body.
pub fn BodyOut::replace(
  body : Quote,
  helpers~ : Array[Quote] = [],
) -> BodyOut {
  if helpers.is_empty() {
    Replace(body)
  } else {
    ReplaceWithHelpers(body~, helpers~)
  }
}

///|
/// Invocation site handed to `#graft.term_elab`.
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
/// Returns the invocation span of this `TermSite`.
pub fn TermSite::span(self : TermSite) -> Span {
  match self {
    Expr(span~, ..) | Tag(span~, ..) => span
  }
}

///|
/// Output produced by `#graft.term_elab`.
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
/// Constructs a `TermOut::Quoted` output.
pub fn TermOut::quote(
  q : Quote,
  ty? : Ty,
  detail~ : String = "",
  embedded_language? : String,
) -> TermOut {
  Quoted(quote=q, ty~, detail~, embedded_language~)
}

///|
/// Constructs a `TermOut::Expr` returning a pre-elaborated expression handle.
pub fn TermOut::expr(id : ExprId) -> TermOut {
  Expr(id)
}

///|
/// Constructs a `TermOut::Recovered` preserving partial IDE metadata and splice
/// holes during tolerant recovery.
pub fn TermOut::recovered(
  fallback_ty? : Ty,
  keep_splices~ : Array[ExprId] = [],
  embedded_language? : String,
) -> TermOut {
  Recovered(fallback_ty~, keep_splices~, embedded_language~)
}

///|
/// Read-only package and type query capability shared by `DeclCtx`, `TermCtx`,
/// and `IdeCtx`. All function fields are private and strictly fixed-positional.
struct QueryView {
  pkg_name_fn : () -> String
  lookup_decl_fn : (String, String) -> DeclView?
  pkg_decls_fn : (String) -> Array[DeclView]
  resolve_type_fn : (Syntax) -> Ty
  inspect_adt_fn : (Ty) -> AdtView
  lookup_adt_def_fn : (TypeRef) -> AdtView
  get_meta_fn : (String, String, String) -> String?
}

///|
/// Returns the canonical name of the package being elaborated.
pub fn QueryView::pkg_name(self : QueryView) -> String {
  (self.pkg_name_fn)()
}

///|
/// Looks up a declaration by `name` in `pkg` (`""` queries the current package).
pub fn QueryView::lookup_decl(
  self : QueryView,
  name : String,
  pkg~ : String = "",
) -> DeclView? {
  (self.lookup_decl_fn)(pkg, name)
}

///|
/// Returns all package declarations, or only those carrying attribute `attr`
/// when `attr` is non-empty.
pub fn QueryView::pkg_decls(
  self : QueryView,
  attr~ : String = "",
) -> Array[DeclView] {
  (self.pkg_decls_fn)(attr)
}

///|
/// Resolves a syntactic type expression against the sealed package environment.
pub fn QueryView::resolve_type(self : QueryView, stx : Syntax) -> Ty {
  (self.resolve_type_fn)(stx)
}

///|
/// Inspects the nominal structure of `ty`, enforcing parametricity and
/// cross-package encapsulation.
pub fn QueryView::inspect_adt(self : QueryView, ty : Ty) -> AdtView {
  (self.inspect_adt_fn)(ty)
}

///|
/// Looks up a schema-level nominal ADT definition by `TypeRef` without
/// requiring instantiated type arguments (preserving generic `type_params` and
/// enforcing cross-package `OpaqueSealed` gates).
pub fn QueryView::lookup_adt_def(self : QueryView, tr : TypeRef) -> AdtView {
  (self.lookup_adt_def_fn)(tr)
}

///|
/// Looks up a compile-time metadata entry by `namespace` and `key` in `pkg`
/// (`""` queries the current package; an alias or full package path queries dependencies).
pub fn QueryView::get_meta(
  self : QueryView,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
) -> String? {
  (self.get_meta_fn)(pkg, ns, key)
}

///|
fn mock_meta_key(pkg : String, ns : String, key : String) -> String {
  "\{pkg}\u{0}\{ns}\u{0}\{key}"
}

///|
fn mock_resolve_simple_ty(raw : String) -> Ty {
  let s = raw.trim().to_owned()
  match s {
    "Unit" => Prim(Unit)
    "Bool" => Prim(Bool)
    "Byte" => Prim(Byte)
    "Char" => Prim(Char)
    "Int16" => Prim(Int16)
    "UInt16" => Prim(UInt16)
    "Int" | "Int32" => Prim(Int)
    "Int64" => Prim(Int64)
    "UInt" | "UInt32" => Prim(UInt)
    "UInt64" => Prim(UInt64)
    "Float" => Prim(Float)
    "Double" => Prim(Double)
    "String" => Prim(String)
    "Bytes" => Prim(Bytes)
    "" => Error
    _ =>
      if s.has_suffix("?") {
        let inner = s.clamped_view(start=0, end=s.length() - 1).to_owned()
        Option(mock_resolve_simple_ty(inner))
      } else {
        Named(TypeRef::new("", s), [])
      }
  }
}

///|
/// Constructs a pure in-memory `QueryView` for `moon test` unit tests.
pub fn QueryView::mock(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[DeclView] = [],
  meta~ : Array[(String, String, String, String)] = [],
  resolve_type? : (Syntax) -> Ty,
  inspect_adt? : (Ty) -> AdtView,
  lookup_adt_def? : (TypeRef) -> AdtView,
  get_meta? : (String, String, String) -> String?,
) -> QueryView {
  let decl_copy = decls.copy()
  let meta_map : Map[String, String] = Map([])
  for entry in meta {
    let epkg = if entry.0.is_empty() { pkg_name } else { entry.0 }
    meta_map[mock_meta_key(epkg, entry.1, entry.2)] = entry.3
  }
  let lookup_decl_fn = fn(pkg : String, name : String) -> DeclView? {
    for d in decl_copy {
      if d.name() == name && (pkg.is_empty() || d.pkg() == pkg) {
        return Some(d)
      }
    }
    None
  }
  let pkg_decls_fn = fn(attr : String) -> Array[DeclView] {
    if attr.is_empty() {
      return decl_copy.copy()
    }
    let out : Array[DeclView] = []
    for d in decl_copy {
      if find_attr(d.attrs(), attr) is Some(_) {
        out.push(d)
      }
    }
    out
  }
  let resolve_type_fn = match resolve_type {
    Some(f) => f
    None => fn(stx : Syntax) -> Ty { mock_resolve_simple_ty(stx.raw) }
  }
  let lookup_adt_def_fn = match lookup_adt_def {
    Some(f) => f
    None =>
      fn(tr : TypeRef) -> AdtView {
        match lookup_decl_fn(tr.pkg, tr.name) {
          Some(Struct(s)) => Struct(s)
          Some(TupleStruct(ts)) => TupleStruct(ts)
          Some(Enum(e)) => Enum(e)
          _ => NotFound(tr)
        }
      }
  }
  let inspect_adt_fn = match inspect_adt {
    Some(f) => f
    None =>
      fn(ty : Ty) -> AdtView {
        match ty {
          Meta(id~) => RejectedMeta(id)
          Skolem(name~, ..) | Param(name) => RejectedSkolem(name)
          Named(tr, _) => lookup_adt_def_fn(tr)
          _ => NotFound(TypeRef::new("", ty.to_source()))
        }
      }
  }
  let get_meta_fn = match get_meta {
    Some(f) => f
    None =>
      fn(pkg : String, ns : String, key : String) -> String? {
        let target_pkg = if pkg.is_empty() { pkg_name } else { pkg }
        match meta_map.get(mock_meta_key(target_pkg, ns, key)) {
          Some(v) => Some(v)
          None =>
            if !pkg.is_empty() {
              let suffix = "/\{pkg}\u{0}\{ns}\u{0}\{key}"
              for mk, mv in meta_map {
                if mk.has_suffix(suffix) {
                  return Some(mv)
                }
              }
              None
            } else {
              None
            }
        }
      }
  }
  {
    pkg_name_fn: fn() { pkg_name },
    lookup_decl_fn,
    pkg_decls_fn,
    resolve_type_fn,
    inspect_adt_fn,
    lookup_adt_def_fn,
    get_meta_fn,
  }
}

///|
/// Capability context handed to `#graft.decl_elab` (Pass 1b pre-seal).
struct DeclCtx {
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
/// Returns the underlying `QueryView`.
pub fn DeclCtx::query(self : DeclCtx) -> QueryView {
  self.query_view
}

///|
pub fn DeclCtx::pkg_name(self : DeclCtx) -> String {
  self.query_view.pkg_name()
}

///|
pub fn DeclCtx::lookup_decl(
  self : DeclCtx,
  name : String,
  pkg~ : String = "",
) -> DeclView? {
  self.query_view.lookup_decl(name, pkg~)
}

///|
pub fn DeclCtx::pkg_decls(
  self : DeclCtx,
  attr~ : String = "",
) -> Array[DeclView] {
  self.query_view.pkg_decls(attr~)
}

///|
pub fn DeclCtx::resolve_type(self : DeclCtx, stx : Syntax) -> Ty {
  self.query_view.resolve_type(stx)
}

///|
pub fn DeclCtx::inspect_adt(self : DeclCtx, ty : Ty) -> AdtView {
  self.query_view.inspect_adt(ty)
}

///|
/// Looks up a schema-level nominal ADT definition without requiring type arguments.
pub fn DeclCtx::lookup_adt_def(self : DeclCtx, tr : TypeRef) -> AdtView {
  self.query_view.lookup_adt_def(tr)
}

///|
/// Looks up a compile-time metadata entry by `ns` and `key` in `pkg`
/// (`""` queries the current package; an alias or full package path queries dependencies).
pub fn DeclCtx::get_meta(
  self : DeclCtx,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
) -> String? {
  self.query_view.get_meta(ns~, key~, pkg~)
}

///|
/// Stores a compile-time metadata entry under `(ns, key)` for the
/// current package (visible to subsequent waves and persisted to `.gmbti`).
pub fn DeclCtx::put_meta(
  self : DeclCtx,
  ns~ : String,
  key~ : String,
  value~ : String,
) -> Unit {
  (self.put_meta_fn)(ns, key, value)
}

///|
/// Allocates a fresh hygiene scope for local bindings in emitted quotes.
pub fn DeclCtx::fresh_scope(self : DeclCtx) -> ScopeId {
  (self.fresh_scope_fn)()
}

///|
/// Emits a structured diagnostic without necessarily aborting expansion.
pub fn DeclCtx::emit_diag(self : DeclCtx, diag : Diag) -> Unit {
  (self.emit_diag_fn)(diag)
}

///|
/// Records a hover tooltip in the elaborator's IDE info tree.
pub fn DeclCtx::record_hover(self : DeclCtx, tip : HoverTip) -> Unit {
  (self.record_hover_fn)(tip)
}

///|
/// Records a declarative symbol reference for go-to-definition.
pub fn DeclCtx::record_symref(self : DeclCtx, sym : SymbolRef) -> Unit {
  (self.record_symref_fn)(sym)
}

///|
/// Records a semantic highlighting token.
pub fn DeclCtx::record_semtok(self : DeclCtx, tok : SemanticToken) -> Unit {
  (self.record_semtok_fn)(tok)
}

///|
/// Defers this declaration macro to a subsequent expansion wave until
/// `type_name` becomes visible in the package environment.
pub fn[T] DeclCtx::postpone_on_type(
  self : DeclCtx,
  type_name : String,
  span~ : Span = Span::empty(),
  reason~ : String = "",
) -> T raise ElabFail {
  (self.postpone_on_type_fn)(type_name, span, reason)
  raise ElabFail::PostponedType(type_name, span, reason)
}

///|
/// Defers this declaration macro to a subsequent expansion wave until
/// metadata `(ns, key)` in `pkg` (`""` for current package) is registered.
pub fn[T] DeclCtx::postpone_on_meta(
  self : DeclCtx,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
  span~ : Span = Span::empty(),
  reason~ : String = "",
) -> T raise ElabFail {
  (self.postpone_on_meta_fn)(pkg, ns, key, span, reason)
  raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
}

///|
/// Aborts declaration elaboration with an error-severity `Diag`.
pub fn[T] DeclCtx::fail(
  _self : DeclCtx,
  message : String,
  span~ : Span = Span::empty(),
) -> T raise ElabFail {
  raise ElabFail::Failed(Diag::error(message, span~))
}

///|
/// Constructs a pure in-memory `DeclCtx` for `moon test` unit tests.
pub fn DeclCtx::mock(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[DeclView] = [],
  meta~ : Array[(String, String, String, String)] = [],
  query? : QueryView,
  diags? : Array[Diag],
  hovers? : Array[HoverTip],
  symrefs? : Array[SymbolRef],
  semtoks? : Array[SemanticToken],
  put_meta? : (String, String, String) -> Unit,
) -> DeclCtx {
  let shared_meta : Map[String, String] = Map([])
  for entry in meta {
    let epkg = if entry.0.is_empty() { pkg_name } else { entry.0 }
    shared_meta[mock_meta_key(epkg, entry.1, entry.2)] = entry.3
  }
  let qv = match query {
    Some(q) => q
    None =>
      QueryView::mock(
        pkg_name~,
        decls~,
        get_meta=fn(pkg : String, ns : String, key : String) -> String? {
          let target_pkg = if pkg.is_empty() { pkg_name } else { pkg }
          match shared_meta.get(mock_meta_key(target_pkg, ns, key)) {
            Some(v) => Some(v)
            None =>
              if !pkg.is_empty() {
                let suffix = "/\{pkg}\u{0}\{ns}\u{0}\{key}"
                for mk, mv in shared_meta {
                  if mk.has_suffix(suffix) {
                    return Some(mv)
                  }
                }
                None
              } else {
                None
              }
          }
        },
      )
  }
  let mut next_scope = 1
  {
    query_view: qv,
    fresh_scope_fn: fn() -> ScopeId {
      let id = next_scope
      next_scope = next_scope + 1
      { raw: id, }
    },
    emit_diag_fn: fn(d : Diag) -> Unit {
      match diags {
        Some(arr) => arr.push(d)
        None => ()
      }
    },
    record_hover_fn: fn(h : HoverTip) -> Unit {
      match hovers {
        Some(arr) => arr.push(h)
        None => ()
      }
    },
    record_symref_fn: fn(s : SymbolRef) -> Unit {
      match symrefs {
        Some(arr) => arr.push(s)
        None => ()
      }
    },
    record_semtok_fn: fn(t : SemanticToken) -> Unit {
      match semtoks {
        Some(arr) => arr.push(t)
        None => ()
      }
    },
    postpone_on_type_fn: fn(
      type_name : String,
      span : Span,
      reason : String,
    ) -> Unit raise ElabFail {
      raise ElabFail::PostponedType(type_name, span, reason)
    },
    put_meta_fn: fn(ns : String, key : String, value : String) -> Unit {
      shared_meta[mock_meta_key(pkg_name, ns, key)] = value
      match put_meta {
        Some(f) => f(ns, key, value)
        None => ()
      }
    },
    postpone_on_meta_fn: fn(
      pkg : String,
      ns : String,
      key : String,
      span : Span,
      reason : String,
    ) -> Unit raise ElabFail {
      raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
    },
  }
}

///|
/// Transactional body-scoped capability context handed to `#graft.body_elab`
/// and `#graft.term_elab` (Pass 4). All function fields are private and
/// strictly fixed-positional.
struct TermCtx {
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
  inspect_expr_fn : (ExprId) -> ExprView raise ElabFail
  inspect_pat_fn : (PatId) -> PatView raise ElabFail
  free_vars_fn : (ExprId) -> Array[FreeVar] raise ElabFail
  expr_effects_fn : (ExprId) -> ExprEffects raise ElabFail
  expr_info_fn : (ExprId) -> ElabExpr raise ElabFail
  postpone_on_meta_fn : (String, String, String, Span, String) -> Unit raise ElabFail
}

///|
/// Returns the underlying `QueryView`.
pub fn TermCtx::query(self : TermCtx) -> QueryView {
  self.query_view
}

///|
pub fn TermCtx::pkg_name(self : TermCtx) -> String {
  self.query_view.pkg_name()
}

///|
pub fn TermCtx::lookup_decl(
  self : TermCtx,
  name : String,
  pkg~ : String = "",
) -> DeclView? {
  self.query_view.lookup_decl(name, pkg~)
}

///|
pub fn TermCtx::pkg_decls(
  self : TermCtx,
  attr~ : String = "",
) -> Array[DeclView] {
  self.query_view.pkg_decls(attr~)
}

///|
pub fn TermCtx::resolve_type(self : TermCtx, stx : Syntax) -> Ty {
  self.query_view.resolve_type(stx)
}

///|
pub fn TermCtx::inspect_adt(self : TermCtx, ty : Ty) -> AdtView {
  self.query_view.inspect_adt(ty)
}

///|
/// Looks up a schema-level nominal ADT definition without requiring type arguments.
pub fn TermCtx::lookup_adt_def(self : TermCtx, tr : TypeRef) -> AdtView {
  self.query_view.lookup_adt_def(tr)
}

///|
/// Looks up a compile-time metadata entry by `ns` and `key` in `pkg`
/// (`""` queries the current package; an alias or full package path queries dependencies).
pub fn TermCtx::get_meta(
  self : TermCtx,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
) -> String? {
  self.query_view.get_meta(ns~, key~, pkg~)
}

///|
/// Returns the bidirectional expected type at the invocation site, if known.
pub fn TermCtx::expected_ty(self : TermCtx) -> Ty? {
  (self.expected_ty_fn)()
}

///|
/// Returns the persistent outer result metavariable ID pre-allocated for this
/// invocation site before its entry checkpoint.
pub fn TermCtx::result_meta(self : TermCtx) -> Int {
  (self.result_meta_fn)()
}

///|
/// Elaborates a syntactic sub-expression in the caller's lexical and hygiene
/// scope, optionally pushing `expected` downward.
pub fn TermCtx::elab_expr(
  self : TermCtx,
  stx : Syntax,
  expected? : Ty,
) -> ElabExpr raise ElabFail {
  (self.elab_expr_fn)(stx, expected)
}

///|
/// Elaborates a syntactic type expression in the active body scope.
pub fn TermCtx::elab_type(self : TermCtx, stx : Syntax) -> Ty raise ElabFail {
  (self.elab_type_fn)(stx)
}

///|
/// Allocates a fresh unification metavariable with optional diagnostic `hint`.
pub fn TermCtx::fresh_meta(self : TermCtx, hint~ : String = "") -> Ty {
  (self.fresh_meta_fn)(hint)
}

///|
/// Recursively substitutes all solved metavariables inside `ty`.
pub fn TermCtx::zonk(self : TermCtx, ty : Ty) -> Ty {
  (self.zonk_fn)(ty)
}

///|
/// Unifies `a` and `b`, raising `ElabFail::Failed` anchored at `span` on
/// mismatch.
pub fn TermCtx::unify(
  self : TermCtx,
  a : Ty,
  b : Ty,
  span~ : Span = Span::empty(),
) -> Unit raise ElabFail {
  (self.unify_fn)(a, b, span)
}

///|
/// Attempts to unify `a` and `b` transactionally, returning `false` without
/// mutating state on failure.
pub fn TermCtx::try_unify(self : TermCtx, a : Ty, b : Ty) -> Bool {
  (self.try_unify_fn)(a, b)
}

///|
/// Returns local lexical bindings visible at the invocation site.
pub fn TermCtx::locals(self : TermCtx) -> Array[LocalBinding] {
  (self.locals_fn)()
}

///|
/// Searches the current lexical `using`/`given` environment for `ty`.
pub fn TermCtx::lookup_given(self : TermCtx, ty : Ty) -> GivenLookup {
  (self.lookup_given_fn)(ty)
}

///|
/// Checks whether `ty` implements `tr` in the sealed package environment.
pub fn TermCtx::has_impl(self : TermCtx, ty : Ty, tr : TraitRef) -> ImplStatus {
  (self.has_impl_fn)(ty, tr)
}

///|
/// Allocates an error-recovery expression node with optional fallback type.
pub fn TermCtx::error_expr(
  self : TermCtx,
  ty? : Ty,
  span~ : Span = Span::empty(),
) -> ExprId {
  (self.error_expr_fn)(ty, span)
}

///|
/// Explicitly discards an unused affine `ExprId` (failing if it owns pending
/// holes).
pub fn TermCtx::discard_expr(
  self : TermCtx,
  id : ExprId,
) -> Unit raise ElabFail {
  (self.discard_expr_fn)(id)
}

///|
/// Unfolds one semantic level of an elaborated expression handle.
/// Idempotent: calling `inspect_expr` multiple times on the same `ExprId`
/// returns identical child `ExprId` handles. Raises `ElabFail::StaleHandle`
/// on rolled-back or cross-body handles.
pub fn TermCtx::inspect_expr(
  self : TermCtx,
  id : ExprId,
) -> ExprView raise ElabFail {
  (self.inspect_expr_fn)(id)
}

///|
/// Reflects an elaborated pattern handle into a structured recursive `PatView`.
/// Raises `ElabFail::StaleHandle` on rolled-back or cross-body pattern handles.
pub fn TermCtx::inspect_pat(
  self : TermCtx,
  id : PatId,
) -> PatView raise ElabFail {
  (self.inspect_pat_fn)(id)
}

///|
/// Collects all free variables (outer locals/params and package globals)
/// referenced anywhere in `id`, distinguishing reads (`is_read`) vs writes
/// (`is_mutated`), mutability (`mutable`), and locals vs globals (`is_local`).
/// Traverses the complete internal CoreIR including `Other` forms.
pub fn TermCtx::free_vars(
  self : TermCtx,
  id : ExprId,
) -> Array[FreeVar] raise ElabFail {
  (self.free_vars_fn)(id)
}

///|
/// Returns the unclosed control-flow effects inside `id` (`return`,
/// `break`/`continue`, `raise`, `async`).
pub fn TermCtx::expr_effects(
  self : TermCtx,
  id : ExprId,
) -> ExprEffects raise ElabFail {
  (self.expr_effects_fn)(id)
}

///|
/// Returns freshly zonked metadata (`ty`, `span`, `is_postponed`) for a live `ExprId`.
pub fn TermCtx::expr_info(
  self : TermCtx,
  id : ExprId,
) -> ElabExpr raise ElabFail {
  (self.expr_info_fn)(id)
}

///|
/// Allocates a fresh hygiene scope for local bindings in emitted quotes.
pub fn TermCtx::fresh_scope(self : TermCtx) -> ScopeId {
  (self.fresh_scope_fn)()
}

///|
/// Emits a structured diagnostic scoped to the current transaction.
pub fn TermCtx::emit_diag(self : TermCtx, diag : Diag) -> Unit {
  (self.emit_diag_fn)(diag)
}

///|
/// Records a hover tooltip scoped to the current transaction.
pub fn TermCtx::record_hover(self : TermCtx, tip : HoverTip) -> Unit {
  (self.record_hover_fn)(tip)
}

///|
/// Records a declarative symbol reference scoped to the current transaction.
pub fn TermCtx::record_symref(self : TermCtx, sym : SymbolRef) -> Unit {
  (self.record_symref_fn)(sym)
}

///|
/// Records a semantic highlighting token scoped to the current transaction.
pub fn TermCtx::record_semtok(self : TermCtx, tok : SemanticToken) -> Unit {
  (self.record_semtok_fn)(tok)
}

///|
/// Executes `f` inside a transactional checkpoint, committing on normal return
/// and rolling back atomically on any raised `ElabFail`.
pub fn[T] TermCtx::with_checkpoint(
  self : TermCtx,
  f : () -> T raise ElabFail,
) -> T raise ElabFail {
  let cp = (self.checkpoint_fn)()
  errdefer (self.rollback_fn)(cp)
  let res = f()
  (self.commit_fn)(cp)
  res
}

///|
/// Speculatively executes `f` inside a checkpoint: commits and returns
/// `Some(res)` on success; catches ONLY `ElabFail::Failed(_)` (rolling back and
/// returning `None`); rolls back and explicitly re-raises `Postponed` and
/// `StaleHandle`.
pub fn[T] TermCtx::try_speculate(
  self : TermCtx,
  f : () -> T raise ElabFail,
) -> T? raise ElabFail {
  let cp = (self.checkpoint_fn)()
  try {
    let res = f()
    (self.commit_fn)(cp)
    Some(res)
  } catch {
    ElabFail::Failed(_) => {
      (self.rollback_fn)(cp)
      None
    }
    ElabFail::Postponed(cond, known_ty, span, reason) => {
      (self.rollback_fn)(cp)
      raise ElabFail::Postponed(cond, known_ty, span, reason)
    }
    ElabFail::PostponedType(type_name, span, reason) => {
      (self.rollback_fn)(cp)
      raise ElabFail::PostponedType(type_name, span, reason)
    }
    ElabFail::PostponedMeta(pkg, ns, key, span, reason) => {
      (self.rollback_fn)(cp)
      raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
    }
    ElabFail::StaleHandle(msg) => {
      (self.rollback_fn)(cp)
      raise ElabFail::StaleHandle(msg)
    }
  }
}

///|
/// Atomically rolls back the current invocation and postpones re-execution
/// until `cond` wakes, optionally committing `known_ty` to the suspended hole.
pub fn[T] TermCtx::postpone_on(
  self : TermCtx,
  cond : WakeCond,
  known_ty? : Ty,
  span~ : Span = Span::empty(),
  reason~ : String = "",
) -> T raise ElabFail {
  (self.postpone_fn)(cond, known_ty, span, reason)
  raise ElabFail::Postponed(cond, known_ty, span, reason)
}

///|
/// Atomically rolls back the current invocation and postpones until metadata
/// `(ns, key)` in `pkg` (`""` for current package) is available.
pub fn[T] TermCtx::postpone_on_meta(
  self : TermCtx,
  ns~ : String,
  key~ : String,
  pkg~ : String = "",
  span~ : Span = Span::empty(),
  reason~ : String = "",
) -> T raise ElabFail {
  (self.postpone_on_meta_fn)(pkg, ns, key, span, reason)
  raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
}

///|
/// Aborts term elaboration with an error-severity `Diag`.
pub fn[T] TermCtx::fail(
  _self : TermCtx,
  message : String,
  span~ : Span = Span::empty(),
) -> T raise ElabFail {
  raise ElabFail::Failed(Diag::error(message, span~))
}

///|
priv struct MockCheckpoint {
  id : Int
  meta_count : Int
  solved_snapshot : Array[(Int, Ty)]
  expr_len : Int
  diag_len : Int
  hover_len : Int
  symref_len : Int
  semtok_len : Int
}

///|
fn mock_zonk_ty(ty : Ty, solved : Map[Int, Ty]) -> Ty {
  match ty {
    Meta(id~) =>
      match solved.get(id) {
        Some(next) => mock_zonk_ty(next, solved)
        None => ty
      }
    Named(tr, args) => Named(tr, args.map(fn(a) { mock_zonk_ty(a, solved) }))
    Option(inner) => Option(mock_zonk_ty(inner, solved))
    Tuple(elems) => Tuple(elems.map(fn(e) { mock_zonk_ty(e, solved) }))
    NamedTuple(fields) =>
      NamedTuple(fields.map(fn(f) { (f.0, mock_zonk_ty(f.1, solved)) }))
    Arrow(params~, using_tys~, ret~, err~, is_async~, is_nocancel~) => {
      let z_err = match err {
        RaiseTy(e) => RaiseTy(mock_zonk_ty(e, solved))
        RaisePolyTy(e) => RaisePolyTy(mock_zonk_ty(e, solved))
        _ => err
      }
      Arrow(
        params=params.map(fn(p) { mock_zonk_ty(p, solved) }),
        using_tys=using_tys.map(fn(u) { mock_zonk_ty(u, solved) }),
        ret=mock_zonk_ty(ret, solved),
        err=z_err,
        is_async~,
        is_nocancel~,
      )
    }
    _ => ty
  }
}

///|
fn mock_unify_ty(a : Ty, b : Ty, solved : Map[Int, Ty]) -> Bool {
  let za = mock_zonk_ty(a, solved)
  let zb = mock_zonk_ty(b, solved)
  if za == zb {
    return true
  }
  match (za, zb) {
    (Meta(id~), other) => {
      if other.collect_metas().contains(id) {
        return false
      }
      solved[id] = other
      true
    }
    (other, Meta(id~)) => {
      if other.collect_metas().contains(id) {
        return false
      }
      solved[id] = other
      true
    }
    (Option(x), Option(y)) => mock_unify_ty(x, y, solved)
    (Named(t1, a1), Named(t2, a2)) => {
      if t1 != t2 || a1.length() != a2.length() {
        return false
      }
      for i in 0..<a1.length() {
        if !mock_unify_ty(a1[i], a2[i], solved) {
          return false
        }
      }
      true
    }
    (Tuple(e1), Tuple(e2)) => {
      if e1.length() != e2.length() {
        return false
      }
      for i in 0..<e1.length() {
        if !mock_unify_ty(e1[i], e2[i], solved) {
          return false
        }
      }
      true
    }
    (NamedTuple(f1), NamedTuple(f2)) => {
      if f1.length() != f2.length() {
        return false
      }
      for i in 0..<f1.length() {
        if f1[i].0 != f2[i].0 || !mock_unify_ty(f1[i].1, f2[i].1, solved) {
          return false
        }
      }
      true
    }
    (
      Arrow(
        params=p1,
        using_tys=u1,
        ret=r1,
        err=e1,
        is_async=a1,
        is_nocancel=nc1,
      ),
      Arrow(
        params=p2,
        using_tys=u2,
        ret=r2,
        err=e2,
        is_async=a2,
        is_nocancel=nc2,
      ),
    ) => {
      if a1 != a2 ||
        nc1 != nc2 ||
        p1.length() != p2.length() ||
        u1.length() != u2.length() {
        return false
      }
      for i in 0..<p1.length() {
        if !mock_unify_ty(p1[i], p2[i], solved) {
          return false
        }
      }
      for i in 0..<u1.length() {
        if !mock_unify_ty(u1[i], u2[i], solved) {
          return false
        }
      }
      if !mock_unify_ty(r1, r2, solved) {
        return false
      }
      match (e1, e2) {
        (RaiseTy(et1), RaiseTy(et2)) => mock_unify_ty(et1, et2, solved)
        (RaisePolyTy(et1), RaisePolyTy(et2)) => mock_unify_ty(et1, et2, solved)
        _ => e1 == e2
      }
    }
    _ => false
  }
}

///|
fn snapshot_solved_map(solved : Map[Int, Ty]) -> Array[(Int, Ty)] {
  let out : Array[(Int, Ty)] = []
  for k, v in solved {
    out.push((k, v))
  }
  out
}

///|
fn restore_solved_map(solved : Map[Int, Ty], snap : Array[(Int, Ty)]) -> Unit {
  solved.clear()
  for pair in snap {
    solved[pair.0] = pair.1
  }
}

///|
fn[T] truncate_array_to(arr : Array[T]?, target_len : Int) -> Unit {
  match arr {
    Some(xs) =>
      while xs.length() > target_len {
        let _ = xs.pop()
      }
    None => ()
  }
}

///|
fn infer_mock_expr_ty(stx : Syntax, expected : Ty?) -> Ty {
  match stx.as_str_lit() {
    Some(_) => Prim(String)
    None =>
      match stx.as_bool_lit() {
        Some(_) => Prim(Bool)
        None =>
          match stx.as_int_lit() {
            Some(_) => Prim(Int)
            None =>
              if stx.raw.trim() == "()" {
                Prim(Unit)
              } else {
                expected.unwrap_or(Error)
              }
          }
      }
  }
}

///|
/// Constructs a pure in-memory transactional `TermCtx` for `moon test` unit
/// tests, complete with metavariable unification, checkpoint/rollback,
/// expression reflection, and side-effect recording.
pub fn TermCtx::mock(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[DeclView] = [],
  meta~ : Array[(String, String, String, String)] = [],
  query? : QueryView,
  expected_ty? : Ty,
  locals~ : Array[LocalBinding] = [],
  elab_expr? : (Syntax, Ty?) -> ElabExpr raise ElabFail,
  elab_type? : (Syntax) -> Ty raise ElabFail,
  lookup_given? : (Ty) -> GivenLookup,
  has_impl? : (Ty, TraitRef) -> ImplStatus,
  inspect_expr? : (ExprId) -> ExprView raise ElabFail,
  inspect_pat? : (PatId) -> PatView raise ElabFail,
  free_vars? : (ExprId) -> Array[FreeVar] raise ElabFail,
  expr_effects? : (ExprId) -> ExprEffects raise ElabFail,
  expr_info? : (ExprId) -> ElabExpr raise ElabFail,
  diags? : Array[Diag],
  hovers? : Array[HoverTip],
  symrefs? : Array[SymbolRef],
  semtoks? : Array[SemanticToken],
) -> TermCtx {
  let qv = match query {
    Some(q) => q
    None => QueryView::mock(pkg_name~, decls~, meta~)
  }
  let local_copy = locals.copy()
  let mut next_scope = 1
  let mut next_meta = 1
  let mut next_cp = 1
  let solved : Map[Int, Ty] = Map([])
  let cps : Array[MockCheckpoint] = []
  let mock_exprs : Array[ElabExpr] = []
  let mock_views : Array[ExprView] = []
  let mock_free_vars : Array[Array[FreeVar]] = []
  let mock_slot_gen : Array[Int] = []
  let alloc_mock_id = fn() -> ExprId {
    let idx = mock_exprs.length()
    let sgen = if idx < mock_slot_gen.length() {
      mock_slot_gen[idx]
    } else {
      mock_slot_gen.push(0)
      0
    }
    { index: idx, slot_gen: sgen, body_gen: 0, }
  }
  let check_mock_live = fn(id : ExprId) -> Int raise ElabFail {
    if id.index < 0 ||
      id.index >= mock_exprs.length() ||
      id.body_gen != 0 ||
      id.slot_gen != mock_slot_gen[id.index] {
      raise ElabFail::StaleHandle("stale or invalid ExprId")
    }
    id.index
  }
  let has_custom_elab = elab_expr is Some(_)
  let elab_expr_fn = match elab_expr {
    Some(f) => f
    None =>
      fn(stx : Syntax, exp : Ty?) -> ElabExpr raise ElabFail {
        if stx.raw.trim().is_empty() {
          raise ElabFail::error("empty expression", span=stx.span)
        }
        let expr_id = alloc_mock_id()
        let trimmed = stx.raw.trim().to_owned()
        let (ty, view, fvs) : (Ty, ExprView, Array[FreeVar]) = match
          stx.as_str_lit() {
          Some(s) => (Prim(String), Lit(String(s)), [])
          None =>
            match stx.as_bool_lit() {
              Some(b) => (Prim(Bool), Lit(Bool(b)), [])
              None =>
                match stx.as_int_lit() {
                  Some(n) => (Prim(Int), Lit(Int(n, raw=trimmed)), [])
                  None =>
                    if trimmed == "()" {
                      (Prim(Unit), Lit(Unit), [])
                    } else {
                      match stx.as_ident() {
                        Some(id) if id.pkg is None => {
                          let mut found : (Int, LocalBinding)? = None
                          for i, b in local_copy {
                            if b.name == id.name {
                              found = Some((i, b))
                              break
                            }
                          }
                          match found {
                            Some((i, b)) => {
                              let lid : LocalId = { raw: i + 1, name: b.name, }
                              let fv : FreeVar = {
                                id: Some(lid),
                                pkg: "",
                                name: b.name,
                                ty: b.ty,
                                mutable: b.mutable,
                                is_read: true,
                                is_mutated: false,
                                is_local: true,
                                is_fn: false,
                                span: stx.span,
                              }
                              (
                                b.ty,
                                Ident(Local(id=lid, mutable=b.mutable)),
                                [fv],
                              )
                            }
                            None => {
                              let t = infer_mock_expr_ty(stx, exp)
                              let fv : FreeVar = {
                                id: None,
                                pkg: pkg_name,
                                name: id.name,
                                ty: t,
                                mutable: false,
                                is_read: true,
                                is_mutated: false,
                                is_local: false,
                                is_fn: false,
                                span: stx.span,
                              }
                              (
                                t,
                                Ident(Global(pkg=pkg_name, name=id.name)),
                                [fv],
                              )
                            }
                          }
                        }
                        Some(id) => {
                          let p = id.pkg.unwrap_or("")
                          let t = infer_mock_expr_ty(stx, exp)
                          let fv : FreeVar = {
                            id: None,
                            pkg: p,
                            name: id.name,
                            ty: t,
                            mutable: false,
                            is_read: true,
                            is_mutated: false,
                            is_local: false,
                            is_fn: false,
                            span: stx.span,
                          }
                          (t, Ident(Global(pkg=p, name=id.name)), [fv])
                        }
                        None => {
                          let t = infer_mock_expr_ty(stx, exp)
                          (t, Other(kind="Mock", id=expr_id), [])
                        }
                      }
                    }
                }
            }
        }
        let elab_res : ElabExpr = {
          id: expr_id,
          ty,
          span: stx.span,
          is_postponed: false,
        }
        mock_exprs.push(elab_res)
        mock_views.push(view)
        mock_free_vars.push(fvs)
        elab_res
      }
  }
  let elab_type_fn = match elab_type {
    Some(f) => f
    None =>
      fn(stx : Syntax) -> Ty raise ElabFail {
        if stx.raw.trim().is_empty() {
          raise ElabFail::error("empty type", span=stx.span)
        }
        qv.resolve_type(stx)
      }
  }
  let lookup_given_fn = match lookup_given {
    Some(f) => f
    None => fn(_ty : Ty) -> GivenLookup { NotFound }
  }
  let has_impl_fn = match has_impl {
    Some(f) => f
    None => fn(_ty : Ty, _tr : TraitRef) -> ImplStatus { NotFound }
  }
  let inspect_expr_fn = match inspect_expr {
    Some(f) => f
    None =>
      fn(id : ExprId) -> ExprView raise ElabFail {
        let idx = check_mock_live(id)
        mock_views[idx]
      }
  }
  let inspect_pat_fn = match inspect_pat {
    Some(f) => f
    None =>
      fn(_id : PatId) -> PatView raise ElabFail {
        raise ElabFail::StaleHandle("no mock pattern registered for PatId")
      }
  }
  let free_vars_fn = match free_vars {
    Some(f) => f
    None =>
      fn(id : ExprId) -> Array[FreeVar] raise ElabFail {
        let idx = check_mock_live(id)
        mock_free_vars[idx].map(fn(fv) {
          { ..fv, ty: mock_zonk_ty(fv.ty, solved) }
        })
      }
  }
  let expr_effects_fn = match expr_effects {
    Some(f) => f
    None =>
      fn(id : ExprId) -> ExprEffects raise ElabFail {
        let _ = check_mock_live(id)
        ExprEffects::none()
      }
  }
  let expr_info_fn = match expr_info {
    Some(f) => f
    None =>
      fn(id : ExprId) -> ElabExpr raise ElabFail {
        let idx = check_mock_live(id)
        let e = mock_exprs[idx]
        { ..e, ty: mock_zonk_ty(e.ty, solved) }
      }
  }
  {
    query_view: qv,
    expected_ty_fn: fn() { expected_ty },
    result_meta_fn: fn() { 0 },
    elab_expr_fn,
    elab_type_fn,
    fresh_meta_fn: fn(_hint : String) -> Ty {
      let id = next_meta
      next_meta = next_meta + 1
      Meta(id~)
    },
    zonk_fn: fn(ty : Ty) -> Ty { mock_zonk_ty(ty, solved) },
    unify_fn: fn(a : Ty, b : Ty, span : Span) -> Unit raise ElabFail {
      let snap = snapshot_solved_map(solved)
      if !mock_unify_ty(a, b, solved) {
        restore_solved_map(solved, snap)
        raise ElabFail::Failed(
          Diag::error(
            "type mismatch: cannot unify \{a.to_source()} with \{b.to_source()}",
            span~,
          ),
        )
      }
    },
    try_unify_fn: fn(a : Ty, b : Ty) -> Bool {
      let snap = snapshot_solved_map(solved)
      if mock_unify_ty(a, b, solved) {
        true
      } else {
        restore_solved_map(solved, snap)
        false
      }
    },
    checkpoint_fn: fn() -> Int {
      let id = next_cp
      next_cp = next_cp + 1
      cps.push(
        {
          id,
          meta_count: next_meta,
          solved_snapshot: snapshot_solved_map(solved),
          expr_len: mock_exprs.length(),
          diag_len: match diags {
            Some(a) => a.length()
            None => 0
          },
          hover_len: match hovers {
            Some(a) => a.length()
            None => 0
          },
          symref_len: match symrefs {
            Some(a) => a.length()
            None => 0
          },
          semtok_len: match semtoks {
            Some(a) => a.length()
            None => 0
          },
        },
      )
      id
    },
    commit_fn: fn(cp_id : Int) -> Unit {
      while !cps.is_empty() {
        let top = cps.pop().unwrap()
        if top.id == cp_id {
          break
        }
      }
    },
    rollback_fn: fn(cp_id : Int) -> Unit {
      while !cps.is_empty() {
        let top = cps.pop().unwrap()
        next_meta = top.meta_count
        restore_solved_map(solved, top.solved_snapshot)
        while mock_exprs.length() > top.expr_len {
          let dropped_idx = mock_exprs.length() - 1
          let _ = mock_exprs.pop()
          let _ = mock_views.pop()
          let _ = mock_free_vars.pop()
          mock_slot_gen[dropped_idx] = mock_slot_gen[dropped_idx] + 1
        }
        truncate_array_to(diags, top.diag_len)
        truncate_array_to(hovers, top.hover_len)
        truncate_array_to(symrefs, top.symref_len)
        truncate_array_to(semtoks, top.semtok_len)
        if top.id == cp_id {
          break
        }
      }
    },
    postpone_fn: fn(
      cond : WakeCond,
      known_ty : Ty?,
      span : Span,
      reason : String,
    ) -> Unit raise ElabFail {
      raise ElabFail::Postponed(cond, known_ty, span, reason)
    },
    locals_fn: fn() { local_copy.copy() },
    lookup_given_fn,
    has_impl_fn,
    error_expr_fn: fn(ty : Ty?, span : Span) -> ExprId {
      let expr_id = alloc_mock_id()
      mock_exprs.push(
        { id: expr_id, ty: ty.unwrap_or(Error), span, is_postponed: false },
      )
      mock_views.push(Other(kind="Error", id=expr_id))
      mock_free_vars.push([])
      expr_id
    },
    discard_expr_fn: fn(id : ExprId) -> Unit raise ElabFail {
      if has_custom_elab {
        if id.index < 0 {
          raise ElabFail::StaleHandle("invalid ExprId")
        }
      } else {
        let _ = check_mock_live(id)
      }
    },
    fresh_scope_fn: fn() -> ScopeId {
      let id = next_scope
      next_scope = next_scope + 1
      { raw: id, }
    },
    emit_diag_fn: fn(d : Diag) -> Unit {
      match diags {
        Some(arr) => arr.push(d)
        None => ()
      }
    },
    record_hover_fn: fn(h : HoverTip) -> Unit {
      match hovers {
        Some(arr) => arr.push(h)
        None => ()
      }
    },
    record_symref_fn: fn(s : SymbolRef) -> Unit {
      match symrefs {
        Some(arr) => arr.push(s)
        None => ()
      }
    },
    record_semtok_fn: fn(t : SemanticToken) -> Unit {
      match semtoks {
        Some(arr) => arr.push(t)
        None => ()
      }
    },
    inspect_expr_fn,
    inspect_pat_fn,
    free_vars_fn,
    expr_effects_fn,
    expr_info_fn,
    postpone_on_meta_fn: fn(
      pkg : String,
      ns : String,
      key : String,
      span : Span,
      reason : String,
    ) -> Unit raise ElabFail {
      raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
    },
  }
}
