///|
pub using @quote {
  type Indent,
  comma,
  comma_trailing,
  escape_bytes,
  escape_string,
  escape_utf8_bytes,
  format_ident,
  hex_u32,
  hex_u64,
  interp,
  is_keyword,
  lines,
  prefix_ident,
  sanitize_ident,
  semi,
  suffix_ident,
  to_pascal_case,
  to_screaming_snake,
  to_snake_case,
  validate_expr,
  validate_items,
  validate_type,
  when,
  when_some,
}

///|
pub using @emit { type Chunk, type Emitter, type FileBuilder }

///|
pub using @attr { type Attr, type AttrArg, type AttrValue, parse_int64 }

///|
pub using @syn {
  type Decl,
  type EnumDecl,
  type ErrorKind,
  type FieldDecl,
  type FuncDecl,
  type ImplDecl,
  type MbtiFile,
  type SourceFile,
  type Span,
  type StructDecl,
  type StructKind,
  type TraitDecl,
  type TypeAliasDecl,
  type TypeExpr,
  type VariantDecl,
  type Visibility,
  parse_file,
  parse_mbti,
  parse_type,
}

///|
pub using @sema {
  type AdtView,
  type Env,
  type ErrTy,
  type FieldView,
  type ImplRule,
  type Instance,
  type PkgImport,
  type PrimTy,
  type Scc,
  type SemaError,
  type TraitId,
  type Ty,
  type TypeId,
  type VariantParamView,
  type VariantView,
}

///|
pub using @elab {
  type BlockedTask,
  type CompanionFile,
  type CoreArm,
  type CoreDecl,
  type CoreExpr,
  type CoreField,
  type CoreInterpPart,
  type CoreParam,
  type CoreParamKind,
  type CorePat,
  type CoreVariant,
  type CoreVariantParam,
  type Diagnostic,
  type ElabCheckpoint,
  type ElabError,
  type HoleId,
  type InfoEntry,
  type InfoKind,
  type InfoNode,
  type InfoTree,
  type Literal,
  type LocalId,
  type MetaCheckpoint,
  type MetaCtx,
  type MetaId,
  type PostponeOutcome,
  type ScopeId,
  type ScopeKind,
  type Severity,
  type UnsolvedMeta,
  type WakeCond,
}

///|
pub using @lower { type LowerResult, type SegmentMap, lower_decls }

///|
/// Parses a batch of `(path, source)` pairs into structured `SourceFile`s.
pub fn parse_sources(
  sources : Array[(String, String)],
) -> Array[@syn.SourceFile] raise @syn.SynError {
  let out : Array[@syn.SourceFile] = []
  for pair in sources {
    let (path, content) = pair
    out.push(@syn.parse_file(content, path~))
  }
  out
}
