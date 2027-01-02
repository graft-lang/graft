///|
fn decl_out_quote(out : @elab.DeclOut) -> @elab.Quote raise {
  match out {
    Items(items~, ..) => items
    Replace(_) => fail("expected DeclOut::Items")
  }
}

///|
fn decl_out_detail(out : @elab.DeclOut) -> String raise {
  match out {
    Items(detail~, ..) => detail
    Replace(_) => fail("expected DeclOut::Items")
  }
}

///|
fn mk_vfield(label : String?, ty : @elab.Ty) -> @elab.VariantFieldView {
  { label, ty, mutable: false, span: @elab.Span::empty(), }
}

///|
fn mk_variant(
  name : String,
  fields~ : Array[@elab.VariantFieldView] = [],
  doc~ : String = "",
) -> @elab.VariantView {
  { name, fields, tag: None, attrs: [], doc, span: @elab.Span::empty(), }
}

///|
fn mk_enum(
  name : String,
  variants : Array[@elab.VariantView],
  vis~ : @elab.Visibility = PubAll,
  type_params~ : Array[String] = [],
) -> @elab.DeclView {
  Enum({
    name,
    pkg: "test/pkg",
    vis,
    is_error: false,
    type_params,
    variants,
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  })
}

///|
fn mk_struct(
  name : String,
  fields~ : Array[@elab.FieldView] = [],
  vis~ : @elab.Visibility = PubAll,
  type_params~ : Array[String] = [],
) -> @elab.DeclView {
  Struct({
    name,
    pkg: "test/pkg",
    vis,
    type_params,
    fields,
    attrs: [],
    doc: "",
    span: @elab.Span::empty(),
  })
}

///|
fn mk_attr_site(
  name : String,
  target : @elab.DeclView,
  raw_args~ : String = "",
) -> @elab.DeclSite {
  Attr(
    macro_alias="graft_macros",
    name~,
    target~,
    args=@elab.Syntax::from_raw(raw_args, kind=AttrArgs),
    span=@elab.Span::empty(),
  )
}

///|
fn mk_expr_site(name : String, raw_args : Array[String]) -> @elab.TermSite {
  Expr(
    macro_alias="graft_macros",
    name~,
    delim="()",
    args=raw_args.map(fn(s) { @elab.Syntax::from_raw(s, kind=Expr) }),
    raw_body=raw_args.join(", "),
    span=@elab.Span::empty(),
  )
}

///|
fn expect_decl_fail(
  f : () -> @elab.DeclOut raise @elab.ElabFail,
  needle : String,
) -> Unit raise {
  let mut msg = ""
  let mut failed = false
  ignore(f()) catch {
    @elab.ElabFail::Failed(diag) => {
      failed = true
      msg = diag.message
    }
    other => fail("expected Failed, got \{Debug::to_repr(other)}")
  }
  assert_true(failed)
  assert_true(msg.contains(needle))
}

///|
fn expect_term_fail(
  f : () -> @elab.TermOut raise @elab.ElabFail,
  needle : String,
) -> Unit raise {
  let mut msg = ""
  let mut failed = false
  ignore(f()) catch {
    @elab.ElabFail::Failed(diag) => {
      failed = true
      msg = diag.message
    }
    other => fail("expected Failed, got \{Debug::to_repr(other)}")
  }
  assert_true(failed)
  assert_true(msg.contains(needle))
}

///|
fn term_quote_debug(out : @elab.TermOut) -> String raise {
  match out {
    Quoted(quote~, ..) => quote.render_debug()
    _ => fail("expected TermOut::Quoted")
  }
}

///|
test "pascal_to_snake handles acronyms, digits, and underscores" {
  assert_eq(pascal_to_snake("TypeMismatch"), "type_mismatch")
  assert_eq(pascal_to_snake("HKTError"), "hkt_error")
  assert_eq(pascal_to_snake("ASTNode"), "ast_node")
  assert_eq(pascal_to_snake("UTF8String"), "utf8_string")
  assert_eq(pascal_to_snake("Int32"), "int32")
  assert_eq(pascal_to_snake("IOError"), "io_error")
  assert_eq(pascal_to_snake("Error"), "error")
  assert_eq(pascal_to_snake("Already_Snake"), "already_snake")
  assert_eq(pascal_to_screaming_snake("TypeMismatch"), "TYPE_MISMATCH")
}

///|
test "Show::output on StringBuilder writes raw string without quotes" {
  let sb = StringBuilder()
  Show::output("hello", sb)
  sb.write_char(':')
  Show::output(42, sb)
  assert_eq(sb.to_string(), "hello:42")
}

