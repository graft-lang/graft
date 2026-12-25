# graft_cli

Command-line tool (`graft`) and language server (`graft lsp`) for [Graft](https://github.com/graft-lang/graft).

`graft` lowers `.gmbt` files to `.mbt` and forwards workspace commands (`build`, `check`, `test`, `run`, `fmt`, `publish`, etc.) to `moon`.

## Install

```bash
moon install graft-lang/graft_cli
```

## Usage

```bash
graft new my_lib
graft check --target native
graft test --target native
graft fmt
graft lsp
```

Run `graft help` for the full list of subcommands.

## License

Apache-2.0. See [`LICENSE`](LICENSE).
