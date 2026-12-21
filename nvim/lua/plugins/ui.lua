local logo = [[
██████╗ ███████╗██████╗ ██╗████████╗██╗███████╗███████╗██╗███╗   ███╗██╗   ██╗███████╗
██╔══██╗██╔════╝██╔══██╗██║╚══██╔══╝██║██╔════╝██╔════╝██║████╗ ████║██║   ██║██╔════╝
██████╔╝█████╗  ██████╔╝██║   ██║   ██║███████╗███████╗██║██╔████╔██║██║   ██║███████╗
██╔═══╝ ██╔══╝  ██╔══██╗██║   ██║   ██║╚════██║╚════██║██║██║╚██╔╝██║██║   ██║╚════██║
██║     ███████╗██║  ██║██║   ██║   ██║███████║███████║██║██║ ╚═╝ ██║╚██████╔╝███████║
╚═╝     ╚══════╝╚═╝  ╚═╝╚═╝   ╚═╝   ╚═╝╚══════╝╚══════╝╚═╝╚═╝     ╚═╝ ╚═════╝ ╚══════╝]]

-- Skip Snacks' extra git log --follow pass. Show the picker while Git
-- computes the file or line history so slow queries can be cancelled.
local function git_log_finder(extra_args)
  return function(_, ctx)
    local git = require("snacks.picker.source.git")
    local Proc = require("snacks.picker.source.proc")
    local file = vim.fs.normalize(vim.api.nvim_buf_get_name(ctx.filter.current_buf))
    local dir = vim.fs.dirname(file)
    local cwd = Snacks.git.get_root(dir) or dir
    local args = git.git(
      "log",
      "--pretty=format:%h %s (%ch) <%an>",
      "--abbrev-commit",
      "--decorate",
      "--date=short",
      "--color=never",
      "--no-show-signature",
      "--no-patch"
    )
    vim.list_extend(args, extra_args(file, ctx))
    return Proc.proc(
      ctx:opts({
        cwd = cwd,
        cmd = "git",
        args = args,
        transform = function(item)
          local commit, msg, date, author = item.text:match("^(%S+) (.*) %((.*)%) <(.*)>$")
          if not commit then return false end
          item.cwd = cwd
          item.commit = commit
          item.msg = msg
          item.date = date
          item.author = author
          item.file = file
        end,
      }),
      ctx
    )
  end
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
          git_log_file = { show_delay = 0, finder = git_log_finder(function(file) return { "--", file } end) },
          git_log_line = {
            show_delay = 0,
            finder = git_log_finder(function(file, ctx)
              local row = vim.api.nvim_win_get_cursor(ctx.filter.current_win)[1]
              return { "-L", row .. ",+1:" .. file }
            end),
          },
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
        { "<leader>d", group = "debug" },
        { "<leader>dp", group = "profiler" },
        { "<leader>f", group = "files" },
        { "<leader>g", group = "git" },
        { "<leader>gh", group = "hunks" },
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