///|
test "enum_meta generates variant_name and is_* predicates for mixed payload enum" {
  let ctx = @elab.DeclCtx::mock()
  let ty_ref = @elab.Ty::Named(@elab.TypeRef::new("", "Ty"), [])
  let site = mk_attr_site(
    "enum_meta",
    mk_enum("ElabDiagKind", [
      mk_variant("TypeMismatch", fields=[
        mk_vfield(Some("expected"), ty_ref),
        mk_vfield(Some("actual"), ty_ref),
      ]),
      mk_variant("HKTError", fields=[mk_vfield(None, Prim(String))]),
      mk_variant("Mixed", fields=[
        mk_vfield(None, Prim(Int)),
        mk_vfield(Some("tag"), Prim(String)),
      ]),
      mk_variant("Empty"),
    ]),
  )
  let out = expand_enum_meta(ctx, site)
  let code = decl_out_quote(out).render_debug()
  assert_eq(decl_out_detail(out), "enum_meta(4 variant(s))")
  assert_true(
    code.contains(
      "#inline\npub fn ElabDiagKind::variant_name(self : ElabDiagKind) -> String {",
    ),
  )
  assert_true(code.contains("TypeMismatch(..) => \"TypeMismatch\""))
  assert_true(code.contains("HKTError(_) => \"HKTError\""))
  assert_true(code.contains("Mixed(_, ..) => \"Mixed\""))
  assert_true(code.contains("Empty => \"Empty\""))
  assert_true(
    code.contains(
      "#inline\npub fn ElabDiagKind::is_type_mismatch(self : ElabDiagKind) -> Bool {\n  self is TypeMismatch(..)\n}",
    ),
  )
  assert_true(
    code.contains(
      "pub fn ElabDiagKind::is_hkt_error(self : ElabDiagKind) -> Bool {\n  self is HKTError(_)\n}",
    ),
  )
  assert_true(
    code.contains(
      "pub fn ElabDiagKind::is_mixed(self : ElabDiagKind) -> Bool {\n  self is Mixed(_, ..)\n}",
    ),
  )
  assert_true(
    code.contains(
      "pub fn ElabDiagKind::is_empty(self : ElabDiagKind) -> Bool {\n  self is Empty\n}",
    ),
  )
  assert_eq(expand_enum_meta(@elab.DeclCtx::mock(), site), out)
}

///|
test "enum_meta supports generic enums, single-variant enums, private visibility, and options" {
  let ctx = @elab.DeclCtx::mock()
  let gen_out = expand_enum_meta(
    ctx,
    mk_attr_site(
      "enum_meta",
      mk_enum(
        "Outcome",
        [
          mk_variant("OkVal", fields=[
            mk_vfield(None, Skolem(id=0, name="T", level=0)),
          ]),
          mk_variant("ErrVal", fields=[
            mk_vfield(None, Skolem(id=1, name="E", level=0)),
          ]),
        ],
        type_params=["T", "E"],
      ),
    ),
  )
  let gen_code = decl_out_quote(gen_out).render_debug()
  assert_true(
    gen_code.contains(
      "pub fn[T, E] Outcome::variant_name(self : Outcome[T, E]) -> String {",
    ),
  )
  assert_true(
    gen_code.contains(
      "pub fn[T, E] Outcome::is_ok_val(self : Outcome[T, E]) -> Bool {",
    ),
  )

  let single_out = expand_enum_meta(
    ctx,
    mk_attr_site(
      "enum_meta",
      mk_enum("OnlyOne", [mk_variant("Solo")], vis=Private),
    ),
  )
  let single_code = decl_out_quote(single_out).render_debug()
  assert_true(single_code.contains("#warnings(\"-unused_value\")"))
  assert_true(!single_code.contains("pub fn"))
  assert_true(single_code.contains("match self {\n    Solo => true\n  }"))

  let names_only = expand_enum_meta(
    ctx,
    mk_attr_site(
      "enum_meta",
      mk_enum("Tok", [mk_variant("Ident"), mk_variant("Num")]),
      raw_args="names_only, name_fn=\"kind_name\"",
    ),
  )
  let names_code = decl_out_quote(names_only).render_debug()
  assert_true(
    names_code.contains("pub fn Tok::kind_name(self : Tok) -> String {"),
  )
  assert_true(!names_code.contains("is_ident"))
}

///|
test "enum_meta rejects invalid targets, collisions, and bad options" {
  let ctx = @elab.DeclCtx::mock()
  expect_decl_fail(
    () => {
      expand_enum_meta(
        ctx,
        mk_attr_site("enum_meta", mk_struct("Point")),
      )
    },
    "only applies to enum",
  )
  expect_decl_fail(
    () => {
      expand_enum_meta(
        ctx,
        mk_attr_site("enum_meta", mk_enum("Never", [])),
      )
    },
    "empty enum",
  )
  expect_decl_fail(
    () => {
      expand_enum_meta(
        ctx,
        mk_attr_site(
          "enum_meta",
          mk_enum("Bad", [mk_variant("FooBar"), mk_variant("Foo_Bar")]),
        ),
      )
    },
    "both map to predicate",
  )
  expect_decl_fail(
    () => {
      expand_enum_meta(
        ctx,
        mk_attr_site(
          "enum_meta",
          mk_enum("E", [mk_variant("A")]),
          raw_args="bogus=1",
        ),
      )
    },
    "unknown option",
  )
}

