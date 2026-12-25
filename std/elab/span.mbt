///|
/// Provenance of a source span emitted by the elaborator or a macro.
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
/// UTF-16 offset range anchored to a `SpanOrigin`.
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
/// Returns the empty sentinel span.
pub fn Span::empty() -> Span {
  { origin: Empty, start: 0, end: 0, }
}

///|
/// Constructs a span from `origin` and UTF-16 range `[start, end)`.
pub fn Span::new(origin : SpanOrigin, start : Int, end : Int) -> Span {
  { origin, start, end, }
}

///|
/// Returns `true` when this span covers zero code units (`end <= start`).
pub fn Span::is_empty(self : Span) -> Bool {
  self.end <= self.start
}

///|
/// Merges two spans with the same origin into their smallest enclosing span.
/// An empty span with `SpanOrigin::Empty` acts as the identity element.
pub fn Span::merge(self : Span, other : Span) -> Span {
  if self.origin is Empty && self.is_empty() {
    return other
  }
  if other.origin is Empty && other.is_empty() {
    return self
  }
  if self.origin != other.origin {
    return if self.origin is Empty { other } else { self }
  }
  let start = if self.start < other.start { self.start } else { other.start }
  let end = if self.end > other.end { self.end } else { other.end }
  { origin: self.origin, start, end, }
}

///|
/// Projects a relative UTF-16 sub-range `[rel_start, rel_end)` onto this span's
/// origin and starting offset.
pub fn Span::subspan(self : Span, rel_start : Int, rel_end : Int) -> Span {
  match self.origin {
    Empty => { origin: Empty, start: rel_start, end: rel_end, }
    _ =>
      {
        origin: self.origin,
        start: self.start + rel_start,
        end: self.start + rel_end,
      }
  }
}

///|
/// Returns `true` when `offset` falls within `[self.start, self.end]` inclusive.
pub fn Span::contains_offset(self : Span, offset : Int) -> Bool {
  self.start <= offset && offset <= self.end
}

///|
/// Opaque macro hygiene scope identifier assigned by the elaborator.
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
/// Returns the root (call-site) hygiene scope.
pub fn ScopeId::root() -> ScopeId {
  { raw: 0, }
}

///|
/// Structured identifier carrying optional package anchor, hygiene scope, and
/// source span.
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
/// Constructs an unhygienic identifier resolved in the call-site scope.
pub fn Ident::raw(name : String, span~ : Span = Span::empty()) -> Ident {
  { name, pkg: None, scope: ScopeId::root(), span, }
}

///|
/// Constructs a hygienic identifier stamped with `scope`.
pub fn Ident::hygienic(
  name : String,
  scope : ScopeId,
  span~ : Span = Span::empty(),
) -> Ident {
  { name, pkg: None, scope, span, }
}

///|
/// Constructs a package-anchored identifier resolved against the canonical
/// package path `pkg` (failing closed with `G0710` if unimported or private).
pub fn Ident::pkg(
  pkg : String,
  name : String,
  span~ : Span = Span::empty(),
) -> Ident {
  { name, pkg: Some(pkg), scope: ScopeId::root(), span, }
}

///|
/// Renders this identifier as MoonBit source (`@pkg.name` when package-anchored,
/// otherwise bare `name`).
pub fn Ident::to_source(self : Ident) -> String {
  match self.pkg {
    Some(p) if !p.is_empty() => {
      let alias_ = pkg_alias_segment(p)
      if alias_.is_empty() {
        self.name
      } else {
        "@\{alias_}.\{self.name}"
      }
    }
    _ => self.name
  }
}

///|
/// A single literal text segment from a tagged literal (`@pkg.tag$|...`).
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
/// Constructs a virtual span anchored to `[rel_start, rel_end)` within this
/// text part.
pub fn TextPart::span_of(
  self : TextPart,
  rel_start : Int,
  rel_end : Int,
) -> Span {
  {
    origin: VirtualPart(site_id=self.site_id, part_idx=self.part_idx),
    start: rel_start,
    end: rel_end,
  }
}
