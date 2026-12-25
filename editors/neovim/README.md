# Graft Neovim Configuration

Single-file Neovim syntax and LSP integration for `.gmbt`, `graft.pkg`, and `.gmbti` using `graft lsp` (`moon.mod` is used for workspace root detection; Neovim 0.11+).

## Setup

Load `graft.lua` from your Neovim config (for example, copy or symlink it into `plugin/graft.lua` or `require` it via `dofile`).

Requires the `graft` binary on `PATH` for LSP features (`vim.lsp.start` is skipped when `graft` is not executable).

## Commands

| Command | Description |
| --- | --- |
| `:GraftViewItemMbt[!]` | View generated `.mbt` for the current item or visual selection (`!` for compact) |
| `:GraftViewMbt[!]` | View generated `.mbt` for the full file (`!` for compact) |
| `:GraftToggleMbtStyle` | Toggle preview style between `pretty` and `compact` |
| `:GraftViewCst` | View the lossless syntax tree for the file or visual selection |
| `:GraftInspectCambium` | Inspect the Cambium incremental query graph |
| `:GraftOpenGeneratedMbtFile` | Open the lowered `_gmbt_*.mbt` file at the current item |

Also handles LSP `executeCommand` callbacks for `graft.viewGeneratedMbt`, `graft.viewSyntaxTree`, and `graft.inspectCambium`.