///|
test "diag_table supports explicit mappings, severity flag, and payload variants" {
  let ctx = @elab.DeclCtx::mock()
  let site = mk_attr_site(
    "diag_table",
    mk_enum("ElabCode", [
      mk_variant("TypeMismatch", fields=[mk_vfield(None, Prim(String))]),
      mk_variant("UnusedVar"),
      mk_variant("HintMsg"),
    ]),
    raw_args="TypeMismatch=\"G0101\", UnusedVar=\"G0102:warning\", HintMsg=\"G0103:note\", severity=true",
  )
  let out = expand_diag_table(ctx, site)
  let code = decl_out_quote(out).render_debug()
  assert_eq(decl_out_detail(out), "diag_table(3 diagnostic(s))")
  assert_true(
    code.contains("pub fn ElabCode::code(self : ElabCode) -> String {"),
  )
  assert_true(code.contains("TypeMismatch(_) => \"G0101\""))
  assert_true(code.contains("UnusedVar => \"G0102\""))
  assert_true(code.contains("HintMsg => \"G0103\""))
  assert_true(
    code.contains("pub fn ElabCode::is_error(self : ElabCode) -> Bool {"),
  )
  assert_true(code.contains("TypeMismatch(_) => true"))
  assert_true(code.contains("UnusedVar => false"))
  assert_true(code.contains("HintMsg => false"))
  assert_true(
    code.contains("pub fn ElabCode::severity(self : ElabCode) -> String {"),
  )
  assert_true(code.contains("UnusedVar => \"warning\""))
  assert_true(code.contains("HintMsg => \"note\""))
  assert_eq(expand_diag_table(@elab.DeclCtx::mock(), site), out)
}

///|
test "diag_table supports code-named enums, prefix auto-numbering, and variant doc tags" {
  let ctx = @elab.DeclCtx::mock()
  let code_named = expand_diag_table(
    ctx,
    mk_attr_site(
      "diag_table",
      mk_enum("GraftCode", [
        mk_variant("G0001"),
        mk_variant("W0002"),
        mk_variant("N0003"),
      ]),
    ),
  )
  let cn = decl_out_quote(code_named).render_debug()
  assert_true(cn.contains("G0001 => \"G0001\""))
  assert_true(cn.contains("W0002 => \"W0002\""))
  assert_true(cn.contains("G0001 => true"))
  assert_true(cn.contains("W0002 => false"))
  assert_true(cn.contains("N0003 => false"))
  assert_true(!cn.contains("::severity("))

  let prefixed = expand_diag_table(
    ctx,
    mk_attr_site(
      "diag_table",
      mk_enum("PassDiag", [mk_variant("Unresolved"), mk_variant("Deprecated")]),
      raw_args="prefix=\"G\", start=100, width=4, warnings=\"Deprecated\"",
    ),
  )
  let pf = decl_out_quote(prefixed).render_debug()
  assert_true(pf.contains("Unresolved => \"G0100\""))
  assert_true(pf.contains("Deprecated => \"G0101\""))
  assert_true(pf.contains("Unresolved => true"))
  assert_true(pf.contains("Deprecated => false"))

  let from_docs = expand_diag_table(
    ctx,
    mk_attr_site(
      "diag_table",
      mk_enum("TaggedDiag", [
        mk_variant("ParseFail", doc="@diag G0201 error"),
        mk_variant("Shadowed", doc="@diag W0202 warning"),
      ]),
    ),
  )
  let fd = decl_out_quote(from_docs).render_debug()
  assert_true(fd.contains("ParseFail => \"G0201\""))
  assert_true(fd.contains("Shadowed => \"W0202\""))
  assert_true(fd.contains("ParseFail => true"))
  assert_true(fd.contains("Shadowed => false"))
}

///|
test "diag_table rejects duplicate codes, unknown variants, and invalid severities" {
  let ctx = @elab.DeclCtx::mock()
  expect_decl_fail(
    () => {
      expand_diag_table(
        ctx,
        mk_attr_site(
          "diag_table",
          mk_enum("DupDiag", [mk_variant("A"), mk_variant("B")]),
          raw_args="A=\"G0001\", B=\"G0001\"",
        ),
      )
    },
    "duplicate diagnostic code 'G0001'",
  )
  expect_decl_fail(
    () => {
      expand_diag_table(
        ctx,
        mk_attr_site(
          "diag_table",
          mk_enum("SmallDiag", [mk_variant("A")]),
          raw_args="NoSuch=\"G0001\"",
        ),
      )
    },
    "unknown variant or option 'NoSuch'",
  )
  expect_decl_fail(
    () => {
      expand_diag_table(
        ctx,
        mk_attr_site(
          "diag_table",
          mk_enum("BadSev", [mk_variant("A")]),
          raw_args="A=\"G0001:fatal\"",
        ),
      )
    },
    "invalid severity 'fatal'",
  )
}

