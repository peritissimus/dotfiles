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
| `Space g h b` / `Space g h Shift+B` | Blame the current line / annotate the whole file |
| `Space g f` / `Space g Shift+F` | File history at this path / follow earlier names |
| `Space g b` / `Space g Shift+L` | Line history / repository history |
| `Space g s` / `Space g d` / `Space g e` | Status, changed files and Git explorer |
| `[h` / `]h` / `Space g h p` | Previous hunk, next hunk and inline preview |
| `Space g h d` / `Space g h Shift+D` | Compare with the index / previous revision |
| `Space g g` / `Space g Shift+G` | Lazygit at the project root / current directory |
| `Ctrl-/` | Hide or reopen the project terminal |
| `Q` | Replay the last recorded macro in normal mode or for each selected line, including on Neovim 0.13 |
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

Pause after `Space g` for Git commands or `Space g h` for blame and hunks. In full-file blame, use `s` to inspect a commit, `d` for its diff and `q` to close the annotation. In a comparison, `q` in the revision pane closes it. Saving an edited Index pane stages that version.

File, line and repository history show a diff as you move. Enter focuses it for scrolling, `i` returns to the search and Esc closes the preview. Inspecting history leaves the worktree, index and branch alone. Use Lazygit for an intentional restore. For a large repository, start with file history and request the full rename scan when needed.

Signs and underlines mark diagnostics. Move to the issue and pause after `Space c` to see the code menu. Press `a` to preview a fix, then Enter to apply or Esc to cancel. If no server provides actions for this file, the shortcut explains why. Fzf-lua uses Delta for previews when installed and its built-in diff otherwise. On Neovim 0.13, update fzf-lua if a preview stalls at “Loading”.

In a split, the colored mode label identifies the active pane. Lualine shows the filename, Git branch, changes, diagnostics, language servers and position as space allows. Noice displays the command line and Blink supplies completions.

For Python, install `pyright` and `ruff`. Pyright provides type information. Ruff handles linting and formatting.

For JS and TS, `:TsrsInfo` reports the active binary and workspace. ESLint handles lint diagnostics. Conform prefers prettierd, then Prettier. Check `:ConformInfo` to see which formatter is available. Dashboard `x` opens the startup profile.

## Measuring the migration

I asked Codex to use my editor the way I do. In Rex it pressed `Space f f`, found the same service in a large TypeScript repo, opened it and pressed `K`. It checked the return type in the hover, followed `gd` to the implementation and used `Ctrl-o` to get back.

| Median time from pressing Enter | LazyVim + tsserver | LazyVim + tsrs | Standalone + tsrs |
| --- | ---: | ---: | ---: |
| File displayed | 118 ms | 100 ms | 25 ms |
| First diagnostics | 6.97 s | 473 ms | 410 ms |
| First hover | 7.10 s | 533 ms | 463 ms |

Most of the wait disappeared when I switched language servers. The standalone config cut the time to open a file. I also went from 51 to 37 plugin entries. An audit found all 577 original mode and key combinations still mapped. I tested navigation, code actions and Git history separately because a mapping can exist and still do the wrong thing.

These are local measurements on an Apple M4 with Neovim 0.11.3. I used five fresh editor processes for each LazyVim setup and ten for the standalone setup at `2a54752`, keeping OS file caches intact. File timing ends at `BufWinEnter`. The original hover timing ends when Noice opens its window, and the tsrs timings end when the signature reaches the floating buffer. The intervals overlap and exclude typing the filename.

## Checks

With the plugins installed and this configuration active, run these checks from this directory.

- `nvim --headless -n -i NONE -c 'luafile tests/picker_swap.lua'` checks that the file picker respects Neovim's swap choices, opens splits and returns from a search result with one `Ctrl-o`. It uses a temporary file and swap directory.
- `nvim --headless -n -i NONE -c 'luafile tests/git_history.lua'` checks the history mappings against a temporary repository with a rename, staged changes and local edits.
- The [tsrs checks](tsrs.nvim/README.md) exercise TypeScript commands and workspace configuration.
