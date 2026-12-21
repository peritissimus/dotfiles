# tsrs.nvim

Runs [tsrs](https://github.com/oxc-project/tsrs/blob/main/docs/LSP.md) directly through Neovim's built-in LSP client. Supports TypeScript, TSX, JavaScript and JSX on Neovim 0.11.3+. No Node language-server bridge or plugin manager is required.

## Setup

This dotfiles checkout already loads the plugin. For another config, put this directory on `runtimepath` and call `require("tsrs").setup()`. Use `setup({ keys = false })` to manage mappings yourself or `setup({ ignore = { 80001 } })` to filter diagnostic codes.

The plugin starts `tsrs --lsp -stdio` once per workspace. It prefers `node_modules/.bin/tsrs` at the workspace root, then searches `PATH`. The nearest lockfile, Nx root or Git root takes priority over nested package configs. `:TsrsInfo` shows the running binary and root. Install tsrs locally or globally if neither is available.

## Commands

| Normal mode | Command |
| --- | --- |
| `gD` | `:TsrsGoToSourceDefinition` |
| `gR` | `:TsrsFileReferences` |
| `<leader>co` | `:TsrsOrganizeImports` |
| `<leader>cM` | `:TsrsAddMissingImports` |
| `<leader>cu` | `:TsrsRemoveUnusedImports` |
| `<leader>cD` | `:TsrsFixAll` |
| | `:TsrsSortImports` |
| | `:TsrsRemoveUnused` |
| | `:TsrsRenameFile` |

All nine actions have matching `:TSTools…` aliases. Commands are buffer-local. Append `sync` to wait for a noninteractive command in a script. Rename always prompts. It moves the file immediately, leaves unsaved changes intact and puts importer edits in buffers for review.

`gR` asks tsrs for a rename preview to find a module specifier, then requests its references. The preview is discarded. Modules without a discoverable importer can return no results.

`FixAll` applies the server's fixes. When a matching Tree-sitter parser is available, it can also add `async` to eligible functions and remove a precisely identified unreachable statement. `RemoveUnused` also handles simple unused declarations. Complex or potentially side-effecting initializers are left in place. Review edits before saving.

## Verification

With `tsrs` on `PATH` and the TypeScript parser installed, run `nvim -u NONE -i NONE -n -l tests/smoke.lua` from this directory. It creates a temporary project and checks imports, fixes, navigation, rename, stale requests and cleanup.