///|
test "sb_fmt compiles inline expressions, positional placeholders, and format specs" {
  let seen : Array[(String, @elab.Ty?)] = []
  let mk_ctx = fn() {
    let mut n = 0
    @elab.TermCtx::mock(pkg_name="graft-lang/graft/cli", elab_expr=fn(
      stx,
      expected,
    ) {
      let idx = n
      n = n + 1
      seen.push((stx.raw, expected))
      let ty : @elab.Ty = match expected {
        Some(t) => t
        None =>
          if stx.raw == "name" || stx.raw == "msg" {
            Prim(String)
          } else {
            Prim(Int)
          }
      }
      {
        id: { index: idx, slot_gen: 0, body_gen: 0, },
        ty,
        span: stx.span,
        is_postponed: false,
      }
    })
  }
  let inline_site = mk_expr_site("sb_fmt", [
    "sb", "\"error[{code:s}] at {span.line}:{span.col} ({Foo::bar(x):x}): {msg} [{x : Int}]\"",
  ])
  let out = expand_sb_fmt(mk_ctx(), inline_site)
  let code = term_quote_debug(out)
  assert_true(code.contains("let __sb : StringBuilder = <expr#0>"))
  assert_true(code.contains("__sb.write_string(\"error[\")"))
  assert_true(code.contains("__sb.write_string(<expr#1>)"))
  assert_true(code.contains("Show::output(<expr#2>, __sb)"))
  assert_true(code.contains("__sb.write_char(':')"))
  assert_true(code.contains("(<expr#4>).to_string(radix=16)"))
  // `msg` inferred as String via ctx.elab_expr => direct write_string
  assert_true(code.contains("__sb.write_string(<expr#5>)"))
  // `{x : Int}` preserved as typed expression, not rejected as unknown format spec
  assert_true(code.contains("Show::output(<expr#6>, __sb)"))
  assert_eq(seen[1], ("code", Some(Prim(String))))
  assert_eq(seen[2], ("span.line", None))
  assert_eq(seen[4], ("Foo::bar(x)", None))
  assert_eq(seen[5], ("msg", None))
  assert_eq(seen[6], ("x : Int", None))
  assert_eq(expand_sb_fmt(mk_ctx(), inline_site), out)

  let pos_site = mk_expr_site("sb_fmt", [
    "out", "\"{{}} {} 0x{:X} {:?} {:b} {:o}\"", "name", "addr", "tok", "mask", "mode",
  ])
  let pos_code = term_quote_debug(expand_sb_fmt(mk_ctx(), pos_site))
  assert_true(pos_code.contains("__sb.write_string(\"{} \")"))
  assert_true(pos_code.contains("__sb.write_string(<expr#1>)"))
  assert_true(pos_code.contains("(<expr#2>).to_string(radix=16).to_upper()"))
  assert_true(
    pos_code.contains("Show::output(Debug::to_repr(<expr#3>), __sb)"),
  )
  assert_true(pos_code.contains("(<expr#4>).to_string(radix=2)"))
  assert_true(pos_code.contains("(<expr#5>).to_string(radix=8)"))

  let lit_code = term_quote_debug(
    expand_sb_fmt(mk_ctx(), mk_expr_site("sb_fmt", ["sb", "\"\\n\""])),
  )
  assert_eq(lit_code, "(<expr#0>).write_char('\\n')")
}

///|
test "fmt_str folds constant literals and compiles dynamic StringBuilder blocks" {
  let ctx = @elab.TermCtx::mock(pkg_name="graft-lang/graft/elab")
  let const_code = term_quote_debug(
    expand_fmt_str(
      ctx,
      mk_expr_site("fmt_str", ["\"hello {{world}}\""]),
    ),
  )
  assert_eq(const_code, "\"hello {world}\"")

  let dyn_code = term_quote_debug(
    expand_fmt_str(
      @elab.TermCtx::mock(pkg_name="graft-lang/graft/elab"),
      mk_expr_site("fmt_str", ["\"{tag:s}[{}]\"", "idx"]),
    ),
  )
  assert_true(dyn_code.contains("let __sb = StringBuilder()"))
  assert_true(dyn_code.contains("__sb.write_string(<expr#0>)"))
  assert_true(dyn_code.contains("__sb.write_char('[')"))
  assert_true(dyn_code.contains("Show::output(<expr#1>, __sb)"))
  assert_true(dyn_code.contains("__sb.write_char(']')"))
  assert_true(dyn_code.contains("__sb.to_string()"))
}

