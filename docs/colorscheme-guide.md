# Editor and terminal colors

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
