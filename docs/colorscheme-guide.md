# Editor and terminal colors

Neovim uses Tokyo Night with the `night` palette. The editor, sidebars and floating windows inherit the terminal background.

| Setting | File |
| --- | --- |
| Theme, active mode colors, separators and dashboard | [colorscheme.lua](../nvim/lua/plugins/colorscheme.lua) |
| Status line content and narrow window behavior | [status.lua](../nvim/lua/config/status.lua) |
| Rex terminal palette | [perterm](../rex/themes/perterm) |
| Ghostty colors and transparency | [config](../ghostty/config) |
| Alacritty primary, normal, bright and selection colors | [alacritty.toml](../alacritty/alacritty.toml) |

Use `Space u C` to preview installed colorschemes. To make a change permanent, edit the theme spec and the colorscheme it selects. Keep the mode highlights in sync with the new palette. The native status line uses `ModeNormal`, `ModeInsert`, `ModeVisual` and `ModeCommand`.

After a change, check a source file with diagnostics, a hover (`K`), the explorer (`Space e`) and a vertical split (`sv`). The active pane should be easy to identify and the filename should stay visible. If the background looks different between terminals, check the terminal palette and opacity first.
