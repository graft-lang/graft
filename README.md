<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/logo.svg">
    <img alt="Graft logo" src="assets/logo.svg" width="80">
  </picture>
</p>

# Graft

English | [简体中文](README.zh-CN.md)

A language extension for [MoonBit](https://www.moonbitlang.com/) that compiles to plain `.mbt`.

- [Overview](#overview)
- [Examples](#examples)
- [Features](#features)
- [Quick Start](#quick-start)
- [Build from Source](#build-from-source)
- [Ecosystem](#ecosystem)
- [License](#license)

## Overview

Graft (`.gmbt`) extends MoonBit with type-level programming, higher-kinded traits, scoped implicits, and type-aware elaborator macros, while staying compatible with existing MoonBit code and tooling.

Every `.gmbt` file compiles down to standard `.mbt` before `moonc` runs. Plain `.mbt` files in the same package are left untouched, `moonc` still handles optimization and codegen (`native`, `wasm-gc`, `js`), and published Graft libraries can be imported directly from plain MoonBit projects with no dependency on Graft.

Graft is self-hosted in `.gmbt`. It is still in early development, so syntax and compiler APIs may change.

## Examples

**Declarative UI / builder DSL** (context functions + trailing blocks, no macros)

```gmbt
pub fn vstack(
  spacing~ : Int = 0,
  body : () using (Composer) -> Unit,
) using (c : Composer) -> Unit { ... }

pub fn dashboard(items : Array[String]) -> Ui {
  render {
    vstack(spacing=8) {
      card("Inbox") {
        for_each(items) { item =>
          text(item)
        }
      }
      button("Refresh") { reload() }
    }
  }
}
```

**Tagged-string macros** (embedded SQL, routes, and custom DSLs)

```gmbt
// Parsed, checked, and typed at compile time by user-space elaborators
let user = @sql.query$"SELECT id, name FROM users WHERE id = \{uid}"
println("\{user.id}: \{user.name}")

let ep = @http.route$"/users/\{id}/posts/\{slug}"
```

**Type-level programming** (match types, named tuples, and multiline `#|` type literals)

```gmbt
// Idempotent SQL LEFT JOIN row projection (never double-wraps Option[T])
pub type Nullable[T] = match T {
  Option[U] => Option[U]
  Other => Option[Other]
}
pub type LeftJoin[L : NamedTuple, R : NamedTuple] =
  @tuple.Concat[L, @tuple.Map[R, Nullable]]

// Evaluate Lisp inside the type checker
let out = @tuple.label_name[
  RunLisp[
    #|((lambda (x y) (cons y (cons x (quote ()))))
    #| (quote first) (quote second))
  ],
]() // lowers to plain MoonBit constant: "(second first)"
```

More examples live in [`examples/`](examples/).

## Features

**Type system**
- Match types for type-level computation
- Associated types, generic associated types (GATs), and higher-kinded traits (`where Self[_]`)
- Positional tuples, `#(...)` named tuples, compile-time row operations, and struct projection (`FromStruct`)
- Compile-time specialization and monomorphization

**Syntax & DSLs**
- Block-local `using` / `given` implicits and context function types
- Trailing block syntax for DSLs and builders

**Elaboration & macros**
- Type-aware elaborators written in plain MoonBit ([`std/elab`](std/elab/)): declaration, body, term, and tagged-string macros (`#@pkg.attr`, `@pkg.macro!`, `@pkg.tag$"..."`)
- Type/ADT queries, multi-wave postponement, and hygienic quoting (`@graft.quote!`) executed in an in-process VM
- IDE elaborators (`ide_elab`) for custom LSP completion, hover, go-to-definition, and semantic tokens

**Tooling**
- `graft` CLI wrapping `moon` (`check`, `test`, `fmt`, `run`, `publish`, etc.)
- Incremental language server (`graft lsp`) with source-mapped diagnostics, hover, go-to-definition, inlay hints, rename, and formatting
- Editor support: [VS Code](https://github.com/graft-lang/vscode-graft), [Neovim](https://github.com/graft-lang/graft.nvim), [Zed](https://github.com/graft-lang/zed-graft), [Emacs](https://github.com/graft-lang/graft-ts-mode), Helix, and a [Tree-sitter grammar](https://github.com/graft-lang/tree-sitter-graft) (see [Editors & LSP docs](https://graft-lang.org/docs/editors/))

## Quick Start

### Option 1: Install prebuilt binary (recommended, instant)

Prebuilt native binaries (`graft`) are published for `linux-x86_64`, `linux-aarch64`, `darwin-aarch64` (Apple Silicon), and `windows-x86_64`. The installer verifies `SHA256SUMS` and installs into `~/.moon/bin`:

```bash
# Linux (x86_64 / aarch64) & macOS (Apple Silicon)
curl -fsSL https://graft-lang.org/install.sh | sh
```

```powershell
# Windows (x86_64 PowerShell)
irm https://graft-lang.org/install.ps1 | iex
```

You can also download archives directly from [GitHub Releases](https://github.com/graft-lang/graft/releases/latest) or pin a version with `GRAFT_VERSION=v0.2.3`.

### Option 2: Build from Mooncakes

```bash
moon install graft-lang/graft
```

```bash
graft new --lib my_lib
cd my_lib
graft check --target native
graft test --target native
```

## Build from Source

Because Graft is self-hosted, install the published CLI first on a fresh machine, then run the bootstrap script:

```bash
moon install graft-lang/graft
moon run scripts/bootstrap.mbtx -- --test
```

## Ecosystem

- [`graft-lang/x`](https://github.com/graft-lang/x): extra libraries and macros
- [`graft-lang/vscode-graft`](https://github.com/graft-lang/vscode-graft): VS Code extension (LSP, syntax highlighting, generated `.mbt` & CST inspection)
- [`graft-lang/tree-sitter-graft`](https://github.com/graft-lang/tree-sitter-graft): Tree-sitter grammar and queries for `.gmbt` / `.gmbti`
- [`graft-lang/graft.nvim`](https://github.com/graft-lang/graft.nvim): Neovim plugin (`lazy.nvim`, LSP, Tree-sitter queries, inspection commands)
- [`graft-lang/zed-graft`](https://github.com/graft-lang/zed-graft): Zed extension (`graft lsp` + Tree-sitter)
- [`graft-lang/graft-ts-mode`](https://github.com/graft-lang/graft-ts-mode): Emacs 29+ major mode (`treesit` + `eglot`)
- [`graft-lang/play.graft-lang.org`](https://github.com/graft-lang/play.graft-lang.org): browser playground ([play.graft-lang.org](https://play.graft-lang.org))
- [`graft-lang/graft-lang.org`](https://github.com/graft-lang/graft-lang.org): website, documentation, and installer scripts ([graft-lang.org](https://graft-lang.org))

## License

Apache-2.0. See [`LICENSE`](LICENSE).