///|
test "sb_fmt and fmt_str reject malformed templates and arity mismatches" {
  let ctx = @elab.TermCtx::mock()
  expect_term_fail(
    () => expand_sb_fmt(ctx, mk_expr_site("sb_fmt", ["sb"])),
    "requires a target StringBuilder",
  )
  expect_term_fail(
    () => {
      expand_sb_fmt(
        ctx,
        mk_expr_site("sb_fmt", ["sb", "\"{} {}\"", "a"]),
      )
    },
    "expects 2 positional argument(s), got 1",
  )
  expect_term_fail(
    () => {
      expand_fmt_str(ctx, mk_expr_site("fmt_str", ["\"bad {expr\""]))
    },
    "unclosed '{'",
  )
  expect_term_fail(
    () => expand_fmt_str(ctx, mk_expr_site("fmt_str", ["\"bad }\""])),
    "unmatched '}'",
  )
  expect_term_fail(
    () => {
      expand_fmt_str(ctx, mk_expr_site("fmt_str", ["\"{:z}\"", "x"]))
    },
    "unsupported format specifier",
  )
  expect_term_fail(
    () => expand_fmt_str(ctx, mk_expr_site("fmt_str", ["dynamic_tpl"])),
    "static string literal",
  )
}

///|
test "derive_visit generates tag_name, visit_children, and map_children" {
  let self_ty = @elab.Ty::Named(
    @elab.TypeRef::new("test/pkg", "MiniExpr"),
    [],
  )
  let arr_self = @elab.Ty::Named(@elab.TypeRef::new("", "Array"), [self_ty])
  let site = mk_attr_site(
    "derive_visit",
    mk_enum("MiniExpr", [
      mk_variant("Lit", fields=[mk_vfield(None, Prim(Int))]),
      mk_variant("Add", fields=[
        mk_vfield(None, self_ty),
        mk_vfield(None, self_ty),
      ]),
      mk_variant("Call", fields=[
        mk_vfield(Some("callee"), self_ty),
        mk_vfield(Some("args"), arr_self),
      ]),
    ]),
  )
  let out = expand_derive_visit(@elab.DeclCtx::mock(), site)
  let code = decl_out_quote(out).render_debug()
  assert_true(
    code.contains("pub fn MiniExpr::tag_name(self : MiniExpr) -> String"),
  )
  assert_true(code.contains("Lit(_) => \"Lit\""))
  assert_true(code.contains("pub fn MiniExpr::visit_children("))
  assert_true(code.contains("Lit(_) => ()"))
  assert_true(code.contains("#owned(self)\npub fn MiniExpr::map_children("))
  assert_true(code.contains("if __n0 == 0 { __src0 }"))
  assert_true(code.contains("Lit(_) => self"))
  assert_eq(expand_derive_visit(@elab.DeclCtx::mock(), site), out)
}

///|
test "diag_codes generates metadata and lookup methods and rejects duplicates" {
  let site = mk_attr_site(
    "diag_codes",
    mk_enum("DiagCode", [mk_variant("BadType"), mk_variant("Unused")]),
    raw_args="entries = [(BadType, \"G0101\", error, \"type mismatch\", \"check expected type\"), (Unused, \"G0102\", warning, \"unused binding\")]",
  )
  let out = expand_diag_codes(@elab.DeclCtx::mock(), site)
  let code = decl_out_quote(out).render_debug()
  assert_true(
    code.contains("#inline\npub fn DiagCode::code(self : DiagCode) -> String"),
  )
  assert_true(
    code.contains(
      "#inline\npub fn DiagCode::is_error(self : DiagCode) -> Bool",
    ),
  )
  assert_true(
    code.contains("pub fn DiagCode::title(self : DiagCode) -> String"),
  )
  assert_true(
    code.contains("pub fn DiagCode::help(self : DiagCode) -> String?"),
  )
  assert_true(
    code.contains("pub fn DiagCode::from_code(code : String) -> DiagCode?"),
  )
  assert_true(code.contains("pub fn DiagCode::all() -> Array[DiagCode]"))
  assert_eq(expand_diag_codes(@elab.DeclCtx::mock(), site), out)

  expect_decl_fail(
    () => {
      expand_diag_codes(
        @elab.DeclCtx::mock(),
        mk_attr_site(
          "diag_codes",
          mk_struct("Marker"),
          raw_args="enum = \"Dup\", (A, \"G1\", error, \"a\"), (B, \"G1\", error, \"b\")",
        ),
      )
    },
    "duplicate diagnostic code 'G1'",
  )
}

