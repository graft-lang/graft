///|
/// Canonical catalog of built-in `#graft.*` compiler directives and
/// type-level operators/kinds shared by hover and completion.

///|
priv struct GraftDirectiveSpec {
  name : String
  signature : String
  short_detail : String
  summary : String
}

///|
priv struct BuiltinTypeDoc {
  signature : String
  summary : String
}

///|
let builtin_graft_directive_specs : Array[GraftDirectiveSpec] = [
  {
    name: "monomorph",
    signature: "#graft.monomorph",
    short_detail: "Compile-time monomorphization template",
    summary: "Specializes `#inline match` branches and Match Types per call site, erasing the template from lowered `.mbt` output.",
  },
  {
    name: "erased",
    signature: "#graft.erased",
    short_detail: "Compile-time-only nominal type (erased from .mbt)",
    summary: "Declares a purely compile-time nominal type constructor for Match Types and `#inline match` (e.g. `#graft.erased pub type Cons[Car, Cdr]`). Omitted from lowered `.mbt` output and exported via `.gmbti`.",
  },
  {
    name: "phantom",
    signature: "#graft.phantom(P1, ...)",
    short_detail: "Declare intentional phantom type parameters",
    summary: "Marks listed unused type parameters on a `struct` or `enum` as intentionally phantom (e.g. `#graft.phantom(Dim)`), suppressing MoonBit's unused type variable warning while catching accidental unused parameters.",
  },
  {
    name: "specialize",
    signature: "#graft.specialize(T1, ...)",
    short_detail: "Specialize polymorphic fn for concrete types",
    summary: "Generates zero-dict fast paths for the listed types (e.g. `#graft.specialize(Array[Int], FixedArray[Int])`).",
  },
  {
    name: "export_mbt",
    signature: "#graft.export_mbt(T as name, ...)",
    short_detail: "Export concrete .mbt wrapper under strict compat",
    summary: "Exports concrete top-level `pub fn` wrappers for pure MoonBit consumers under `mbt_compat = \"strict\"` (e.g. `#graft.export_mbt(Int as id_int)`).",
  },
  {
    name: "fast_path",
    signature: "#graft.fast_path(name : String)",
    short_detail: "Register an O(n) evaluator fast path",
    summary: "Binds a standard Match Type to an O(n) compiler evaluator fast path (e.g. `#graft.fast_path(\"concat\")`).",
  },
  {
    name: "subset_op",
    signature: "#graft.subset_op(name : String)",
    short_detail: "Register a row subset operation hook",
    summary: "Marks a Match Type as a structural row subset operation (e.g. `#graft.subset_op(\"pick\")`).",
  },
  {
    name: "decl_elab",
    signature: "#graft.decl_elab(name : String, helpers? : Array[String])",
    short_detail: "Declare a Pass-1b declaration elaborator",
    summary: "Registers an in-process `graft/vm` Pass-1b declaration elaborator invoked via `#@pkg.name(...)` on items or `const X = @pkg.name!...` / `@pkg.name$|...`.",
  },
  {
    name: "body_elab",
    signature: "#graft.body_elab(name : String, helpers? : Array[String])",
    short_detail: "Declare a Pass-4 function-body elaborator",
    summary: "Registers an in-process `graft/vm` Pass-4 function-body elaborator invoked via `#@pkg.name(...)` on `fn` items.",
  },
  {
    name: "term_elab",
    signature: "#graft.term_elab(name : String)",
    short_detail: "Declare a Pass-4 transactional term elaborator",
    summary: "Registers an in-process `graft/vm` Pass-4 transactional elaborator invoked via `@pkg.name!(...)` or `@pkg.name$|...` in expression position.",
  },
  {
    name: "ide_elab",
    signature: "#graft.ide_elab(name : String)",
    short_detail: "Declare an on-demand LSP IDE elaborator",
    summary: "Registers an on-demand `graft/vm` handler providing completion, hover, go-to-definition, and semantic tokens inside a macro body.",
  },
  {
    name: "intrinsic",
    signature: "#graft.intrinsic(name : String)",
    short_detail: "Bind declaration to a compiler intrinsic",
    summary: "Connects a declaration directly to an elaboration intrinsic by name.",
  },
]

///|
let builtin_graft_expr_macro_specs : Array[GraftDirectiveSpec] = [
  {
    name: "compile_error",
    signature: "@graft.compile_error!(msg : String)",
    short_detail: "Emit compile error in an #inline match arm",
    summary: "Aborts elaboration with `msg` when the enclosing `#inline match` branch is selected (e.g. `@graft.compile_error!(\"unsupported type\")`).",
  },
  {
    name: "quote",
    signature: "@graft.quote! { ... }",
    short_detail: "Construct hygienic Quote with typed splices",
    summary: "Static type-directed quasiquote lowering `$ident`, `$(expr)`, `$*(arr, \"sep\")`, and `$$` to monomorphic `@elab.QuoteBuilder` calls (rejects bare `String` with `G0711`; no `///|` inside a single block).",
  },
]

