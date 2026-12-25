# graft_cli

Command-line tool (`graft_cli`) and language server (`graft_cli lsp`) for [Graft](https://github.com/graft-lang/graft).

`graft_cli` lowers `.gmbt` files to `.mbt` and forwards workspace commands (`build`, `check`, `test`, `run`, `fmt`, `publish`, etc.) to `moon`.

## Install

```bash
moon install graft-lang/graft_cli
```

This installs the `graft_cli` binary into `~/.moon/bin`. If you prefer typing `graft`, you can optionally symlink it:

```bash
ln -sf ~/.moon/bin/graft_cli ~/.moon/bin/graft
```

## Usage

```bash
graft_cli new --lib my_lib
cd my_lib
graft_cli check --target native
graft_cli test --target native
graft_cli fmt
graft_cli lsp
```

Run `graft_cli help` for the full list of subcommands.

## License

Apache-2.0. See [`LICENSE`](LICENSE).
