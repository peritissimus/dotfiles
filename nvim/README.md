# Neovim

`init.lua` sets up lazy.nvim for plugin loading. `lua/config/` owns the editor settings, keymaps, statusline and LSP behavior. `lua/plugins/` declares optional tools. The [local tsrs plugin](tsrs.nvim/README.md) owns JavaScript and TypeScript.

Use Neovim 0.11.3+, Git, ripgrep, fzf and a Nerd Font. On a new machine, install `tsrs` in the workspace or on `PATH`. Use `:Mason` for external language servers, formatters and debug adapters. `:TSInstall typescript tsx javascript` installs the parsers used for JS and TS. Tool installation is explicit.

[Colors](../docs/colorscheme-guide.md) · [Debugger setup and keys](../docs/nvim-dap.md)

## Daily shortcuts

Space is the leader. Pause after it for which-key or use `Space s k` to search mappings.

| Keys | Action |
| --- | --- |
| `Space f f` / `Space f F` | Find files in the package / current working directory |
| `Space s g` / `Space s G` | Search text in the package / current working directory |
| `Ctrl-r` or `Alt-c` in fzf | Switch search roots while keeping the query |
| `Ctrl-t` in fzf | Send results to Trouble |
| `Space e` / `Space E` | Explore either root. Below 110 columns, choosing a file closes the floating list. |
| `Space g f` / `Space g b` | File / line history without a separate rename scan |
| `Space g h` | Git hunk actions |
| `Ctrl-/` | Hide or reopen the project terminal |
| `K` / `gd` / `Ctrl-o` | Hover, jump to definition, return |
| `Space c a` / `Space c Shift+A` | Code actions at the cursor or on selected text / file-wide source actions |
| `Space c Shift+M` / `Space c o` / `Space c u` | TypeScript and JavaScript imports — add missing, organize or remove unused |
| `Space c l` | Check language servers attached to the current buffer |
| `Space c d` / `Space x x` | Full diagnostic on the current line / workspace diagnostics |
| `Space c r` / `Space c R` | Rename symbol / file |
| `Space c f` | Format selection or buffer |
| `Space u f` / `Space u F` | Toggle automatic formatting globally / for this buffer |
| `Space d c` / `Space d a` | Run the debugger / run with arguments |
| `Space n x` / `:Nx` / `:NxActions` | Pick and run an Nx target or configuration from the workspace root |
| `Space l` / `Space L` | Plugins / changelog |

Signs and underlines mark diagnostics. Move to the issue and pause after `Space c` to see the code menu. Press `a` to preview a fix, then Enter to apply or Esc to cancel. If no server provides actions for this file, the shortcut explains why. Fzf-lua uses Delta for previews when installed and its built-in diff otherwise.

In a split, the colored mode label identifies the active pane. Lualine shows the filename, Git branch, changes, diagnostics, language servers and position as space allows. Noice displays the command line and Blink supplies completions.

For Python, install `pyright` and `ruff`. Pyright provides type information. Ruff handles linting and formatting.

For JS and TS, `:TsrsInfo` reports the active binary and workspace. ESLint handles lint diagnostics. Conform prefers prettierd, then Prettier. Check `:ConformInfo` to see which formatter is available. Dashboard `x` opens the startup profile.