///|
test "wire: Ty::Arrow using_tys and QuoteNode SpliceLocal/SplicePat" {
  let ctx_ty : @elab.Ty = Arrow(
    params=[Prim(String)],
    using_tys=[
      Named(@elab.TypeRef::new("ui", "Composer"), []),
      Named(@elab.TypeRef::new("ui", "Theme"), []),
    ],
    ret=Prim(Unit),
    err=NoRaise,
    is_async=false,
    is_nocancel=false,
  )
  assert_eq(
    ctx_ty.to_source(),
    "(String) using (@ui.Composer, @ui.Theme) -> Unit",
  )
  let plain_ty : @elab.Ty = Arrow(
    params=[Prim(String)],
    using_tys=[],
    ret=Prim(Unit),
    err=NoRaise,
    is_async=false,
    is_nocancel=false,
  )
  assert_eq(plain_ty.to_source(), "(String) -> Unit")
  assert_true(ctx_ty != plain_ty)

  let lid : @elab.LocalId = { raw: 4, name: "count", }
  let pid : @elab.PatId = { index: 2, slot_gen: 1, body_gen: 3, }
  let q : @elab.Quote = {
    nodes: [
      Tokens("let "),
      SpliceLocal(lid),
      Tokens(" = match x { "),
      SplicePat(pid),
      Tokens(" => "),
      SpliceLocal(lid),
      Tokens(" }"),
    ],
  }
  assert_eq(
    q.render_debug(),
    "let <local#4:count> = match x { <pat#2> => <local#4:count> }",
  )
}

