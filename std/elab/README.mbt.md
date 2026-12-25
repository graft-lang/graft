# graft-lang/std/elab

Pure MoonBit SDK for writing [Graft](https://github.com/graft-lang/graft) macros.

## Packages

- `graft-lang/std/elab`: core macro contexts, AST views, and hygienic quoting
- `graft-lang/std/elab/schema`: declarative attribute validation and IDE support
- `graft-lang/std/elab/parse`: token stream helpers for macro arguments
- `graft-lang/std/elab/testing`: test fixtures and assertions for plain `moon test`

## Example

```gmbt
#graft.decl_elab("enum_names")
pub fn elab_enum_names(
  ctx : @elab.DeclCtx,
  site : @elab.DeclSite,
) -> @elab.DeclOut raise @elab.ElabFail {
  guard site is Attr(target=Enum(decl), ..) && decl.type_params.is_empty() else {
    ctx.fail("expected a non-generic enum", span=site.span())
  }
  let name_id = @elab.Ident::raw(decl.name, span=decl.span)
  let arms : Array[@elab.Quote] = decl.variants.map(fn(v) {
    let vid = @elab.Ident::raw(v.name, span=v.span)
    let vlit = @elab.Lit::str(v.name)
    if v.fields.is_empty() {
      @graft.quote! { $vid => $vlit }
    } else {
      @graft.quote! { $vid(..) => $vlit }
    }
  })
  let vis = decl.vis
  let item = @graft.quote! {
    $vis fn $name_id::variant_name(self : $name_id) -> String {
      match self {
        $*(arms, "\n")
      }
    }
  }
  @elab.DeclOut::items(item)
}
```
