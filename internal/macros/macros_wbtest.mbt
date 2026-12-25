///|
fn hex_nibble_char(v : Int32) -> Char {
  let n = v & 0x0f
  if n < 10 {
    (0x30 + n).unsafe_to_char()
  } else {
    (0x61 + (n - 10)).unsafe_to_char()
  }
}

///|
fn escape_string_lit(s : String) -> String {
  let buf = StringBuilder()
  buf.write_char('"')
  for ch in s {
    let cp = ch.to_int()
    match ch {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      '\u{0}' => buf.write_string("\\u{0}")
      _ =>
        if cp < 0x20 || cp == 0x7f {
          buf.write_string("\\x")
          buf.write_char(hex_nibble_char(cp >> 4))
          buf.write_char(hex_nibble_char(cp & 0x0f))
        } else {
          buf.write_char(ch)
        }
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
fn escape_char_lit(ch : Char) -> String {
  let cp = ch.to_int()
  match ch {
    '\'' => "'\\''"
    '\\' => "'\\\\'"
    '\n' => "'\\n'"
    '\r' => "'\\r'"
    '\t' => "'\\t'"
    '\u{0}' => "'\\u{0}'"
    _ =>
      if cp < 0x20 || cp == 0x7f {
        let buf = StringBuilder()
        buf.write_string("'\\x")
        buf.write_char(hex_nibble_char(cp >> 4))
        buf.write_char(hex_nibble_char(cp & 0x0f))
        buf.write_char('\'')
        buf.to_string()
      } else {
        "'\{ch}'"
      }
  }
}

///|
fn Ident::to_source(self : Ident) -> String {
  match self.pkg {
    Some(p) if !p.is_empty() => "@\{p}.\{self.name}"
    _ => self.name
  }
}

///|
fn PrimTy::to_source(self : PrimTy) -> String {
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
fn TypeRef::to_source(self : TypeRef) -> String {
  if self.pkg.is_empty() {
    self.name
  } else {
    "@\{self.pkg}.\{self.name}"
  }
}

///|
fn Ty::to_source(self : Ty) -> String {
  match self {
    Prim(p) => PrimTy::to_source(p)
    Named(tr, args) =>
      if args.is_empty() {
        TypeRef::to_source(tr)
      } else {
        let rendered = args.map(Ty::to_source).join(", ")
        "\{TypeRef::to_source(tr)}[\{rendered}]"
      }
    Option(inner) =>
      match inner {
        Arrow(..) => "(\{Ty::to_source(inner)})?"
        _ => "\{Ty::to_source(inner)}?"
      }
    Tuple(elems) =>
      if elems.length() == 1 {
        "(\{Ty::to_source(elems[0])},)"
      } else {
        let rendered = elems.map(Ty::to_source).join(", ")
        "(\{rendered})"
      }
    NamedTuple(fields) => {
      let rendered = fields
        .map(fn(f) { "\{f.0} : \{Ty::to_source(f.1)}" })
        .join(", ")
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
      buf.write_string(Ty::to_source(ret))
      match err {
        NoRaise => ()
        RaiseAny => buf.write_string(" raise")
        RaisePoly => buf.write_string(" raise?")
        RaisePolyTy(e) => {
          buf.write_string(" raise? ")
          buf.write_string(Ty::to_source(e))
        }
        RaiseTy(e) => {
          buf.write_string(" raise ")
          buf.write_string(Ty::to_source(e))
        }
      }
      if is_nocancel {
        buf.write_string(" nocancel")
      }
      buf.to_string()
    }
    TraitObj(tr) =>
      if tr.pkg.is_empty() {
        "&\{tr.name}"
      } else {
        "&@\{tr.pkg}.\{tr.name}"
      }
    Label(s) => escape_string_lit(s)
    ConstInt(n) => n.to_string()
    ConstBool(b) => if b { "true" } else { "false" }
    Param(name) => name
    Quant(id) => "q\{id}"
    Skolem(name~, ..) => name
    Opaque(source~, ..) => source
    Meta(id~) => "?\{id}"
    Error => "_"
  }
}

///|
fn hex_nibble_upper(v : Int) -> Char {
  let n = v & 0x0f
  if n < 10 {
    (0x30 + n).unsafe_to_char()
  } else {
    (0x41 + (n - 10)).unsafe_to_char()
  }
}

///|
fn format_byte_lit(b : Byte) -> String {
  let v = b.to_int()
  let buf = StringBuilder()
  buf.write_string("b'\\x")
  buf.write_char(hex_nibble_char((v >> 4) & 0xf))
  buf.write_char(hex_nibble_char(v & 0xf))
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
        buf.write_char(hex_nibble_char((v >> 4) & 0xf))
        buf.write_char(hex_nibble_char(v & 0xf))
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
fn Lit::to_source(self : Lit) -> String {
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
fn render_quote_nodes(buf : StringBuilder, nodes : Array[QuoteNode]) -> Unit {
  for node in nodes {
    match node {
      Tokens(s) => buf.write_string(s)
      Ident(id) => buf.write_string(Ident::to_source(id))
      SpliceExpr(id) => buf.write_string("<expr#\{id.index}>")
      SpliceLocal(id) => buf.write_string("<local#\{id.raw}:\{id.name}>")
      SplicePat(id) => buf.write_string("<pat#\{id.index}>")
      SpliceTy(ty) => buf.write_string(Ty::to_source(ty))
      SpliceSyntax(stx) => buf.write_string(stx.raw)
      Lit(lit) => buf.write_string(Lit::to_source(lit))
      Doc(text) =>
        for line in text.split("\n") {
          let line_str = line.to_owned()
          if line_str.is_empty() {
            buf.write_string("///\n")
          } else {
            buf.write_string("/// \{line_str}\n")
          }
        }
      ItemSep => buf.write_string("\n///|\n")
      Spanned(inner~, ..) => render_quote_nodes(buf, inner)
    }
  }
}

///|
fn Quote::render_debug(self : Quote) -> String {
  let buf = StringBuilder()
  render_quote_nodes(buf, self.nodes)
  buf.to_string()
}

///|
fn parse_mock_ty(raw : String) -> Ty {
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
        Option(parse_mock_ty(inner))
      } else if s.find("[") is Some(bi) && s.has_suffix("]") {
        let head = s.clamped_view(start=0, end=bi).to_owned().trim().to_owned()
        let inner = s.clamped_view(start=bi + 1, end=s.length() - 1).to_owned()
        let args = split_top_level_csv(inner).map(parse_mock_ty)
        if head == "Option" && args.length() == 1 {
          Option(args[0])
        } else {
          Named(TypeRef::new("", head), args)
        }
      } else if unwrap_paren_tuple(s) is Some(inner) {
        let elems = split_top_level_csv(inner).map(parse_mock_ty)
        if elems.length() == 1 {
          elems[0]
        } else {
          Tuple(elems)
        }
      } else {
        Named(TypeRef::new("", s), [])
      }
  }
}

///|
fn QueryView::mock(
  pkg_name~ : String = "test/pkg",
  decls~ : Array[DeclView] = [],
) -> QueryView {
  {
    pkg_name_fn: fn() { pkg_name },
    lookup_decl_fn: fn(_pkg, _name) { None },
    pkg_decls_fn: fn(_attr) { decls.copy() },
    resolve_type_fn: fn(stx) { parse_mock_ty(stx.raw) },
    inspect_adt_fn: fn(ty) { NotFound(TypeRef::new("", Ty::to_source(ty))) },
    lookup_adt_def_fn: fn(tr) { NotFound(tr) },
    get_meta_fn: fn(_pkg, _ns, _key) { None },
  }
}

///|
fn DeclCtx::mock(pkg_name~ : String = "test/pkg") -> DeclCtx {
  let mut next_scope = 1
  let meta_store : Map[String, String] = Map([])
  let qv = {
    ..QueryView::mock(pkg_name~),
    get_meta_fn: fn(pkg, ns, key) {
      let target_pkg = if pkg.is_empty() { pkg_name } else { pkg }
      meta_store.get("\{target_pkg}\u{0}\{ns}\u{0}\{key}")
    },
  }
  {
    query_view: qv,
    fresh_scope_fn: fn() {
      let id = next_scope
      next_scope = next_scope + 1
      { raw: id, }
    },
    emit_diag_fn: fn(_d) { () },
    record_hover_fn: fn(_h) { () },
    record_symref_fn: fn(_s) { () },
    record_semtok_fn: fn(_t) { () },
    postpone_on_type_fn: fn(name, span, reason) raise ElabFail {
      raise ElabFail::PostponedType(name, span, reason)
    },
    put_meta_fn: fn(ns, key, value) {
      meta_store["\{pkg_name}\u{0}\{ns}\u{0}\{key}"] = value
    },
    postpone_on_meta_fn: fn(pkg, ns, key, span, reason) raise ElabFail {
      raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
    },
  }
}

///|
fn decl_out_quote(out : DeclOut) -> Quote {
  out.items
}

///|
fn decl_out_detail(out : DeclOut) -> String {
  out.detail
}

///|
fn TermCtx::mock(
  pkg_name~ : String = "test/pkg",
  elab_expr? : (Syntax, Ty?) -> ElabExpr raise ElabFail,
) -> TermCtx {
  let mut next_scope = 1
  let mut next_expr = 0
  let elab_expr_fn = match elab_expr {
    Some(f) => f
    None =>
      (stx, expected) => {
        let idx = next_expr
        next_expr = next_expr + 1
        let ty = match expected {
          Some(t) => t
          None => Prim(Int)
        }
        {
          id: { index: idx, slot_gen: 0, body_gen: 0, },
          ty,
          span: stx.span,
          is_postponed: false,
        }
      }
  }
  {
    query_view: QueryView::mock(pkg_name~),
    expected_ty_fn: fn() { None },
    result_meta_fn: fn() { 0 },
    elab_expr_fn,
    elab_type_fn: fn(stx) { parse_mock_ty(stx.raw) },
    fresh_meta_fn: fn(_hint) { Meta(id=0) },
    zonk_fn: fn(ty) { ty },
    unify_fn: fn(_a, _b, _sp) { () },
    try_unify_fn: fn(_a, _b) { true },
    checkpoint_fn: fn() { 0 },
    commit_fn: fn(_cp) { () },
    rollback_fn: fn(_cp) { () },
    postpone_fn: fn(cond, known_ty, span, reason) raise ElabFail {
      raise ElabFail::Postponed(cond, known_ty, span, reason)
    },
    locals_fn: fn() { [] },
    lookup_given_fn: fn(_ty) { NotFound },
    has_impl_fn: fn(_ty, _tr) { NotFound },
    error_expr_fn: fn(_ty, _sp) { { index: -1, slot_gen: 0, body_gen: 0, } },
    discard_expr_fn: fn(_id) { () },
    fresh_scope_fn: fn() {
      let id = next_scope
      next_scope = next_scope + 1
      { raw: id, }
    },
    emit_diag_fn: fn(_d) { () },
    record_hover_fn: fn(_h) { () },
    record_symref_fn: fn(_s) { () },
    record_semtok_fn: fn(_t) { () },
    postpone_on_meta_fn: fn(pkg, ns, key, span, reason) raise ElabFail {
      raise ElabFail::PostponedMeta(pkg, ns, key, span, reason)
    },
  }
}

///|
fn mk_vfield(label : String?, ty : Ty) -> VariantFieldView {
  { label, ty, mutable: false, span: Span::empty(), }
}

///|
fn mk_variant(
  name : String,
  fields~ : Array[VariantFieldView] = [],
  doc~ : String = "",
) -> VariantView {
  { name, fields, tag: None, attrs: [], doc, span: Span::empty(), }
}

///|
fn mk_enum(
  name : String,
  variants : Array[VariantView],
  vis~ : Visibility = PubAll,
  type_params~ : Array[String] = [],
) -> DeclView {
  Enum({
    name,
    pkg: "test/pkg",
    vis,
    is_error: false,
    type_params,
    variants,
    attrs: [],
    doc: "",
    span: Span::empty(),
  })
}

///|
fn mk_struct(
  name : String,
  fields~ : Array[FieldView] = [],
  vis~ : Visibility = PubAll,
  type_params~ : Array[String] = [],
) -> DeclView {
  Struct({
    name,
    pkg: "test/pkg",
    vis,
    type_params,
    fields,
    attrs: [],
    doc: "",
    span: Span::empty(),
  })
}

///|
fn mk_attr_site(
  name : String,
  target : DeclView,
  raw_args~ : String = "",
) -> DeclSite {
  Attr(
    macro_alias="graft_macros",
    name~,
    target~,
    args=Syntax::from_raw(raw_args, kind=AttrArgs),
    span=Span::empty(),
  )
}

///|
fn mk_expr_site(name : String, raw_args : Array[String]) -> TermSite {
  Expr(
    macro_alias="graft_macros",
    name~,
    delim="()",
    args=raw_args.map(fn(s) { Syntax::from_raw(s, kind=Expr) }),
    raw_body=raw_args.join(", "),
    span=Span::empty(),
  )
}

///|
fn expect_decl_fail(
  f : () -> DeclOut raise ElabFail,
  needle : String,
) -> Unit raise {
  let mut msg = ""
  let mut failed = false
  ignore(f()) catch {
    ElabFail::Failed(diag) => {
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
  f : () -> TermOut raise ElabFail,
  needle : String,
) -> Unit raise {
  let mut msg = ""
  let mut failed = false
  ignore(f()) catch {
    ElabFail::Failed(diag) => {
      failed = true
      msg = diag.message
    }
    other => fail("expected Failed, got \{Debug::to_repr(other)}")
  }
  assert_true(failed)
  assert_true(msg.contains(needle))
}

///|
fn term_quote_debug(out : TermOut) -> String raise {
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
  let ctx = DeclCtx::mock()
  let ty_ref = Ty::Named(TypeRef::new("", "Ty"), [])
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
  assert_eq(expand_enum_meta(DeclCtx::mock(), site), out)
}

///|
test "enum_meta supports generic enums, single-variant enums, private visibility, and options" {
  let ctx = DeclCtx::mock()
  let gen_out = expand_enum_meta(
    ctx,
    mk_attr_site(
      "enum_meta",
      mk_enum(
        "Outcome",
        [
          mk_variant("OkVal", fields=[mk_vfield(None, Skolem(id=0, name="T", level=0))]),
          mk_variant("ErrVal", fields=[mk_vfield(None, Skolem(id=1, name="E", level=0))]),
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
  let ctx = DeclCtx::mock()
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
  let ctx = DeclCtx::mock()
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
  assert_eq(expand_diag_table(DeclCtx::mock(), site), out)
}

///|
test "diag_table supports code-named enums, prefix auto-numbering, and variant doc tags" {
  let ctx = DeclCtx::mock()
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
  let ctx = DeclCtx::mock()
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
  let mk_ctx = fn() {
    let mut n = 0
    TermCtx::mock(pkg_name="graft-lang/graft/cli", elab_expr=fn(
      stx,
      expected,
    ) {
      let idx = n
      n = n + 1
      let ty : Ty = match expected {
        Some(t) => t
        None => if stx.raw == "name" { Prim(String) } else { Prim(Int) }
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
    "sb", "\"error[{code:s}] at {span.line}:{span.col} ({Foo::bar(x):x}): {msg}\"",
  ])
  let out = expand_sb_fmt(mk_ctx(), inline_site)
  let code = term_quote_debug(out)
  assert_true(code.contains("let __sb : StringBuilder = <expr#0>"))
  assert_true(code.contains("__sb.write_string(\"error[\")"))
  assert_true(code.contains("__sb.write_string(code)"))
  assert_true(code.contains("Show::output(span.line, __sb)"))
  assert_true(code.contains("__sb.write_char(':')"))
  assert_true(code.contains("(Foo::bar(x)).to_string(radix=16)"))
  assert_true(code.contains("Show::output(msg, __sb)"))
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
  let ctx = TermCtx::mock(pkg_name="graft-lang/graft/elab")
  let const_code = term_quote_debug(
    expand_fmt_str(
      ctx,
      mk_expr_site("fmt_str", ["\"hello {{world}}\""]),
    ),
  )
  assert_eq(const_code, "\"hello {world}\"")

  let dyn_code = term_quote_debug(
    expand_fmt_str(
      TermCtx::mock(pkg_name="graft-lang/graft/elab"),
      mk_expr_site("fmt_str", ["\"{tag:s}[{}]\"", "idx"]),
    ),
  )
  assert_true(dyn_code.contains("let __sb = StringBuilder()"))
  assert_true(dyn_code.contains("__sb.write_string(tag)"))
  assert_true(dyn_code.contains("__sb.write_char('[')"))
  assert_true(dyn_code.contains("Show::output(<expr#0>, __sb)"))
  assert_true(dyn_code.contains("__sb.write_char(']')"))
  assert_true(dyn_code.contains("__sb.to_string()"))
}

///|
test "sb_fmt and fmt_str reject malformed templates and arity mismatches" {
  let ctx = TermCtx::mock()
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
  let self_ty = Ty::Named(
    TypeRef::new("test/pkg", "MiniExpr"),
    [],
  )
  let arr_self = Ty::Named(TypeRef::new("", "Array"), [self_ty])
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
  let out = expand_derive_visit(DeclCtx::mock(), site)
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
  assert_eq(expand_derive_visit(DeclCtx::mock(), site), out)
}

///|
test "diag_codes generates metadata and lookup methods and rejects duplicates" {
  let site = mk_attr_site(
    "diag_codes",
    mk_enum("DiagCode", [mk_variant("BadType"), mk_variant("Unused")]),
    raw_args="entries = [(BadType, \"G0101\", error, \"type mismatch\", \"check expected type\"), (Unused, \"G0102\", warning, \"unused binding\")]",
  )
  let out = expand_diag_codes(DeclCtx::mock(), site)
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
  assert_eq(expand_diag_codes(DeclCtx::mock(), site), out)

  expect_decl_fail(
    () => {
      expand_diag_codes(
        DeclCtx::mock(),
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
  let ctx_ty : Ty = Arrow(
    params=[Prim(String)],
    using_tys=[
      Named(TypeRef::new("ui", "Composer"), []),
      Named(TypeRef::new("ui", "Theme"), []),
    ],
    ret=Prim(Unit),
    err=NoRaise,
    is_async=false,
    is_nocancel=false,
  )
  assert_eq(
    Ty::to_source(ctx_ty),
    "(String) using (@ui.Composer, @ui.Theme) -> Unit",
  )
  let plain_ty : Ty = Arrow(
    params=[Prim(String)],
    using_tys=[],
    ret=Prim(Unit),
    err=NoRaise,
    is_async=false,
    is_nocancel=false,
  )
  assert_eq(Ty::to_source(plain_ty), "(String) -> Unit")
  assert_true(ctx_ty != plain_ty)

  let lid : LocalId = { raw: 4, name: "count", }
  let pid : PatId = { index: 2, slot_gen: 1, body_gen: 3, }
  let q : Quote = {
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
  // All 11 Lit variants & constructors matching std/elab/quote.mbt + host decode_vm_lit_source
  let lits : Array[(Lit, String)] = [
    (Lit::str("hi\n\"x\""), "\"hi\\n\\\"x\\\"\""),
    (Lit::int(-42), "-42"),
    (Lit::int64(9000000000L), "9000000000L"),
    (Lit::uint(7U), "7U"),
    (Lit::uint64(99UL), "99UL"),
    (Lit::u64_hex(0xCAFEUL), "0xCAFEUL"),
    (Lit::u64_hex(0UL), "0x0UL"),
    (Lit::double(3.0), "3.0"),
    (Lit::double(0.0 / 0.0), "(0.0 / 0.0)"),
    (Lit::double(1.0 / 0.0), "(1.0 / 0.0)"),
    (Lit::double(-1.0 / 0.0), "(-1.0 / 0.0)"),
    (Lit::bool(true), "true"),
    (Lit::bool(false), "false"),
    (Lit::char('\''), "'\\''"),
    (Lit::byte(b'\x7f'), "b'\\x7f'"),
    (Lit::bytes(b"ok\x00\n\"\\"), "b\"ok\\x00\\n\\\"\\\\\""),
    (Lit::bytes_from_array([b'A', b'\xff']), "b\"A\\xff\""),
  ]
  for pair in lits {
    assert_eq(pair.0.to_source(), pair.1)
  }

  // All 11 QuoteNode variants
  let sp = Span::new(VirtualPart(site_id=1, part_idx=2), 3, 9)
  let expr_id : ExprId = { index: 4, slot_gen: 1, body_gen: 2, }
  let local_id : LocalId = { raw: 6, name: "v", }
  let pat_id : PatId = { index: 7, slot_gen: 1, body_gen: 2, }
  let qnodes : Array[QuoteNode] = [
    Tokens("let "),
    Ident(Ident::hygienic("x", { raw: 5, }, span=sp)),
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
    SpliceSyntax(Syntax::from_raw("1 + 2", kind=Expr)),
    Lit(Lit::bytes(b"ab")),
    Doc("doc line"),
    ItemSep,
    Spanned(origin=sp, caps=1, exact=true, inner=[Tokens("ok")]),
  ]
  assert_eq(qnodes.length(), 11)
  let q : Quote = { nodes: qnodes, }
  let rendered = q.render_debug()
  assert_true(rendered.contains("let x<expr#4><local#6:v><pat#7>"))
  assert_true(rendered.contains("async ((Int,)) -> Unit raise? nocancel"))
  assert_true(rendered.contains("1 + 2b\"ab\""))
  assert_true(rendered.contains("/// doc line\n"))
  assert_true(rendered.contains("\n///|\nok"))

  // Exhaustive ABI tag sanity across wire enums (guards against silent tag drift vs std/elab)
  let span_origins : Array[SpanOrigin] = [
    Empty,
    File(0),
    VirtualPart(site_id=1, part_idx=0),
  ]
  assert_eq(span_origins.length(), 3)
  let token_kinds : Array[TokenKind] = [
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
  let delims : Array[DelimKind] = [Paren, Bracket, Brace]
  assert_eq(delims.length(), 3)
  let syntax_kinds : Array[SyntaxKind] = [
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
  let vis_all : Array[Visibility] = [Private, Default, Pub, PubOpen, PubAll]
  assert_eq(vis_all.length(), 5)
  let prims : Array[PrimTy] = [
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
  assert_eq(ABI_VERSION, 1)
  assert_eq(prims.length(), 14)
  let errs : Array[ErrView] = [
    NoRaise,
    RaiseAny,
    RaisePoly,
    RaisePolyTy(Error),
    RaiseTy(Error),
  ]
  assert_eq(errs.length(), 5)
  let tys : Array[Ty] = [
    Prim(Int),
    Named(TypeRef::new("p", "T"), []),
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
  let adts : Array[AdtView] = [
    Newtype(
      name="N",
      pkg="",
      vis=Pub,
      type_params=[],
      inner_ty=Prim(Int),
      attrs=[],
      doc="",
      span=Span::empty(),
    ),
    OpaqueSealed(TypeRef::new("p", "S")),
    RejectedSkolem("T"),
    RejectedMeta(0),
    NotFound(TypeRef::new("p", "Missing")),
  ]
  assert_eq(adts.length(), 5)
  let impl_statuses : Array[ImplStatus] = [Found, NotFound, Stuck([1])]
  assert_eq(impl_statuses.length(), 3)
  let wake_conds : Array[WakeCond] = [WaitAll([1]), WaitAny([2])]
  assert_eq(wake_conds.length(), 2)
  let fails : Array[ElabFail] = [
    ElabFail::error("boom"),
    Postponed(WaitAll([1]), Some(Prim(Int)), Span::empty(), "wait"),
    PostponedType("L1Expr", Span::empty(), "waiting for dialect"),
    StaleHandle("stale"),
  ]
  assert_eq(fails.length(), 4)
  let decl_outs : Array[DeclOut] = [DeclOut::items(q)]
  assert_eq(decl_outs.length(), 1)
  let body_outs : Array[BodyOut] = [
    Unchanged,
    Replace(q),
    ReplaceWithHelpers(body=q, helpers=[q]),
  ]
  assert_eq(body_outs.length(), 3)
  let term_outs : Array[TermOut] = [
    Expr(expr_id),
    TermOut::quote(q, ty=Prim(Int), detail="d", embedded_language="sql"),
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
        DeclCtx::mock(),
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
  assert_eq(unescape_string_lit("\"a\\nb\\x41\\u{1F680}\""), Some("a\nbA🚀"))
  assert_eq(unescape_string_lit("\"bad\\u{D800}\""), None)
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
  let ctx = DeclCtx::mock(pkg_name="demo/pkg")
  assert_eq((ctx.query_view.get_meta_fn)("", "nanopass.lang", "L0"), None)
  (ctx.put_meta_fn)("nanopass.lang", "L0", "schema-v1")
  assert_eq(
    (ctx.query_view.get_meta_fn)("", "nanopass.lang", "L0"),
    Some("schema-v1"),
  )
  let site : DeclSite = ItemMacro(
    macro_alias="nanopass",
    name="language",
    vis=PubAll,
    attrs=[],
    delim="{",
    body=Syntax::from_raw("L0 { enum Expr { Unit } }", kind=TokenList),
    raw_body="L0 { enum Expr { Unit } }",
    span=Span::new(File(0), 0, 24),
  )
  assert_true(site is ItemMacro(name="language", delim="{", ..))
  let mut got_postponed = false
  try {
    (ctx.postpone_on_meta_fn)("", "nanopass.lang", "L1", Span::empty(), "wait")
  } catch {
    PostponedMeta("", "nanopass.lang", "L1", _, "wait") => got_postponed = true
    _ => fail("expected PostponedMeta")
  }
  assert_true(got_postponed)
}

