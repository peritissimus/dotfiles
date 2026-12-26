# dotfiles

I work in [Neovim](nvim/README.md) and [Fish](fish/config.fish) inside [Rex](rex/init.lua). On macOS, [AeroSpace](aerospace/aerospace.toml) handles the windows. My editor talks directly to `tsrs` through a [small Lua plugin](nvim/tsrs.nvim/README.md) that lives here.

![Two Rex panes. Neovim shows the TypeScript plugin on the left. A Fish prompt and the plugin’s file tree sit below a pixel sunset on the right.](assets/setup-screenshot.png)

_Captured from two live Rex panes. [Open the same workspace](#open-the-workspace) · [Keyboard shortcuts](#keys-i-use-every-day) · [Set up a Mac](#set-up-a-mac)_

## What I changed with Codex

I wanted to know how long I waited between picking a TypeScript file and getting a useful answer from the editor. I had Codex drive Rex with my usual keys, open the same file, request a hover and check the signature. Then I changed one thing at a time.

| Median after pressing Enter in the file picker | LazyVim + tsserver | LazyVim + tsrs | My config + tsrs |
| ---------------------------------------------- | -----------------: | -------------: | ---------------: |
| File opens                                     |             118 ms |         100 ms |        **25 ms** |
| First diagnostics                              |             6.97 s |         473 ms |       **410 ms** |
| First hover                                    |             7.10 s |         533 ms |       **463 ms** |

Switching language servers saved most of the wait. Replacing LazyVim with [my own config](nvim/init.lua) cut the time to open the file. I kept lazy.nvim for loading plugins and went from 51 plugin entries to 37.

All 577 original mode and key combinations still had mappings. I tested a smaller set of workflows end to end, including jumping to a definition and back, applying a code action and reading a file’s history.

These are local measurements on an Apple M4 running Neovim 0.11.3. I used fresh editor processes and warm filesystem caches. The hover checks used different endpoints. [See the method and checks](nvim/README.md#measuring-the-migration).

## Open the workspace

With Rex, Fish, Neovim, Python 3, jq, [lez](https://github.com/fxrdhan/lez) or eza, and a Nerd Font installed, run this from the checkout.

```sh
./rex/workspace
```

Select **Dotfiles → Workspace** in Rex. Neovim opens the plugin source on the left. The right pane runs a private Fish shell with a short prompt and a [sunset](rex/sky.py) drawn with terminal characters. The scene fits the pane when it opens. Run `scene` to redraw it later. The [launcher](rex/workspace) leaves existing sessions alone. If you’ve closed a pane or started other work there, `./rex/workspace Preview` creates a fresh layout in a separate session.

## In Fish

My regular shell uses [Starship](starship/starship.toml). The file listings, previews, workspace prompt and sunset use the [terminal palette](docs/colorscheme-guide.md).

| Command                                | What I use it for                                                                                                                                  |
| -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ls` · `ll` · `la` · `tree`            | [lez](https://github.com/fxrdhan/lez) lists files with the same flags I used in eza. [Fish](fish/config.fish) falls back to eza if lez is missing. |
| `dog file.ts`                          | Quick syntax preview with [Dog](https://sh.dog/). Press `q` to close the pager.                                                                    |
| `cat file.ts` · `cat -r 10:30 file.ts` | bat shows Git changes and line ranges. `command cat` prints the original bytes.                                                                    |
| `sjq '.tables \| length' schema.json`  | [sjq](https://simdjson.github.io/sjq/) checks the whole JSON document with `--no-od` in interactive Fish. Scripts still use jq.                    |
| `find name` · `rg text`                | fd finds files and ripgrep searches their contents. Neovim uses both.                                                                              |

## Keys I use every day

| Where        | Keys                          | Action                                                                  |
| ------------ | ----------------------------- | ----------------------------------------------------------------------- |
| AeroSpace    | `Alt+Enter` · `Alt+1…8`       | Open Rex, falling back to [Ghostty](ghostty/config) · switch workspaces |
| Rex          | `Ctrl+A` then `1…9`           | Switch tabs                                                             |
| Rex          | `Ctrl+A` then `\|` or `-`     | Split right or down                                                     |
| Rex + Neovim | `Ctrl+H/J/K/L`                | Move between panes and Neovim splits                                    |
| Rex          | `Ctrl+A` then `h j k l` · `m` | Focus a pane · zoom the pane                                            |
| Rex          | `Ctrl+A` then `y`             | Copy the pane ID                                                        |
| Neovim       | `Space f f` · `Space s g`     | Find a file · search text                                               |
| Neovim       | `K` · `gd` · `Ctrl-o`         | Hover · go to definition · go back                                      |
| Neovim       | `Space c a` · `Space c A`     | Code actions for the cursor or selection · file-wide source actions     |
| Neovim       | `Space g h b` · `Space g h B` | Blame the line · annotate the file                                      |
| Neovim       | `Space g f` · `Space g F`     | File history · follow renames                                           |
| Neovim       | `Ctrl-/`                      | Toggle the project terminal                                             |

Uppercase letters in Neovim mean Shift. In Rex, press `Ctrl+A` then `Ctrl+R` to enter repeat mode. Use `Shift+H/J/K/L` to resize and Enter or Escape to finish. In Neovim, pause after `Space` for the menu or browse the [full shortcut list](nvim/README.md#daily-shortcuts).

## Set up a Mac

```sh
git clone https://github.com/peritissimus/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

**For just the three new tools**, run `./setup.sh --tools-only`. It verifies [pinned downloads](terminal-tools.lock) for macOS or Linux on arm64 and x86_64, then installs missing copies of lez, sjq and Dog in `~/.local/bin`. It leaves existing tools and config files alone. With this checkout already linked, run `exec fish` to reload the shortcuts.

**For Rex alone**, install [Rex](https://www.superlogical.com/rex) and a Nerd Font separately. I use JetBrainsMono Nerd Font Mono.

```sh
./rex/install.sh
rex config check && rex config reload
```

The [installer](rex/install.sh) links the [keybindings](rex/init.lua) and [Mac shortcuts](rex/macos/shortcuts.json). It keeps differing local copies and prints their paths. Compare them before replacing anything. Command + backtick opens Quick Terminal.

For the same appearance, quit Rex and run [`./rex/macos/preferences.sh`](rex/macos/preferences.sh). This optional script uses Rex 1.0.1 preference keys. Reopen Rex and use **Import Theme File** to load [perterm](rex/themes/perterm). To connect agents, run `rex skill setup --session-naming=false` and check `rex skill status`.

**For Neovim**, follow the [editor setup](nvim/README.md). Install `tsrs` in your project or on `PATH`. Open a TypeScript file and run `:TsrsInfo` to check the binary and workspace.

> [!WARNING] > [`./setup.sh`](setup.sh) is my machine bootstrap. It can remove existing config directories, including `~/.config/nvim` and `~/.claude`, before linking this checkout. It also replaces Fisher plugins, installs global packages and can change the login shell. Read it, back up your files and adapt the machine-specific paths and aliases first.

For everyday updates I use `git pull --ff-only`, restart Neovim and run `exec fish`. Linked files already point at this checkout.

## Other tools

- **[sys](scripts/sys)** shows CPU, memory, disk, battery, network, listening ports and busy processes on macOS. It builds [the C program](scripts/sys.c) with Apple’s Command Line Tools on first use and after edits. The executable stays in `scripts/.build/`.
- **[tmux](tmux/.tmux.conf)** and [Tmuxinator](tmuxinator/) hold my other terminal layouts. [i3](i3/config) handles Linux windows.

<details>
<summary>Using sys in a narrow pane or a pipe</summary>

Everything runs top to bottom, with one port or process per line. Use `sys -n 10` for ten rows per list or `sys -n 0` to hide both. `NO_COLOR=1 sys` keeps the layout in monochrome. Redirecting output produces a plain report.

Worker pools share one row, so `Python cut.py ×8 akar` is eight processes running in the `akar` repository. CPU and memory are totals, and memory shared between workers counts once for each. The PID belongs to the parent, or to the busiest process if the parent is a different program. Narrow panes leave out the repository.

Colors follow the [terminal palette](docs/colorscheme-guide.md). Yellow and red mark readings that are getting close to a limit.

The network row can include addresses, Wi-Fi and VPN details. macOS may hide the network name. The port list shows your TCP listeners and omits system services and dynamic ports from 49152 up. Ports marked `LAN` listen beyond localhost. In plain output, look for `*:4000` or `localhost:5432`.

</details>

MIT License
