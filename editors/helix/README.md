# Graft Helix Configuration

Merge `languages.toml` into `~/.config/helix/languages.toml`.

## Features

- Attaches `graft lsp` for `.gmbt` files with roots `moon.mod` and `moon.work`
- Formats `.gmbt` buffers via `graft fmt --stdin`
- Registers `graft-manifest` (`graft.pkg`) and `gmbti` (`.gmbti`) file types

## Syntax Highlighting

`languages.toml` configures the external [`graft-lang/tree-sitter-graft`](https://github.com/graft-lang/tree-sitter-graft) grammar for `.gmbt` and `.gmbti` files. Run `hx --grammar fetch && hx --grammar build` after merging the config, and copy the `queries/*.scm` files from `tree-sitter-graft` into `~/.config/helix/runtime/queries/graft/`. Semantic tokens from `graft lsp` further enrich highlighting in `.gmbt` buffers.
