return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
      keymap = { preset = "enter", ["<C-y>"] = { "select_and_accept" } },
      completion = {
        menu = {
          border = "rounded",
          max_height = 8,
          cmdline_position = function()
            -- Leave the bottom border of Noice's command window visible.
            local pos = vim.g.ui_cmdline_pos
            return pos and { pos[1], pos[2] - 1 } or { vim.o.lines - 1, 0 }
          end,
        },
        documentation = { auto_show = true, auto_show_delay_ms = 200, window = { border = "rounded" } },
      },
      signature = { enabled = true, window = { border = "rounded" } },
      cmdline = {
        keymap = { preset = "cmdline", ["<Right>"] = false, ["<Left>"] = false },
        completion = {
          list = { selection = { preselect = false } },
          menu = { auto_show = function() return vim.fn.getcmdtype() == ":" end },
        },
      },
    },
  },
  { "nvim-mini/mini.pairs", event = "InsertEnter", opts = {} },
  {
    "nvim-mini/mini.ai",
    event = "VeryLazy",
    opts = function()
      local gen = require("mini.ai").gen_spec
      return {
        n_lines = 500,
        custom_textobjects = {
          f = gen.treesitter({ a = "@function.outer", i = "@function.inner" }),
          c = gen.treesitter({ a = "@class.outer", i = "@class.inner" }),
          o = gen.treesitter({
            a = { "@block.outer", "@conditional.outer", "@loop.outer" },
            i = { "@block.inner", "@conditional.inner", "@loop.inner" },
          }),
          u = gen.function_call(),
          U = gen.function_call({ name_pattern = "[%w_]" }),
        },
      }
    end,
  },
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {},
    keys = {
      { "s", function() require("flash").jump() end, mode = { "n", "x", "o" }, desc = "Flash" },
      { "S", function() require("flash").treesitter() end, mode = { "n", "x", "o" }, desc = "Flash Treesitter" },
      { "r", function() require("flash").remote() end, mode = "o", desc = "Remote Flash" },
      { "R", function() require("flash").treesitter_search() end, mode = { "o", "x" }, desc = "Treesitter Search" },
      { "<C-s>", function() require("flash").toggle() end, mode = "c", desc = "Toggle Flash Search" },
    },
  },
  {
    "brenoprata10/nvim-highlight-colors",
    ft = { "css", "scss", "html", "astro", "vue", "svelte", "typescriptreact", "javascriptreact", "lua" },
    opts = { enable_tailwind = false },
  },
}
