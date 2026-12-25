# Graft Helix Configuration

Merge `languages.toml` into `~/.config/helix/languages.toml`.

## Features

- Attaches `graft lsp` for `.gmbt` files with roots `graft.mod`, `moon.mod`, and `moon.work`
- Formats `.gmbt` buffers via `graft fmt --stdin`
- Registers `graft-manifest` (`graft.mod`, `graft.pkg`) and `gmbti` (`.gmbti`) file types

## Syntax Highlighting

This directory does not ship a tree-sitter grammar or `queries/gmbt/highlights.scm`. Semantic tokens from `graft lsp` provide semantic highlighting in `.gmbt` buffers; syntactic highlighting requires an external tree-sitter grammar if desired.
