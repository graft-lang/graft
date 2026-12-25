# std

English | [简体中文](README.zh-CN.md)

Standard library built into [Graft](https://github.com/graft-lang/graft).

`std` ships inside `graft_cli` and needs no `moon.mod` entry. Declare packages under `uses` in `graft.pkg` (for example `"graft-lang/std/tuple"` or `"graft-lang/std/elab"`). Higher-level macros and libraries live in [`graft-lang/x`](https://github.com/graft-lang/x).

## Packages

| Package | Description |
| --- | --- |
| [`tuple`](tuple/README.md) | Positional tuples, named tuples, struct-to-row projection, and type equality |
| [`elab`](elab/README.md) | Pure MoonBit SDK for writing Graft macros |
| `elab/schema` | Declarative attribute schemas with LSP completion and hover |
| `elab/parse` | Token parser helpers for macro inputs |
| `elab/testing` | Test harnesses and assertions for unit-testing macros |

## Build & test

```bash
moon check --target native && moon test --target native
graft_cli check --target native && graft_cli test --target native
```

## License

Apache-2.0. See [`LICENSE`](LICENSE).
