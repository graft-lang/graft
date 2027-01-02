# Graft VS Code Extension

Language support and proxy LSP client for Graft (`.gmbt`), package manifests (`graft.pkg`), and interfaces (`.gmbti`), with `moon.mod` used for workspace root detection.

## Contents

- [Build and Test](#build-and-test)
- [Commands](#commands)
- [Settings](#settings)
- [Supported Files](#supported-files)

## Build and Test

```bash
npm install
npm run check:graft
npm run test:graft
npm run build:graft
```

Packaging uses `.vscodeignore` to include only `package.json`, `README.md`, `language-configuration.json`, `syntaxes/`, `node_modules/`, and the release JS bundle.

## Commands

| Command | Description |
| --- | --- |
| `Graft: View Generated .mbt (Current Item / Selection)` | Open a live preview pane for the item or selection |
| `Graft: View Generated .mbt (File)` | Open a live preview pane for the whole file |
| `Graft: View Syntax Tree` | Inspect the lossless syntax tree for the file or selection |
| `Graft: Inspect Cambium Query Graph` | Inspect incremental query graph stats and dependencies |
| `Graft: Toggle Generated .mbt Style (Pretty / Compact)` | Switch preview emission style |
| `Graft: Open Generated _gmbt_*.mbt File` | Jump to the lowered `_gmbt_*.mbt` output file |
| `Graft: Restart Language Server` | Restart `graft lsp` and reload configuration |

## Settings

| Setting | Default | Description |
| --- | --- | --- |
| `graft.serverPath` | `"graft"` | Path to the `graft` CLI binary (restarts the server on change) |
| `graft.emitStyle` | `"pretty"` | Lowered `.mbt` emission style (`pretty` or `compact`) |
| `graft.preview.emitStyle` | `"pretty"` | Default style for generated `.mbt` preview panes |
| `graft.preview.liveUpdate` | `true` | Refresh open preview panes while editing `.gmbt` files |

## Supported Files

- `.gmbt` (`gmbt`) — full LSP integration and TextMate grammar
- `graft.pkg` (`graft-manifest`) — TextMate grammar
- `.gmbti` (`gmbti`) — TextMate grammar and file-watcher sync
