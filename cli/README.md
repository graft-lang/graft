# graft_cli

Command-line tool (`graft_cli`) and language server (`graft_cli lsp`) for [Graft](https://github.com/graft-lang/graft).

`graft_cli` lowers `.gmbt` files to `.mbt` and forwards workspace commands (`build`, `check`, `test`, `run`, `fmt`, `publish`, etc.) to `moon`.

## Install

### Prebuilt binaries (recommended, instant)

Prebuilt archives (`linux-x86_64`, `linux-aarch64`, `darwin-aarch64`, `windows-x86_64`) are published on [GitHub Releases](https://github.com/graft-lang/graft/releases/latest) containing both `graft` and `graft_cli`:

```bash
OS=$(uname -s | tr '[:upper:]' '[:lower:]')
ARCH=$(uname -m | sed 's/arm64/aarch64/')
curl -fsSL "https://github.com/graft-lang/graft/releases/latest/download/graft-${OS}-${ARCH}.tar.gz" \
  | tar -xz -C ~/.moon/bin
```

### Build from Mooncakes

```bash
moon install graft-lang/graft_cli
# Optional: create a shorter `graft` alias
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