///|
fn builtin_graft_directives() -> Array[GraftDirectiveSpec] {
  builtin_graft_directive_specs.copy()
}

///|
fn builtin_graft_expr_macros() -> Array[GraftDirectiveSpec] {
  builtin_graft_expr_macro_specs.copy()
}

///|
/// Renders concise hover documentation for built-in `#graft.*` directives
/// and `@graft.*!` expression macros.
fn format_builtin_graft_directive_hover(
  kind : String,
  name : String,
) -> String {
  let specs = match kind {
    "expr" => builtin_graft_expr_macro_specs
    "attr" => builtin_graft_directive_specs
    _ => []
  }
  for entry in specs {
    if entry.name == name {
      return "\{markdown_fence("gmbt", entry.signature)}\n\n\{entry.summary}"
    }
  }
  let syntax = match kind {
    "attr" => "#graft.\{name}"
    "expr" => "@graft.\{name}!"
    _ => "@graft.\{name}$|...|"
  }
  markdown_fence("gmbt", syntax)
}

///|
/// Looks up built-in Graft type-level operator or structural kind documentation.
fn lookup_builtin_graft_type_doc(
  name : String,
  include_structural_traits : Bool,
) -> BuiltinTypeDoc? {
  match name {
    "CompileError" =>
      Some(
        {
          signature: "type CompileError[Msg, ...]",
          summary: "Aborts type-level evaluation with a diagnostic combining string literals and reduced types.",
        },
      )
    "LabelEq" =>
      Some(
        {
          signature: "type LabelEq[A : Label, B : Label] : Bool",
          summary: "Reduces to `true` when singleton labels `A` and `B` match, `false` otherwise (e.g. `LabelEq[\"id\", \"id\"]`).",
        },
      )
    "LabelConcat" =>
      Some(
        {
          signature: "type LabelConcat[A : Label, B : Label] : Label",
          summary: "Concatenates two singleton field labels (e.g. `LabelConcat[\"user_\", \"id\"]` = `\"user_id\"`).",
        },
      )
    "LabelStripPrefix" =>
      Some(
        {
          signature: "type LabelStripPrefix[S : Label, Prefix : Label] : Option[Label]",
          summary: "Strips `Prefix` from singleton label `S`, yielding `Some[Rest]` or `None`.",
        },
      )
    "LabelSplitOnce" =>
      Some(
        {
          signature: "type LabelSplitOnce[S : Label, Sep : Label] : Option[(Label, Label)]",
          summary: "Splits singleton label `S` at the first `Sep`, yielding `Some[(Before, After)]` or `None`.",
        },
      )
    "FromStruct" =>
      Some(
        {
          signature: "type FromStruct[T] : NamedTuple",
          summary: "Reflects a nominal struct `T` as its `#(field : Type, ...)` `NamedTuple` representation.",
        },
      )
    "Label" =>
      Some(
        {
          signature: "trait Label",
          summary: "Kind for compile-time singleton field labels (e.g. `\"id\"`, `\"email\"`) used in `#(...)` keys and Match Type patterns.",
        },
      )
    "All" =>
      Some(
        {
          signature: "trait All[T, Constraint]",
          summary: "Requires every element or field of a `Tuple` / `NamedTuple` `T` to satisfy `Constraint`.",
        },
      )
    "Tuple" =>
      if include_structural_traits {
        Some(
          {
            signature: "trait Tuple",
            summary: "Sealed structural kind for positional tuples (`()`, `(T,)`, `(A, B)`). Disjoint from `NamedTuple`.",
          },
        )
      } else {
        None
      }
    "NamedTuple" =>
      if include_structural_traits {
        Some(
          {
            signature: "trait NamedTuple",
            summary: "Sealed structural kind for symmetric named tuples (`#()`, `#(a : Int, b : String)`). Disjoint from `Tuple`.",
          },
        )
      } else {
        None
      }
    _ => None
  }
}

///|
/// Renders hover documentation for built-in Graft type-level operators and structural kinds.
/// When `include_structural_traits` is false, omits `Tuple`/`NamedTuple` so `moon lsp`
/// handles them without duplication in normal non-erased code.
fn format_builtin_graft_type_hover(
  name : String,
  include_structural_traits~ : Bool = true,
) -> String? {
  match lookup_builtin_graft_type_doc(name, include_structural_traits) {
    Some({ signature, summary, }) =>
      Some("\{markdown_fence("gmbt", signature)}\n\n\{summary}")
    None => None
  }
}
