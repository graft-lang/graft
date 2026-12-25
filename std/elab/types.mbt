///|
/// Current elaborator host/guest ABI version.
pub const ABI_VERSION : Int = 1

///|
/// Visibility modifier of a MoonBit declaration or struct field.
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
/// Returns `true` when this visibility exports the symbol outside its package.
pub fn Visibility::is_pub(self : Visibility) -> Bool {
  match self {
    Pub | PubOpen | PubAll => true
    Private | Default => false
  }
}

///|
/// Renders this visibility modifier as a MoonBit source prefix (including a
/// trailing space when non-empty).
pub fn Visibility::to_source(self : Visibility) -> String {
  match self {
    Private => "priv "
    Default => ""
    Pub => "pub "
    PubOpen => "pub(open) "
    PubAll => "pub(all) "
  }
}

///|
/// Structured attribute attached to a declaration, field, or variant.
/// `is_macro` distinguishes Graft macro attributes (`#@pkg.attr`) from native
/// MoonBit attributes (`#derive(...)`, `#coverage.skip`, `#cfg(...)`).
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
/// Constructs an `AttrView` with sensible defaults.
pub fn AttrView::new(
  name : String,
  pkg~ : String = "",
  is_macro~ : Bool = false,
  args~ : Syntax = Syntax::empty(),
  span~ : Span = Span::empty(),
) -> AttrView {
  { pkg, name, is_macro, args, span, }
}

///|
/// Renders this attribute back to valid MoonBit/Graft attribute source syntax
/// (`#@pkg.name(...)` for macro attributes, `#pkg.name(...)` or `#name(...)`
/// for native attributes).
pub fn AttrView::to_source(self : AttrView) -> String {
  let prefix = if self.is_macro { "#@" } else { "#" }
  let head = if self.pkg.is_empty() {
    "\{prefix}\{self.name}"
  } else {
    let alias_ = pkg_alias_segment(self.pkg)
    if alias_.is_empty() {
      "\{prefix}\{self.name}"
    } else {
      "\{prefix}\{alias_}.\{self.name}"
    }
  }
  let raw_args = self.args.raw.trim().to_owned()
  if raw_args.is_empty() {
    head
  } else {
    "\{head}(\{raw_args})"
  }
}

///|
/// Finds the first attribute in `attrs` matching `name` (optionally filtered by
/// `pkg` when non-empty).
pub fn find_attr(
  attrs : Array[AttrView],
  name : String,
  pkg~ : String = "",
) -> AttrView? {
  for a in attrs {
    if a.name == name && (pkg.is_empty() || a.pkg == pkg) {
      return Some(a)
    }
  }
  None
}

///|
/// Built-in MoonBit primitive types.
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
/// Renders this primitive type as its canonical MoonBit type name.
pub fn PrimTy::to_source(self : PrimTy) -> String {
  match self {
    Unit => "Unit"
    Bool => "Bool"
    Byte => "Byte"
    Char => "Char"
    Int16 => "Int16"
    UInt16 => "UInt16"
    Int => "Int"
    Int64 => "Int64"
    UInt => "UInt"
    UInt64 => "UInt64"
    Float => "Float"
    Double => "Double"
    String => "String"
    Bytes => "Bytes"
  }
}

///|
/// Extracts the legal MoonBit package alias segment from a canonical package
/// path (e.g. `"graft-lang/graft/sema"` -> `"sema"`, `"ui"` -> `"ui"`),
/// ensuring emitted `@alias.Sym` source never contains illegal `/` slashes.
fn pkg_alias_segment(pkg : String) -> String {
  let trimmed = pkg.trim().to_owned()
  let start = if trimmed.has_prefix("@") { 1 } else { 0 }
  let mut last_slash = -1
  for i in start..<trimmed.length() {
    if trimmed.code_unit_at(i).to_int() == 0x2f {
      last_slash = i
    }
  }
  if last_slash >= 0 {
    trimmed.clamped_view(start=last_slash + 1, end=trimmed.length()).to_owned()
  } else if start > 0 {
    trimmed.clamped_view(start~, end=trimmed.length()).to_owned()
  } else {
    trimmed
  }
}

///|
/// Canonical package-qualified reference to a nominal type.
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
/// Constructs a `TypeRef` from canonical package path and type name.
pub fn TypeRef::new(pkg : String, name : String) -> TypeRef {
  { pkg, name, }
}

///|
/// Renders this type reference as legal MoonBit source text (`@alias.Name`
/// using the final path segment when `pkg` is a full module path, or bare
/// `Name` when `pkg` is empty).
pub fn TypeRef::to_source(self : TypeRef) -> String {
  if self.pkg.is_empty() {
    self.name
  } else {
    let alias_ = pkg_alias_segment(self.pkg)
    if alias_.is_empty() {
      self.name
    } else {
      "@\{alias_}.\{self.name}"
    }
  }
}

