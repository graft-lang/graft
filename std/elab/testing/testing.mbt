///|
/// Constructs an `@elab.AttrView` fixture for macro unit tests.
pub fn mk_attr(
  name : String,
  pkg~ : String = "",
  is_macro~ : Bool = true,
  args~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.AttrView {
  {
    pkg,
    name,
    is_macro,
    args: @elab.Syntax::from_raw(args, kind=AttrArgs, span~),
    span,
  }
}

///|
/// Constructs an `@elab.FieldView` fixture for macro unit tests.
pub fn mk_field(
  name : String,
  ty : @elab.Ty,
  mutable~ : Bool = false,
  vis~ : @elab.Visibility = PubAll,
  attrs~ : Array[@elab.AttrView] = [],
  doc~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.FieldView {
  { name, ty, mutable, vis, attrs, doc, span }
}

///|
/// Constructs an `@elab.StructView` fixture for macro unit tests.
pub fn mk_struct(
  name : String,
  fields : Array[@elab.FieldView],
  pkg~ : String = "test/pkg",
  vis~ : @elab.Visibility = PubAll,
  type_params~ : Array[String] = [],
  attrs~ : Array[@elab.AttrView] = [],
  doc~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.StructView {
  { name, pkg, vis, type_params, fields, attrs, doc, span }
}

///|
/// Constructs an `@elab.TupleStructView` fixture for macro unit tests.
pub fn mk_tuple_struct(
  name : String,
  fields : Array[@elab.Ty],
  pkg~ : String = "test/pkg",
  vis~ : @elab.Visibility = PubAll,
  type_params~ : Array[String] = [],
  attrs~ : Array[@elab.AttrView] = [],
  doc~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.TupleStructView {
  { name, pkg, vis, type_params, fields, attrs, doc, span }
}

///|
/// Constructs an `@elab.VariantFieldView` fixture for macro unit tests.
pub fn mk_variant_field(
  ty : @elab.Ty,
  label? : String,
  mutable~ : Bool = false,
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.VariantFieldView {
  { label, ty, mutable, span }
}

///|
/// Constructs an `@elab.VariantView` fixture for macro unit tests.
pub fn mk_variant(
  name : String,
  fields~ : Array[@elab.VariantFieldView] = [],
  tag? : String,
  attrs~ : Array[@elab.AttrView] = [],
  doc~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.VariantView {
  { name, fields, tag, attrs, doc, span }
}

///|
/// Constructs an `@elab.EnumView` fixture for macro unit tests.
pub fn mk_enum(
  name : String,
  variants : Array[@elab.VariantView],
  pkg~ : String = "test/pkg",
  vis~ : @elab.Visibility = PubAll,
  is_error~ : Bool = false,
  type_params~ : Array[String] = [],
  attrs~ : Array[@elab.AttrView] = [],
  doc~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.EnumView {
  { name, pkg, vis, is_error, type_params, variants, attrs, doc, span }
}

///|
/// Constructs a `@elab.DeclSite::Attr` fixture targeting `target`.
pub fn mk_decl_attr_site(
  target : @elab.DeclView,
  name~ : String = "test",
  macro_alias~ : String = "test",
  args~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.DeclSite {
  Attr(
    macro_alias~,
    name~,
    target~,
    args=@elab.Syntax::from_raw(args, kind=AttrArgs, span~),
    span~,
  )
}

///|
/// Constructs a `@elab.TermSite::Expr` fixture from raw argument strings.
pub fn mk_term_expr_site(
  args : Array[String],
  name~ : String = "test",
  macro_alias~ : String = "test",
  delim~ : String = "(",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.TermSite {
  let arg_stxs = args.map(fn(a) { @elab.Syntax::from_raw(a, kind=Expr) })
  Expr(
    macro_alias~,
    name~,
    delim~,
    args=arg_stxs,
    raw_body=args.join(", "),
    span~,
  )
}

///|
/// Constructs a `@elab.BodySite` fixture for `#graft.body_elab` unit tests.
pub fn mk_body_site(
  fn_sig : @elab.FnSigView,
  body : String,
  name~ : String = "test",
  macro_alias~ : String = "test",
  args~ : String = "",
  span~ : @elab.Span = @elab.Span::empty(),
) -> @elab.BodySite {
  {
    macro_alias,
    name,
    fn_sig,
    args: @elab.Syntax::from_raw(args, kind=AttrArgs, span~),
    body: @elab.Syntax::from_raw(body, kind=Block, span~),
    span,
  }
}

///|
/// Bundled `DeclCtx` test harness capturing all emitted diagnostics and IDE
/// side-effects.
pub struct DeclTestHarness {
  ctx : @elab.DeclCtx
  diags : Array[@elab.Diag]
  hovers : Array[@elab.HoverTip]
  symrefs : Array[@elab.SymbolRef]
  semtoks : Array[@elab.SemanticToken]
}

///|
/// Creates a fresh `DeclTestHarness` backed by `DeclCtx::mock`.
pub fn DeclTestHarness::new(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[@elab.DeclView] = [],
) -> DeclTestHarness {
  let diags : Array[@elab.Diag] = []
  let hovers : Array[@elab.HoverTip] = []
  let symrefs : Array[@elab.SymbolRef] = []
  let semtoks : Array[@elab.SemanticToken] = []
  let ctx = @elab.DeclCtx::mock(
    pkg_name~,
    decls~,
    diags~,
    hovers~,
    symrefs~,
    semtoks~,
  )
  { ctx, diags, hovers, symrefs, semtoks }
}

///|
/// Bundled `TermCtx` test harness capturing all emitted diagnostics and IDE
/// side-effects.
pub struct TermTestHarness {
  ctx : @elab.TermCtx
  diags : Array[@elab.Diag]
  hovers : Array[@elab.HoverTip]
  symrefs : Array[@elab.SymbolRef]
  semtoks : Array[@elab.SemanticToken]
}

///|
/// Creates a fresh `TermTestHarness` backed by `TermCtx::mock`.
pub fn TermTestHarness::new(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[@elab.DeclView] = [],
  expected_ty? : @elab.Ty,
  locals~ : Array[@elab.LocalBinding] = [],
  inspect_pat? : (@elab.PatId) -> @elab.PatView raise @elab.ElabFail,
) -> TermTestHarness {
  let diags : Array[@elab.Diag] = []
  let hovers : Array[@elab.HoverTip] = []
  let symrefs : Array[@elab.SymbolRef] = []
  let semtoks : Array[@elab.SemanticToken] = []
  let ctx = @elab.TermCtx::mock(
    pkg_name~,
    decls~,
    expected_ty?,
    locals~,
    inspect_pat?,
    diags~,
    hovers~,
    symrefs~,
    semtoks~,
  )
  { ctx, diags, hovers, symrefs, semtoks }
}

///|
/// Asserts that `q.render_debug()` contains `needle`.
pub fn assert_quote_contains(
  q : @elab.Quote,
  needle : String,
) -> Unit raise Failure {
  let rendered = q.render_debug()
  if !rendered.contains(needle) {
    fail(
      "expected quote to contain \"\{needle}\", got:\n\{rendered}",
    )
  }
}

///|
/// Asserts that `q.render_debug()` does NOT contain `needle`.
pub fn assert_quote_not_contains(
  q : @elab.Quote,
  needle : String,
) -> Unit raise Failure {
  let rendered = q.render_debug()
  if rendered.contains(needle) {
    fail(
      "expected quote NOT to contain \"\{needle}\", got:\n\{rendered}",
    )
  }
}

///|
/// Asserts that `out` is `DeclOut::Items` whose rendered quote contains `needle`.
pub fn assert_decl_items_contains(
  out : @elab.DeclOut,
  needle : String,
) -> Unit raise Failure {
  match out {
    Items(items~, ..) => assert_quote_contains(items, needle)
    Replace(_) => fail("expected DeclOut::Items, got DeclOut::Replace")
  }
}

///|
/// Asserts that `out` is `DeclOut::Replace` whose rendered quote contains
/// `needle`.
pub fn assert_decl_replace_contains(
  out : @elab.DeclOut,
  needle : String,
) -> Unit raise Failure {
  match out {
    Replace(q) => assert_quote_contains(q, needle)
    Items(..) => fail("expected DeclOut::Replace, got DeclOut::Items")
  }
}

///|
/// Asserts that running `f` raises `@elab.ElabFail::Failed` with a message
/// containing `needle`.
pub fn[T] assert_elab_fails_with(
  f : () -> T raise @elab.ElabFail,
  needle : String,
) -> Unit raise Failure {
  try {
    let _ = f()
    fail("expected ElabFail::Failed containing \"\{needle}\", but succeeded")
  } catch {
    @elab.ElabFail::Failed(d) =>
      if !d.message.contains(needle) {
        fail(
          "expected failure message containing \"\{needle}\", got \"\{d.message}\"",
        )
      }
    other => fail("expected ElabFail::Failed, got \{other}")
  }
}

///|
/// Asserts that running `f` raises `@elab.ElabFail::PostponedType` waiting on
/// `expected_type`.
pub fn[T] assert_postpones_on_type(
  f : () -> T raise @elab.ElabFail,
  expected_type : String,
) -> Unit raise Failure {
  try {
    let _ = f()
    fail(
      "expected ElabFail::PostponedType(\"\{expected_type}\"), but succeeded",
    )
  } catch {
    @elab.ElabFail::PostponedType(got, _, _) =>
      if got != expected_type {
        fail(
          "expected PostponedType(\"\{expected_type}\"), got PostponedType(\"\{got}\")",
        )
      }
    other => fail("expected ElabFail::PostponedType, got \{other}")
  }
}
