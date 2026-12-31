local logo = [[
██████╗ ███████╗██████╗ ██╗████████╗██╗███████╗███████╗██╗███╗   ███╗██╗   ██╗███████╗
██╔══██╗██╔════╝██╔══██╗██║╚══██╔══╝██║██╔════╝██╔════╝██║████╗ ████║██║   ██║██╔════╝
██████╔╝█████╗  ██████╔╝██║   ██║   ██║███████╗███████╗██║██╔████╔██║██║   ██║███████╗
██╔═══╝ ██╔══╝  ██╔══██╗██║   ██║   ██║╚════██║╚════██║██║██║╚██╔╝██║██║   ██║╚════██║
██║     ███████╗██║  ██║██║   ██║   ██║███████║███████║██║██║ ╚═╝ ██║╚██████╔╝███████║
╚═╝     ╚══════╝╚═╝  ╚═╝╚═╝   ╚═╝   ╚═╝╚══════╝╚══════╝╚═╝╚═╝     ╚═╝ ╚═════╝ ╚══════╝]]

local function history(title)
  return {
    title = title,
    show_delay = 0,
    follow = false,
    confirm = "focus_preview",
  }
end

return {
  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 900,
    opts = {
      styles = {
        dashboard = { wo = { scrolloff = 0 } },
        notification = { wo = { wrap = true, linebreak = false, breakindent = false } },
      },
      bigfile = { enabled = true },
      explorer = { enabled = true },
      indent = { enabled = true, animate = { enabled = false } },
      input = { enabled = true },
      notifier = { enabled = true, timeout = 2500, width = { min = 32, max = 0.62 } },
      scope = { enabled = true },
      words = { enabled = true },
      picker = {
        enabled = false,
        sources = {
          -- The default Enter action checks out a commit or replaces a file.
          git_log = { confirm = "focus_preview" },
          git_log_file = history("File History"),
          git_log_line = history("Line History"),
        },
      },
      dashboard = {
        enabled = true,
        sections = function(dashboard)
          local size = dashboard:size()
          local roomy = size.width >= 92 and size.height >= 32
          dashboard.opts.width = math.min(roomy and 48 or 36, math.max(18, size.width - 4))
          return {
            {
              header = roomy and logo or "P E R I T I S S I M U S",
              padding = roomy and 2 or 1,
              enabled = size.height >= 14 and size.width >= 26,
            },
            { section = "keys", gap = size.height >= 29 and 1 or nil },
          }
        end,
        preset = {
          keys = {
            { icon = " ", key = "f", desc = "Find File", action = ":FzfLua files" },
            { icon = " ", key = "n", desc = "New File", action = ":ene | startinsert" },
            { icon = " ", key = "g", desc = "Find Text", action = ":FzfLua live_grep" },
            { icon = " ", key = "r", desc = "Recent Files", action = ":FzfLua oldfiles", padding = 1 },
            {
              icon = " ",
              key = "c",
              desc = "Config",
              action = function() require("fzf-lua").files({ cwd = vim.fn.stdpath("config") }) end,
            },
            {
              icon = " ",
              key = "s",
              desc = "Restore Session",
              action = function() require("persistence").load() end,
            },
            { icon = " ", key = "x", desc = "Startup Profile", action = ":Lazy profile" },
            { icon = "󰒲 ", key = "l", desc = "Plugins", action = ":Lazy" },
            { icon = " ", key = "q", desc = "Quit", action = ":qa" },
          },
        },
      },
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    config = function()
      -- Snacks hides the status line until the dashboard closes.
      local laststatus = vim.o.laststatus
      require("lualine").setup(require("config.status"))
      vim.o.laststatus = laststatus
    end,
  },
  {
    "folke/noice.nvim",
    dependencies = { "MunifTanjim/nui.nvim" },
    event = "VeryLazy",
    opts = {
      -- Only the command line. Snacks, Blink and native LSP own the other popups.
      presets = { bottom_search = true },
      views = { cmdline_popup = { position = { row = "20%", col = "50%" }, size = { min_width = 30 } } },
      messages = { enabled = false },
      notify = { enabled = false },
      popupmenu = { enabled = false },
      lsp = {
        progress = { enabled = false },
        hover = { enabled = false },
        signature = { enabled = false },
        message = { enabled = false },
      },
    },
  },
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "helix",
      sort = { "order", "group", "alphanum", "mod" },
      win = { width = { min = 38, max = 60 } },
      delay = 220,
      spec = {
        { "<leader>b", group = "buffers" },
        { "<leader>c", group = "code" },
        { "<leader>ca", mode = { "n", "x" }, icon = { icon = "󰌵", color = "yellow" } },
        { "<leader>d", group = "profiler" },
        { "<leader>dp", group = "profiler" },
        { "<leader>f", group = "files" },
        { "<leader>g", group = "git" },
        { "<leader>gh", group = "blame & hunks" },
        { "<leader>q", group = "session" },
        { "<leader>s", group = "search" },
        { "<leader>sn", group = "notifications" },
        { "<leader>u", group = "toggle" },
        { "<leader>w", proxy = "<c-w>", group = "windows" },
        { "<leader>x", group = "diagnostics" },
        { "<leader><tab>", group = "tabs" },
      },
    },
  },
  {
    "akinsho/bufferline.nvim",
    event = "TabNew",
    cmd = {
      "BufferLineTogglePin",
      "BufferLineGroupClose",
      "BufferLinePick",
      "BufferLineCloseLeft",
      "BufferLineCloseRight",
      "BufferLineMovePrev",
      "BufferLineMoveNext",
    },
    opts = {
      options = {
        mode = "tabs",
        max_name_length = 32,
        auto_toggle_bufferline = false, -- Let Neovim hide the bar with a single tab.
        show_buffer_close_icons = false,
        show_close_icon = false,
        name_formatter = function(tab)
          if vim.bo[tab.bufnr].filetype == "checkhealth" then return "Health" end
        end,
      },
    },
  },
  {
    "nvim-mini/mini.icons",
    lazy = false,
    config = function()
      local icons = require("mini.icons")
      icons.setup()
      icons.mock_nvim_web_devicons()
    end,
  },
}
