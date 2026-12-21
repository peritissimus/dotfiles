local root = require("config.root")
local function map(keys, action, desc, mode)
  vim.keymap.set(mode or "n", "<leader>" .. keys, action, { silent = true, desc = desc })
end
local function pick(method, dir, options)
  return function()
    local opts = vim.deepcopy(options or {})
    if dir then opts.cwd = dir() end
    require("fzf-lua")[method](opts)
  end
end

for key, method in pairs({
  [":"] = "command_history",
  fB = "buffers",
  fg = "git_files",
  fr = "oldfiles",
  gc = "git_commits",
  gd = "git_diff",
  gl = "git_commits",
  gs = "git_status",
  gS = "git_stash",
  ['s"'] = "registers",
  ["s/"] = "search_history",
  sa = "autocmds",
  sb = "lines",
  sc = "command_history",
  sC = "commands",
  sd = "diagnostics_workspace",
  sD = "diagnostics_document",
  sh = "help_tags",
  sH = "highlights",
  sj = "jumps",
  sk = "keymaps",
  sl = "loclist",
  sM = "man_pages",
  sm = "marks",
  sq = "quickfix",
  sR = "resume",
  ss = "lsp_document_symbols",
  sS = "lsp_live_workspace_symbols",
  uC = "colorschemes",
}) do
  map(key, pick(method), (method:gsub("_", " "):gsub("^%l", string.upper)))
end
for _, lhs in ipairs({ "ff", "<space>" }) do
  map(lhs, pick("files", root), "Find Files (Root Dir)")
end
for _, lhs in ipairs({ "sg", "/" }) do
  map(lhs, pick("live_grep", root), "Grep (Root Dir)")
end
map("fF", pick("files"), "Find Files (cwd)")
map("sG", pick("live_grep"), "Grep (cwd)")
map("sw", pick("grep_cword", root), "Word (Root Dir)")
map("sW", pick("grep_cword"), "Word (cwd)")
map("sw", pick("grep_visual", root), "Selection (Root Dir)", "x")
map("sW", pick("grep_visual"), "Selection (cwd)", "x")
map("fb", pick("buffers", nil, { sort_mru = true, sort_lastused = true }), "Buffers")
map(",", pick("buffers", nil, { sort_mru = true, ignore_current_buffer = true }), "Switch Buffer")
map("fc", pick("files", function() return vim.fn.stdpath("config") end), "Find Config File")
map("fR", pick("oldfiles", vim.fn.getcwd), "Recent (cwd)")
map("sr", function() require("grug-far").open() end, "Search and Replace", { "n", "x" })
map("st", "<cmd>TodoFzfLua<cr>", "Todo")
map("sT", function() require("todo-comments.fzf").todo({ keywords = { "TODO", "FIX", "FIXME" } }) end, "Todo/Fix/Fixme")

for lhs, mode in pairs({
  xx = "diagnostics",
  xX = "diagnostics",
  xL = "loclist",
  xQ = "qflist",
  cs = "symbols",
  cS = "lsp",
}) do
  map(
    lhs,
    "<cmd>Trouble " .. mode .. " toggle" .. (lhs == "xX" and " filter.buf=0" or "") .. "<cr>",
    "Trouble " .. mode
  )
end
map("xt", "<cmd>TodoTrouble<cr>", "Todo (Trouble)")
map("xT", "<cmd>TodoTrouble keywords=TODO,FIX,FIXME<cr>", "Todo/Fix/Fixme (Trouble)")
local function explorer(cwd)
  local opts = { cwd = cwd }
  if vim.o.columns < 110 then
    opts.layout = { preset = "select", layout = { width = 0.86, min_width = 1, height = 0.8 } }
    opts.auto_close, opts.jump = true, { close = true }
  end
  Snacks.explorer(opts)
end

for _, lhs in ipairs({ "e", "fe" }) do
  map(lhs, function() explorer(root()) end, "Explorer (Root Dir)")
end
for _, lhs in ipairs({ "E", "fE" }) do
  map(lhs, function() explorer(vim.fn.getcwd()) end, "Explorer (cwd)")
end
map("be", function() Snacks.picker.buffers() end, "Buffer Explorer")
map("ge", function() Snacks.picker.git_status() end, "Git Explorer")
local function history(kind)
  return function()
    local opts = {}
    if vim.o.columns < 120 then
      opts.layout = { preset = "vertical", layout = { width = 0.92, min_width = 1, height = 0.88, min_height = 1 } }
    end
    Snacks.picker[kind](opts)
  end
end
map("gb", history("git_log_line"), "Git Blame Line")
map("gf", history("git_log_file"), "Git Current File History")
map("gL", function() Snacks.picker.git_log() end, "Git Log (cwd)")
map("gB", function() Snacks.gitbrowse() end, "Git Browse (open)", { "n", "x" })
map("gY", function()
  Snacks.gitbrowse({ open = function(url) vim.fn.setreg("+", url) end })
end, "Git Browse (copy)", { "n", "x" })
map("gg", function() Snacks.lazygit({ cwd = root() }) end, "Lazygit (Root Dir)")
map("gG", function() Snacks.lazygit() end, "Lazygit (cwd)")
map("qs", function() require("persistence").load() end, "Restore Session")
map("qS", function() require("persistence").select() end, "Select Session")
map("ql", function() require("persistence").load({ last = true }) end, "Restore Last Session")
map("qd", function() require("persistence").stop() end, "Don't Save Current Session")

local function terminal() Snacks.terminal(nil, { cwd = root() }) end
map("ft", terminal, "Terminal (Root Dir)")
map("fT", function() Snacks.terminal() end, "Terminal (cwd)")
local function focus_terminal()
  if vim.b.snacks_terminal then
    for _, term in ipairs(Snacks.terminal.list()) do
      if term.buf == vim.api.nvim_get_current_buf() then return term:hide() end
    end
  end
  Snacks.terminal.focus(nil, { cwd = root() })
end
vim.keymap.set({ "n", "t" }, "<C-/>", focus_terminal, { desc = "Terminal (Root Dir)" })
vim.keymap.set({ "n", "t" }, "<C-_>", focus_terminal, { desc = "which_key_ignore" })

for _, cmd in ipairs({ "Nx", "NxActions" }) do
  vim.api.nvim_create_user_command(cmd, function() require("config.nx")() end, { desc = "Nx Actions" })
end
map("nx", "<cmd>NxActions<cr>", "Nx Actions")
