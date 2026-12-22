local function toggle_root(_, opts)
  local root = require("config.root")(opts.__CTX.bufnr)
  local next_opts = vim.deepcopy(opts.__call_opts)
  next_opts.cwd = (opts.cwd or vim.fn.getcwd()) == root and vim.fn.getcwd() or root
  next_opts.resume = true
  opts.__call_fn(next_opts)
end

-- nvim_set_current_buf skips SwapExists and can throw E325 after loading an
-- unlisted buffer. Use :edit only for a real collision in our full-path swap dir.
local function swap_target(selected, opts)
  if #selected ~= 1 then return end
  local entry = require("fzf-lua.path").entry_to_file(selected[1], opts, opts._uri)
  if entry.uri or entry.terminal or not entry.path or vim.fn.bufloaded(entry.path) == 1 then return end
  local dir = vim.o.directory:match("^[^,]+//$")
  local path = vim.uv.fs_realpath(entry.path)
  if dir and path and vim.uv.fs_stat(dir .. path:gsub("/", "%%") .. ".swp") then return entry, path end
end

local function open_with_swap(cmd, name)
  -- Noice's command-line UI hides the recovery choices. Let Neovim show
  -- them without paging the warning inside the picker's terminal callback.
  local ui = package.loaded["noice.ui"]
  local attached, more = ui and ui._attached, vim.o.more
  if attached then ui.disable() end
  vim.o.more = false
  local ok, err = pcall(vim.api.nvim_cmd, { cmd = cmd, args = { name }, magic = { file = false, bar = false } }, {})
  vim.o.more = more
  if attached then ui.enable() end
  if not ok and not err:match("E325:") then error(err) end
end

local function file_action(cmd, fallback)
  return function(selected, opts)
    local actions = require("fzf-lua.actions")
    local entry, path = swap_target(selected, opts)
    if not entry then return actions[fallback](selected, opts) end
    vim.cmd.stopinsert()
    open_with_swap(cmd == "edit" and vim.wo.winfixbuf and "split" or cmd, entry.path)
    if vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0)) ~= path then return end
    -- :edit already recorded the jump. A second file_edit would break Ctrl-o.
    if entry.ctag then return actions.file_edit(selected, opts) end
    if not opts.no_action_set_cursor and entry.line > 0 then vim.fn.cursor(entry.line, math.max(1, entry.col)) end
    if not opts.no_action_zz then vim.cmd("normal! zvzz") end
  end
end

