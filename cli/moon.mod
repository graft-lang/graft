name = "graft-lang/graft_cli"

version = "0.2.0"

readme = "README.md"

repository = "https://github.com/graft-lang/graft"

license = "Apache-2.0"

keywords = [ "graft", "cli", "lsp" ]

description = "CLI and language server for Graft (.gmbt)."

preferred_target = "native"

import {
  "graft-lang/graft@0.2.0",
  "graft-contrib/coppice@0.1.1",
  "graft-contrib/cli@0.1.1",
  "graft-contrib/briar@0.1.1",
  "graft-contrib/blake3@0.1.0",
}