///|
test "wire ABI parity guard: Lit constructors, QuoteNode variants, and protocol tags match std/elab" {
  let lits : Array[(@elab.Lit, String)] = [
    (@elab.Lit::str("hi\n\"x\""), "\"hi\\n\\\"x\\\"\""),
    (@elab.Lit::int(-42), "-42"),
    (@elab.Lit::int64(9000000000L), "9000000000L"),
    (@elab.Lit::uint(7U), "7U"),
    (@elab.Lit::uint64(99UL), "99UL"),
    (@elab.Lit::u64_hex(0xCAFEUL), "0xCAFEUL"),
    (@elab.Lit::u64_hex(0UL), "0x0UL"),
    (@elab.Lit::double(3.0), "3.0"),
    (@elab.Lit::double(0.0 / 0.0), "(0.0 / 0.0)"),
    (@elab.Lit::double(1.0 / 0.0), "(1.0 / 0.0)"),
    (@elab.Lit::double(-1.0 / 0.0), "(-1.0 / 0.0)"),
    (@elab.Lit::bool(true), "true"),
    (@elab.Lit::bool(false), "false"),
    (@elab.Lit::char('\''), "'\\''"),
    (@elab.Lit::byte(b'\x7f'), "b'\\x7f'"),
    (@elab.Lit::bytes(b"ok\x00\n\"\\"), "b\"ok\\x00\\n\\\"\\\\\""),
    (@elab.Lit::bytes_from_array([b'A', b'\xff']), "b\"A\\xff\""),
  ]
  for pair in lits {
    assert_eq(pair.0.to_source(), pair.1)
  }

  let sp = @elab.Span::new(VirtualPart(site_id=1, part_idx=2), 3, 9)
  let expr_id : @elab.ExprId = { index: 4, slot_gen: 1, body_gen: 2, }
  let local_id : @elab.LocalId = { raw: 6, name: "v", }
  let pat_id : @elab.PatId = { index: 7, slot_gen: 1, body_gen: 2, }
  let qnodes : Array[@elab.QuoteNode] = [
    Tokens("let "),
    Ident(@elab.Ident::hygienic("x", { raw: 5, }, span=sp)),
    SpliceExpr(expr_id),
    SpliceLocal(local_id),
    SplicePat(pat_id),
    SpliceTy(
      Arrow(
        params=[Tuple([Prim(Int)])],
        using_tys=[],
        ret=Prim(Unit),
        err=RaisePoly,
        is_async=true,
        is_nocancel=true,
      ),
    ),
    SpliceSyntax(@elab.Syntax::from_raw("1 + 2", kind=Expr)),
    Lit(@elab.Lit::bytes(b"ab")),
    Doc("doc line"),
    ItemSep,
    Spanned(origin=sp, caps=1, exact=true, inner=[Tokens("ok")]),
  ]
  assert_eq(qnodes.length(), 11)
  let q : @elab.Quote = { nodes: qnodes, }
  let rendered = q.render_debug()
  assert_true(rendered.contains("let x<expr#4><local#6:v><pat#7>"))
  assert_true(rendered.contains("async ((Int,)) -> Unit raise? nocancel"))
  assert_true(rendered.contains("1 + 2b\"ab\""))
  assert_true(rendered.contains("/// doc line\n"))
  assert_true(rendered.contains("\n///|\nok"))

  let span_origins : Array[@elab.SpanOrigin] = [
    Empty,
    File(0),
    VirtualPart(site_id=1, part_idx=0),
  ]
  assert_eq(span_origins.length(), 3)
  let token_kinds : Array[@elab.TokenKind] = [
    Ident,
    UpperIdent,
    Keyword,
    IntLit,
    FloatLit,
    StringLit,
    CharLit,
    BytesLit,
    Punct,
    DocComment,
    Other,
  ]
  assert_eq(token_kinds.length(), 11)
  let delims : Array[@elab.DelimKind] = [Paren, Bracket, Brace]
  assert_eq(delims.length(), 3)
  let syntax_kinds : Array[@elab.SyntaxKind] = [
    AttrArgs,
    Expr,
    Type,
    Pattern,
    Block,
    Decl,
    TokenList,
    Raw,
  ]
  assert_eq(syntax_kinds.length(), 8)
  let vis_all : Array[@elab.Visibility] = [
    Private,
    Default,
    Pub,
    PubOpen,
    PubAll,
  ]
  assert_eq(vis_all.length(), 5)
  let prims : Array[@elab.PrimTy] = [
    Unit,
    Bool,
    Byte,
    Char,
    Int16,
    UInt16,
    Int,
    Int64,
    UInt,
    UInt64,
    Float,
    Double,
    String,
    Bytes,
  ]
  assert_eq(@elab.ABI_VERSION, 1)
  assert_eq(prims.length(), 14)
  let errs : Array[@elab.ErrView] = [
    NoRaise,
    RaiseAny,
    RaisePoly,
    RaisePolyTy(Error),
    RaiseTy(Error),
  ]
  assert_eq(errs.length(), 5)
  let tys : Array[@elab.Ty] = [
    Prim(Int),
    Named(@elab.TypeRef::new("p", "T"), []),
    Option(Prim(Bool)),
    Tuple([Prim(Int)]),
    NamedTuple([("a", Prim(String))]),
    Arrow(
      params=[],
      using_tys=[],
      ret=Prim(Unit),
      err=NoRaise,
      is_async=false,
      is_nocancel=false,
    ),
    TraitObj({ pkg: "", name: "Show", }),
    Label("k"),
    ConstInt(1L),
    ConstBool(true),
    Param("T"),
    Quant(0),
    Skolem(id=0, name="T", level=0),
    Opaque(kind="AssocProj", source="T::Item", handle=0),
    Meta(id=1),
    Error,
  ]
  assert_eq(tys.length(), 16)
  let adts : Array[@elab.AdtView] = [
    Newtype(
      name="N",
      pkg="",
      vis=Pub,
      type_params=[],
      inner_ty=Prim(Int),
      attrs=[],
      doc="",
      span=@elab.Span::empty(),
    ),
    OpaqueSealed(@elab.TypeRef::new("p", "S")),
    RejectedSkolem("T"),
    RejectedMeta(0),
    NotFound(@elab.TypeRef::new("p", "Missing")),
  ]
  assert_eq(adts.length(), 5)
  let impl_statuses : Array[@elab.ImplStatus] = [Found, NotFound, Stuck([1])]
  assert_eq(impl_statuses.length(), 3)
  let wake_conds : Array[@elab.WakeCond] = [WaitAll([1]), WaitAny([2])]
  assert_eq(wake_conds.length(), 2)
  let fails : Array[@elab.ElabFail] = [
    @elab.ElabFail::error("boom"),
    Postponed(WaitAll([1]), Some(Prim(Int)), @elab.Span::empty(), "wait"),
    PostponedType("L1Expr", @elab.Span::empty(), "waiting for dialect"),
    StaleHandle("stale"),
  ]
  assert_eq(fails.length(), 4)
  let decl_outs : Array[@elab.DeclOut] = [
    @elab.DeclOut::items(q),
    @elab.DeclOut::replace(q),
  ]
  assert_eq(decl_outs.length(), 2)
  let body_outs : Array[@elab.BodyOut] = [
    Unchanged,
    Replace(q),
    ReplaceWithHelpers(body=q, helpers=[q]),
  ]
  assert_eq(body_outs.length(), 3)
  let term_outs : Array[@elab.TermOut] = [
    Expr(expr_id),
    @elab.TermOut::quote(q, ty=Prim(Int), detail="d", embedded_language="sql"),
    Recovered(fallback_ty=None, keep_splices=[], embedded_language=None),
  ]
  assert_eq(term_outs.length(), 3)
}