///|
/// Canonical package-qualified reference to a trait.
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
/// Constructs a `TraitRef` from canonical package path and trait name.
pub fn TraitRef::new(pkg : String, name : String) -> TraitRef {
  { pkg, name, }
}

///|
/// Renders this trait reference as legal MoonBit source text (`@alias.Trait`
/// using the final path segment when `pkg` is a full module path, or bare
/// `Trait` when `pkg` is empty).
pub fn TraitRef::to_source(self : TraitRef) -> String {
  if self.pkg.is_empty() {
    self.name
  } else {
    let alias_ = pkg_alias_segment(self.pkg)
    if alias_.is_empty() {
      self.name
    } else {
      "@\{alias_}.\{self.name}"
    }
  }
}

///|
/// Checked error effect attached to a function type or signature.
#derive(Eq, Debug)
pub(all) enum ErrView {
  NoRaise
  RaiseAny
  RaisePoly
  RaiseTy(Ty)
  RaisePolyTy(Ty)
}

///|
pub extend ErrView with Eq::{equal, not_equal}

///|
pub extend ErrView with Debug::{to_repr}

///|
/// Canonical type representation shared across all elaboration phases.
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
  Skolem(id~ : Int, name~ : String, level~ : Int)
  Param(String)
  Quant(Int)
  Meta(id~ : Int)
  Opaque(kind~ : String, source~ : String, handle~ : Int)
  Error
}

///|
pub extend Ty with Eq::{equal, not_equal}

///|
pub extend Ty with Debug::{to_repr}

///|
/// Constructs a rigid `Ty::Skolem` with default `level = 0`.
pub fn Ty::skolem(id : Int, name : String, level~ : Int = 0) -> Ty {
  Skolem(id~, name~, level~)
}

///|
/// Constructs a function `Ty::Arrow` with sensible defaults for `using_tys`,
/// `err`, `is_async`, and `is_nocancel`.
pub fn Ty::arrow(
  params~ : Array[Ty],
  using_tys~ : Array[Ty] = [],
  ret~ : Ty,
  err~ : ErrView = NoRaise,
  is_async~ : Bool = false,
  is_nocancel~ : Bool = false,
) -> Ty {
  Arrow(params~, using_tys~, ret~, err~, is_async~, is_nocancel~)
}

///|
fn collect_metas_into(ty : Ty, out : Array[Int]) -> Unit {
  match ty {
    Meta(id~) =>
      if !out.contains(id) {
        out.push(id)
      }
    Named(_, args) =>
      for a in args {
        collect_metas_into(a, out)
      }
    Option(inner) => collect_metas_into(inner, out)
    Tuple(elems) =>
      for e in elems {
        collect_metas_into(e, out)
      }
    NamedTuple(fields) =>
      for f in fields {
        collect_metas_into(f.1, out)
      }
    Arrow(params~, using_tys~, ret~, err~, ..) => {
      for p in params {
        collect_metas_into(p, out)
      }
      for u in using_tys {
        collect_metas_into(u, out)
      }
      collect_metas_into(ret, out)
      match err {
        RaiseTy(e) | RaisePolyTy(e) => collect_metas_into(e, out)
        _ => ()
      }
    }
    Prim(_)
    | TraitObj(_)
    | Label(_)
    | ConstInt(_)
    | ConstBool(_)
    | Skolem(..)
    | Param(_)
    | Quant(_)
    | Opaque(..)
    | Error => ()
  }
}

///|
/// Returns `true` when this type contains no unsolved metavariables, rigid
/// generic parameters (`Skolem`/`Param`/`Quant`), opaque host types, or error
/// placeholders.
pub fn Ty::is_concrete(self : Ty) -> Bool {
  match self {
    Meta(..) | Skolem(..) | Param(_) | Quant(_) | Opaque(..) | Error => false
    Prim(_) | TraitObj(_) | Label(_) | ConstInt(_) | ConstBool(_) => true
    Named(_, args) => {
      for a in args {
        if !a.is_concrete() {
          return false
        }
      }
      true
    }
    Option(inner) => inner.is_concrete()
    Tuple(elems) => {
      for e in elems {
        if !e.is_concrete() {
          return false
        }
      }
      true
    }
    NamedTuple(fields) => {
      for f in fields {
        if !f.1.is_concrete() {
          return false
        }
      }
      true
    }
    Arrow(params~, using_tys~, ret~, err~, ..) => {
      for p in params {
        if !p.is_concrete() {
          return false
        }
      }
      for u in using_tys {
        if !u.is_concrete() {
          return false
        }
      }
      if !ret.is_concrete() {
        return false
      }
      match err {
        RaiseTy(e) | RaisePolyTy(e) => e.is_concrete()
        _ => true
      }
    }
  }
}

///|
/// Returns `true` when the outermost constructor is `Ty::Meta`.
pub fn Ty::is_meta(self : Ty) -> Bool {
  self is Meta(..)
}

