return {
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "night",
      transparent = true,
      styles = { sidebars = "transparent", floats = "transparent" },
      on_highlights = function(hl, c)
        hl.StatusLine = { fg = c.fg, bg = c.bg_dark }
        hl.StatusLineNC = { fg = c.dark5, bg = c.bg_dark }
        hl.WinSeparator = { fg = c.fg_gutter }
        hl.CursorLineNr = { fg = c.blue, bold = true }
        hl.FloatBorder = { fg = c.comment }
        hl.healthSectionDelim = { fg = c.blue, bold = true }
        hl.SnacksDashboardHeader = { fg = c.blue, bold = true }
        hl.SnacksDashboardIcon = { fg = c.comment }
        hl.SnacksDashboardKey = { fg = c.blue }
        for mode, color in pairs({ Normal = c.blue, Insert = c.green, Visual = c.magenta, Command = c.orange }) do
          hl["Mode" .. mode] = { fg = c.bg_dark, bg = color, bold = true }
        end
      end,
    },
    config = function(_, opts)
      require("tokyonight").setup(opts)
      vim.cmd.colorscheme("tokyonight-night")
    end,
  },
}