///|
test "wire helper invariants: keywords, identifiers, unescape, csv, and nonneg ints" {
  // Keyword parity with std/elab/syntax.mbt
  for kw in [
    "fn",
    "let",
    "match",
    "given",
    "using",
    "Self",
    "lexmatch",
    "proof_assert",
    "nocancel",
    "readonly",
    "yield",
    "all",
    "open",
    "import",
    "package",
  ] {
    assert_true(is_moonbit_keyword(kw))
    assert_true(!is_valid_ident(kw))
  }
  assert_true(!is_moonbit_keyword("variant_name"))
  assert_true(is_valid_ident("variant_name"))
  assert_true(is_valid_ident("is_"))
  assert_true(!is_valid_ident(""))
  assert_true(!is_valid_ident("1abc"))
  assert_true(!is_valid_ident("bad-ident"))

  // enum_meta rejects reserved keyword as name_fn
  expect_decl_fail(
    () => {
      expand_enum_meta(
        @elab.DeclCtx::mock(),
        mk_attr_site(
          "enum_meta",
          mk_enum("E", [mk_variant("A")]),
          raw_args="name_fn=\"match\"",
        ),
      )
    },
    "valid identifier",
  )

  // String unescape, grouping parens, top-level csv/eq, and nonneg int parsing
  assert_eq(@elab.unescape_string_lit("\"a\\nb\\x41\\u{1F680}\""), Some("a\nbA🚀"))
  assert_eq(@elab.unescape_string_lit("\"bad\\u{D800}\""), None)
  assert_eq(strip_grouping_parens("((a, b))"), "a, b")
  assert_eq(strip_grouping_parens("(a) + (b)"), "(a) + (b)")
  assert_eq(
    split_top_level_csv("a=\"x,y\", b=(1, 2), c='\\','"),
    ["a=\"x,y\"", "b=(1, 2)", "c='\\','"],
  )
  assert_eq(find_top_level_eq("a==b"), None)
  assert_eq(find_top_level_eq("a=>b"), None)
  assert_eq(find_top_level_eq("k = \"a=b\""), Some(2))
  assert_eq(parse_nonneg_int("1_024"), Some(1024))
  assert_eq(parse_nonneg_int("-1"), None)
  assert_eq(parse_nonneg_int(""), None)
}

///|
test "wire: DeclSite::ItemMacro and metadata callbacks match std/elab ABI" {
  let ctx = @elab.DeclCtx::mock(pkg_name="demo/pkg")
  assert_eq(ctx.get_meta(ns="dsl.lang", key="L0"), None)
  ctx.put_meta(ns="dsl.lang", key="L0", value="schema-v1")
  assert_eq(ctx.get_meta(ns="dsl.lang", key="L0"), Some("schema-v1"))
  let site : @elab.DeclSite = ItemMacro(
    macro_alias="dsl",
    name="language",
    vis=PubAll,
    attrs=[],
    delim="{",
    body=@elab.Syntax::from_raw("L0 { enum Expr { Unit } }", kind=TokenList),
    raw_body="L0 { enum Expr { Unit } }",
    span=@elab.Span::new(File(0), 0, 24),
  )
  assert_true(site is ItemMacro(name="language", delim="{", ..))
  let mut got_postponed = false
  try {
    let _ : Unit = ctx.postpone_on_meta(
      ns="dsl.lang",
      key="L1",
      span=@elab.Span::empty(),
      reason="wait",
    )
  } catch {
    @elab.ElabFail::PostponedMeta("", "dsl.lang", "L1", _, "wait") =>
      got_postponed = true
    _ => fail("expected PostponedMeta")
  }
  assert_true(got_postponed)
}

///|
test "derive_visit: generic type args compared pairwise and pascal_to_snake handles non-BMP Unicode" {
  // Box[String] must NOT match target Box[Int] in ty_matches_target
  let box_int = @elab.Ty::Named(@elab.TypeRef::new("test/pkg", "Box"), [
    Prim(Int),
  ])
  let box_str = @elab.Ty::Named(@elab.TypeRef::new("test/pkg", "Box"), [
    Prim(String),
  ])
  assert_true(ty_matches_target(box_int, box_int, "Holder", false))
  assert_true(!ty_matches_target(box_str, box_int, "Holder", false))

  let dctx = @elab.DeclCtx::mock(
    query=@elab.QueryView::mock(
      resolve_type=fn(stx) {
        if stx.raw.trim() == "Box[Int]" {
          box_int
        } else {
          Prim(Unit)
        }
      },
    ),
  )
  let site = mk_attr_site(
    "derive_visit",
    mk_struct(
      "Holder",
      fields=[
        {
          name: "a",
          ty: box_int,
          mutable: false,
          vis: Pub,
          attrs: [],
          doc: "",
          span: @elab.Span::empty(),
        },
        {
          name: "b",
          ty: box_str,
          mutable: false,
          vis: Pub,
          attrs: [],
          doc: "",
          span: @elab.Span::empty(),
        },
      ],
    ),
    raw_args="target=\"Box[Int]\", suffix=\"box_int\"",
  )
  let out = expand_derive_visit(dctx, site)
  let code = decl_out_quote(out).render_debug()
  assert_true(code.contains("self.a"))
  assert_true(!code.contains("self.b"))

  // Non-BMP Unicode scalars in pascal_to_snake / pascal_to_screaming_snake
  assert_eq(pascal_to_snake("Foo🚀Bar"), "foo🚀bar")
  assert_eq(pascal_to_screaming_snake("Foo🚀Bar"), "FOO🚀BAR")

  // Unsupported format specifier on inline expr still rejected
  expect_term_fail(
    () => expand_fmt_str(@elab.TermCtx::mock(), mk_expr_site("fmt_str", ["\"{x:z}\""])),
    "unsupported format specifier",
  )
}