local function select_layout(opts, items)
  if opts.kind ~= "codeaction" then return {} end
  return {
    prompt = "❯ ",
    winopts = {
      width = math.min(92, math.floor(vim.o.columns * 0.92)),
      height = math.min(16 + #items, 24, vim.o.lines - 1),
      row = 0.40,
      preview = { layout = "vertical", vertical = "down:64%", border = "border-top", wrap = true },
    },
  }
end

return {
  {
    "kristijanhusak/vim-dadbod-ui",
    dependencies = {
      { "tpope/vim-dadbod", lazy = true },
      { "kristijanhusak/vim-dadbod-completion", ft = { "sql", "mysql", "plsql" }, lazy = true },
    },
    cmd = {
      "DBUI",
      "DBUIToggle",
      "DBUIAddConnection",
      "DBUIFindBuffer",
    },
    init = function()
      vim.g.db_ui_use_nerd_fonts = 1
      -- Dadbod removes both overrides while resolving its icon defaults.
      vim.g.db_ui_icons = { expanded = vim.empty_dict(), collapsed = vim.empty_dict() }
    end,
  },
  {
    "hat0uma/csvview.nvim",
    ft = { "csv", "tsv" },
    cmd = { "CsvViewEnable", "CsvViewToggle" },
    keys = {
      {
        "<leader>cv",
        function() require("csvview").toggle() end,
        desc = "Toggle CSV View",
      },
    },
    opts = {},
  },
  -- Navigator.nvim for seamless navigation between nvim and terminal multiplexer
  {
    "numToStr/Navigator.nvim",
    opts = function()
      return {
        auto_save = "current",
        disable_on_zoom = true,
        mux = require("config.rex_mux").detect() or "auto",
      }
    end,
    keys = {
      { "<C-h>", "<CMD>NavigatorLeft<CR>", mode = { "n", "t" }, desc = "Navigator Left" },
      { "<C-j>", "<CMD>NavigatorDown<CR>", mode = { "n", "t" }, desc = "Navigator Down" },
      { "<C-k>", "<CMD>NavigatorUp<CR>", mode = { "n", "t" }, desc = "Navigator Up" },
      { "<C-l>", "<CMD>NavigatorRight<CR>", mode = { "n", "t" }, desc = "Navigator Right" },
      { "<C-\\>", "<CMD>NavigatorPrevious<CR>", mode = { "n", "t" }, desc = "Navigator Previous" },
    },
  },
  {
    "ibhagwan/fzf-lua",
    cmd = "FzfLua",
    init = function()
      local select = vim.ui.select
      vim.ui.select = function(...)
        vim.ui.select = select
        require("fzf-lua").register_ui_select(select_layout)
        return vim.ui.select(...)
      end
    end,
    keys = {
      { "<C-j>", "<C-j>", ft = "fzf", mode = "t", nowait = true },
      { "<C-k>", "<C-k>", ft = "fzf", mode = "t", nowait = true },
    },
    opts = {
      "default-title",
      fzf_colors = true,
      files = { cwd_prompt = false },
      lsp = {
        code_actions = vim.fn.executable("delta") == 1
            and {
              previewer = "codeaction_native",
              -- Delta expects a Git diff header to collapse the two identical paths.
              preview_pager = [[sed 's/^diff --code-actions /diff --git /' | delta --no-gitconfig --dark]]
                .. " --width=$COLUMNS --file-decoration-style=none --hunk-header-style=omit"
                .. " --line-numbers --keep-plus-minus-markers",
            }
          or {},
      },
      winopts = function()
        if vim.o.columns < 110 then return { width = 0.92, height = 0.86 } end
        return {}
      end,
      fzf_opts = { ["--no-scrollbar"] = true },
      defaults = { formatter = "path.dirname_first" },
      keymap = {
        fzf = {
          true,
          ["ctrl-q"] = "select-all+accept",
          ["ctrl-u"] = "half-page-up",
          ["ctrl-d"] = "half-page-down",
          ["ctrl-x"] = "jump",
          ["ctrl-b"] = "preview-page-up",
          ["ctrl-f"] = "preview-page-down",
        },
        builtin = { true, ["<C-f>"] = "preview-page-down", ["<C-b>"] = "preview-page-up" },
      },
      actions = {
        files = {
          true,
          enter = file_action("edit", "file_edit_or_qf"),
          ["ctrl-s"] = file_action("split", "file_split"),
          ["ctrl-v"] = file_action("vsplit", "file_vsplit"),
          ["ctrl-r"] = toggle_root,
          ["alt-c"] = toggle_root,
          -- Send marked entries (or every match) to Trouble on demand.
          ["ctrl-t"] = {
            prefix = "transform([ $FZF_SELECT_COUNT -eq 0 ] && echo select-all)",
            fn = function(...) require("trouble.sources.fzf").open(...) end,
          },
        },
      },
    },
  },
  { "folke/persistence.nvim", event = "BufReadPre", opts = {} },
  { "folke/trouble.nvim", cmd = "Trouble", opts = {} },
  { "MagicDuck/grug-far.nvim", cmd = "GrugFar", opts = {} },
  {
    "folke/todo-comments.nvim",
    cmd = { "TodoTrouble", "TodoFzfLua", "TodoQuickFix" },
    dependencies = { "nvim-lua/plenary.nvim" },
    opts = { signs = false },
  },
}
