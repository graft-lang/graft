///|
/// Severity level of an elaborator diagnostic.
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
/// Fix applicability level for a structured diagnostic suggestion.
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
/// Structured source replacement suggestion attached to a `Diag`.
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
/// Structured elaborator diagnostic carrying severity, span, notes, and fixes.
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
/// Constructs an error-severity diagnostic.
pub fn Diag::error(message : String, span~ : Span = Span::empty()) -> Diag {
  { severity: Error, message, span, notes: [], suggestions: [], }
}

///|
/// Constructs a warning-severity diagnostic.
pub fn Diag::warning(message : String, span~ : Span = Span::empty()) -> Diag {
  { severity: Warning, message, span, notes: [], suggestions: [], }
}

///|
/// Constructs an info-severity diagnostic.
pub fn Diag::info(message : String, span~ : Span = Span::empty()) -> Diag {
  { severity: Info, message, span, notes: [], suggestions: [], }
}

///|
/// Constructs a hint-severity diagnostic.
pub fn Diag::hint(message : String, span~ : Span = Span::empty()) -> Diag {
  { severity: Hint, message, span, notes: [], suggestions: [], }
}

///|
fn[T] append_copy(items : Array[T], item : T) -> Array[T] {
  let next = items.copy()
  next.push(item)
  next
}

///|
/// Returns a copy of this diagnostic with `note` appended.
pub fn Diag::with_note(self : Diag, note : String) -> Diag {
  { ..self, notes: append_copy(self.notes, note), }
}

///|
/// Returns a copy of this diagnostic with `suggestion` appended.
pub fn Diag::with_suggestion(self : Diag, suggestion : Suggestion) -> Diag {
  { ..self, suggestions: append_copy(self.suggestions, suggestion), }
}

///|
/// Span capability bitmask constants for `QuoteNode::Spanned`.
pub const SPAN_CAP_VERIFY : Int = 1

///|
pub const SPAN_CAP_COMPLETE : Int = 2

///|
pub const SPAN_CAP_HOVER : Int = 4

///|
pub const SPAN_CAP_NAVIGATE : Int = 8

///|
pub const SPAN_CAP_SEMANTIC : Int = 16

///|
pub const SPAN_CAP_FULL : Int = 31

///|
/// Declarative go-to-definition / find-references target recorded for a span.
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
/// Constructs a `SymbolRef` anchored at `span`.
pub fn SymbolRef::new(
  span : Span,
  target_item : String,
  target_pkg~ : String = "",
  target_member~ : String = "",
  kind~ : String = "item",
) -> SymbolRef {
  { span, target_pkg, target_item, target_member, kind, }
}

///|
/// Hover tooltip anchored to a source or virtual span.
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
/// Constructs a `HoverTip` anchored at `span`.
pub fn HoverTip::new(span : Span, markdown : String) -> HoverTip {
  { span, markdown, }
}

///|
/// Semantic highlighting token anchored to a source or virtual span.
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
/// Constructs a `SemanticToken` with explicit type and modifiers.
pub fn SemanticToken::new(
  span : Span,
  token_type : String,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type, modifiers, }
}

///|
pub fn SemanticToken::keyword(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "keyword", modifiers, }
}

///|
pub fn SemanticToken::property(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "property", modifiers, }
}

///|
pub fn SemanticToken::parameter(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "parameter", modifiers, }
}

///|
pub fn SemanticToken::type_(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "type", modifiers, }
}

///|
pub fn SemanticToken::variable(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "variable", modifiers, }
}

///|
pub fn SemanticToken::string(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "string", modifiers, }
}

///|
pub fn SemanticToken::number(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "number", modifiers, }
}

///|
pub fn SemanticToken::operator(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "operator", modifiers, }
}

///|
pub fn SemanticToken::function(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "function", modifiers, }
}

///|
pub fn SemanticToken::comment(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "comment", modifiers, }
}

///|
pub fn SemanticToken::enum_member(
  span : Span,
  modifiers~ : Array[String] = [],
) -> SemanticToken {
  { span, token_type: "enum_member", modifiers, }
}

///|
/// Cursor completion item returned by `#graft.ide_elab`.
#derive(Eq, Debug)
pub(all) struct Completion {
  label : String
  detail : String
  kind : String
  insert_text : String?
  is_snippet : Bool
  documentation : String
  sort_priority : Int
  replace_span : Span?
}

///|
pub extend Completion with Eq::{equal, not_equal}

///|
pub extend Completion with Debug::{to_repr}

///|
/// Constructs a `Completion` item with optional insert text and replace span.
pub fn Completion::new(
  label : String,
  detail~ : String = "",
  kind~ : String = "text",
  insert_text? : String,
  is_snippet~ : Bool = false,
  documentation~ : String = "",
  sort_priority~ : Int = 0,
  replace_span? : Span,
) -> Completion {
  {
    label,
    detail,
    kind,
    insert_text,
    is_snippet,
    documentation,
    sort_priority,
    replace_span,
  }
}

///|
/// Metavariable wake condition for `TermCtx::postpone_on`.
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
/// Checked failure channel for `#graft.decl_elab`, `#graft.body_elab`, and
/// `#graft.term_elab`. `Postponed`, `PostponedType`, and `StaleHandle` are
/// uncatchable in the host VM and re-raised unconditionally by
/// `TermCtx::try_speculate`.
#derive(Eq, Debug)
pub(all) suberror ElabFail {
  Failed(Diag)
  Postponed(WakeCond, Option[Ty], Span, String)
  PostponedType(String, Span, String)
  PostponedMeta(String, String, String, Span, String)
  StaleHandle(String)
}

///|
pub extend ElabFail with Eq::{equal, not_equal}

///|
pub extend ElabFail with Debug::{to_repr}

///|
/// Constructs a `Failed` error wrapping a single error-severity `Diag`.
pub fn ElabFail::error(
  message : String,
  span~ : Span = Span::empty(),
) -> ElabFail {
  Failed(Diag::error(message, span~))
}
