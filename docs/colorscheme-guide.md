# Editor and terminal colors

## Shell

Change the 16 ANSI colors in your terminal to recolor the [Fish shortcuts](../fish/config.fish), the [Rex prompt](../rex/workspace) and the [sunset](../rex/sky.py). The [shared listing theme](../eza/theme.yml) gives lez and eza named colors. bat uses `BAT_THEME=ansi`. Set `NO_COLOR=1` to suppress colored tool output and skip the sunset.

For a single file in an interactive terminal, `dog file.ts` uses [a small theme](../fish/dog-ansi.json) that stores an ANSI foreground code in the last byte of each RGB value. Fish uses Perl to decode those numbers and remove the background before passing the result to `less`. This works with the Dog installed by `./setup.sh --tools-only`. Options, pipes and `command dog` go directly to Dog. Use `command sjq` to bypass the interactive full-document check.

## Neovim

Neovim uses Tokyo Night with the `night` palette. The editor, sidebars and floating windows inherit the terminal background.

| Setting | File |
| --- | --- |
| Tokyo Night palette, cursor line, separators and dashboard colors | [colorscheme.lua](../nvim/lua/plugins/colorscheme.lua) |
| Lualine sections and narrow window behavior | [status.lua](../nvim/lua/config/status.lua) |
| Dashboard, command line and shortcut menu | [ui.lua](../nvim/lua/plugins/ui.lua) |
| Rex terminal palette | [perterm](../rex/themes/perterm) |
| Ghostty colors and transparency | [config](../ghostty/config) |
| Alacritty primary, normal, bright and selection colors | [alacritty.toml](../alacritty/alacritty.toml) |

Use `Space u C` to preview installed colorschemes. To make a change permanent, edit the theme spec and the colorscheme it selects. Lualine uses the `tokyonight` theme for its mode colors. When switching palettes, change its `theme` option in `status.lua` too.

After a change, check a source file with diagnostics, a hover (`K`), the explorer (`Space e`) and a vertical split (`sv`). The active pane should be easy to identify and the filename should stay visible. If the background looks different between terminals, check the terminal palette and opacity first.