///|
/// Returns the metavariable ID when this type is `Ty::Meta(id~)`.
pub fn Ty::meta_id(self : Ty) -> Int? {
  match self {
    Meta(id~) => Some(id)
    _ => None
  }
}

///|
fn collect_skolems_into(ty : Ty, out : Array[String]) -> Unit {
  match ty {
    Skolem(name~, ..) | Param(name) =>
      if !out.contains(name) {
        out.push(name)
      }
    Named(_, args) =>
      for a in args {
        collect_skolems_into(a, out)
      }
    Option(inner) => collect_skolems_into(inner, out)
    Tuple(elems) =>
      for e in elems {
        collect_skolems_into(e, out)
      }
    NamedTuple(fields) =>
      for f in fields {
        collect_skolems_into(f.1, out)
      }
    Arrow(params~, using_tys~, ret~, err~, ..) => {
      for p in params {
        collect_skolems_into(p, out)
      }
      for u in using_tys {
        collect_skolems_into(u, out)
      }
      collect_skolems_into(ret, out)
      match err {
        RaiseTy(e) | RaisePolyTy(e) => collect_skolems_into(e, out)
        _ => ()
      }
    }
    Prim(_)
    | TraitObj(_)
    | Label(_)
    | ConstInt(_)
    | ConstBool(_)
    | Quant(_)
    | Meta(..)
    | Opaque(..)
    | Error => ()
  }
}

///|
/// Collects all unique unsolved metavariable IDs occurring anywhere in `self`,
/// in deterministic left-to-right traversal order.
pub fn Ty::collect_metas(self : Ty) -> Array[Int] {
  let out : Array[Int] = []
  collect_metas_into(self, out)
  out
}

///|
/// Collects all unique generic type parameter (`Skolem` / `Param`) names
/// occurring anywhere in `self`, in deterministic left-to-right traversal order.
pub fn Ty::collect_skolems(self : Ty) -> Array[String] {
  let out : Array[String] = []
  collect_skolems_into(self, out)
  out
}

///|
/// Unwraps `Option(inner)` to `Some(inner)`, or returns `None`.
pub fn Ty::unwrap_option(self : Ty) -> Ty? {
  match self {
    Option(inner) => Some(inner)
    _ => None
  }
}

///|
/// Extracts `(TypeRef, Array[Ty])` when this type is `Ty::Named`.
pub fn Ty::as_named(self : Ty) -> (TypeRef, Array[Ty])? {
  match self {
    Named(tr, args) => Some((tr, args))
    _ => None
  }
}

///|
/// Renders this type as valid MoonBit/Graft type syntax.
pub fn Ty::to_source(self : Ty) -> String {
  match self {
    Prim(p) => p.to_source()
    Named(tr, args) =>
      if args.is_empty() {
        tr.to_source()
      } else {
        let rendered = args.map(Ty::to_source).join(", ")
        "\{tr.to_source()}[\{rendered}]"
      }
    Option(inner) =>
      match inner {
        Arrow(..) => "(\{inner.to_source()})?"
        _ => "\{inner.to_source()}?"
      }
    Tuple(elems) =>
      if elems.length() == 1 {
        "(\{elems[0].to_source()},)"
      } else {
        let rendered = elems.map(Ty::to_source).join(", ")
        "(\{rendered})"
      }
    NamedTuple(fields) => {
      let rendered = fields.map(fn(f) { "\{f.0} : \{f.1.to_source()}" }).join(
        ", ",
      )
      "#(\{rendered})"
    }
    Arrow(params~, using_tys~, ret~, err~, is_async~, is_nocancel~) => {
      let buf = StringBuilder()
      if is_async {
        buf.write_string("async ")
      }
      buf.write_char('(')
      buf.write_string(params.map(Ty::to_source).join(", "))
      buf.write_char(')')
      if !using_tys.is_empty() {
        buf.write_string(" using (")
        buf.write_string(using_tys.map(Ty::to_source).join(", "))
        buf.write_char(')')
      }
      buf.write_string(" -> ")
      buf.write_string(ret.to_source())
      match err {
        NoRaise => ()
        RaiseAny => buf.write_string(" raise")
        RaisePoly => buf.write_string(" raise?")
        RaiseTy(e) => {
          buf.write_string(" raise ")
          buf.write_string(e.to_source())
        }
        RaisePolyTy(e) => {
          buf.write_string(" raise? ")
          buf.write_string(e.to_source())
        }
      }
      if is_nocancel {
        buf.write_string(" nocancel")
      }
      buf.to_string()
    }
    TraitObj(tr) => "&\{tr.to_source()}"
    Label(s) => escape_string_lit(s)
    ConstInt(n) => n.to_string()
    ConstBool(b) => if b { "true" } else { "false" }
    Skolem(name~, ..) => name
    Param(name) => name
    Quant(i) => "'q\{i}"
    Meta(id~) => "?\{id}"
    Opaque(source~, ..) => if source.is_empty() { "_" } else { source }
    Error => "_"
  }
}
