local keymap = vim.keymap
local function map(lhs, rhs, desc, mode) keymap.set(mode or "n", lhs, rhs, { silent = true, desc = desc }) end
local function leader(lhs, rhs, desc) map("<leader>" .. lhs, rhs, desc) end

-- Keep macro replay when upgrading. Neovim 0.13 assigns Q to multiple cursors.
if vim.fn.has("nvim-0.13") == 1 then
  keymap.set({ "n", "x" }, "Q", function()
    local mode = vim.fn.mode()
    if mode ~= "n" and mode ~= "V" then return "Q" end
    local register = vim.fn.reg_recorded()
    if register == "" then return "" end
    if mode == "V" then return ":normal! @" .. register .. "<cr>" end
    return "@" .. register
  end, { expr = true, silent = true, desc = "Replay Last Macro" })
end

map("x", '"_x', "Delete Character Without Yanking")
map("+", "<C-a>", "Increment")
map("-", "<C-x>", "Decrement")
map("dw", 'vb"_d', "Delete Previous Word")
map("<C-a>", "gg<S-v>G", "Select All")
map("<C-m>", "<C-i>", "Jump Forward")
leader("o", "o<Esc>^Da", "New Line Below")
leader("O", "O<Esc>^Da", "New Line Above")
map("te", ":tabedit", "Edit in New Tab")
map("<tab>", "<cmd>tabnext<cr>", "Next Tab")
map("<s-tab>", "<cmd>tabprev<cr>", "Previous Tab")
map("ss", "<cmd>split<cr>", "Split Below")
map("sv", "<cmd>vsplit<cr>", "Split Right")
for key, direction in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
  map("s" .. key, "<C-w>" .. key, "Window " .. direction)
end
for key, op in pairs({ Left = "<", Right = ">", Up = "+", Down = "-" }) do
  map("<C-w><" .. key .. ">", "<C-w>" .. op, "Resize Window")
end
map("jj", "<esc>", "Exit Insert Mode", "i")
leader("nh", "<cmd>nohlsearch<cr>", "Clear Search")
leader("r", function() require("peritissimus.utils").replaceHexWithHSL() end, "Replace Hex With HSL")
map("<leader>re", function() require("peritissimus.utils").remove_empty_lines() end, "Remove Empty Lines", "x")

map("<C-s>", "<cmd>write<cr><esc>", "Save File", { "n", "i", "v", "s" })
map("<esc>", "<cmd>nohlsearch<cr><esc>", "Escape and Clear Search", { "i", "s" })
map("<esc>", function()
  vim.cmd.nohlsearch()
  local win = vim.b.lsp_floating_preview
  if win and vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, false) end
end, "Dismiss Preview and Clear Search")
map("<M-j>", "<cmd>move .+1<cr>==", "Move Down")
map("<M-k>", "<cmd>move .-2<cr>==", "Move Up")
map("<M-j>", "<esc>:m .+1<cr>==gi", "Move Down", "i")
map("<M-k>", "<esc>:m .-2<cr>==gi", "Move Up", "i")
map("<M-j>", ":m '>+1<cr>gv=gv", "Move Down", "v")
map("<M-k>", ":m '<-2<cr>gv=gv", "Move Up", "v")
map("<", "<gv", "Indent Left", "x")
map(">", ">gv", "Indent Right", "x")

for _, key in ipairs({ ".", ",", ";" }) do
  map(key, key .. "<C-g>u", "Undo Break", "i")
end
for key, move in pairs({ j = "j", k = "k", ["<Down>"] = "j", ["<Up>"] = "k" }) do
  keymap.set(
    { "n", "x" },
    key,
    function() return vim.v.count == 0 and "g" .. move or move end,
    { expr = true, desc = move == "j" and "Down" or "Up" }
  )
end
for _, key in ipairs({ "n", "N" }) do
  keymap.set({ "n", "x", "o" }, key, function()
    local next_match = (vim.v.searchforward == 1) == (key == "n")
    return (next_match and "n" or "N") .. (vim.fn.mode() == "n" and "zv" or "")
  end, { expr = true, desc = key == "n" and "Next Search Result" or "Prev Search Result" })
end
for _, key in ipairs({ "<C-f>", "<C-b>" }) do
  keymap.set({ "n", "i", "s" }, key, function()
    local win = vim.b.lsp_floating_preview
    if not win or not vim.api.nvim_win_is_valid(win) then return key end
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(win) then
        vim.api.nvim_win_call(win, function() vim.cmd.normal({ vim.keycode(key), bang = true }) end)
      end
    end)
    return ""
  end, { expr = true, desc = key == "<C-f>" and "Scroll Forward" or "Scroll Backward" })
end
for key, size in pairs({ Up = "+2", Down = "-2", Left = "-2", Right = "+2" }) do
  local scope = (key == "Left" or key == "Right") and "vertical " or ""
  map("<C-" .. key .. ">", "<cmd>" .. scope .. "resize " .. size .. "<cr>", "Resize Window")
end
for key, action in pairs({
  ["<tab>"] = "new",
  ["]"] = "next",
  ["["] = "previous",
  d = "close",
  f = "first",
  l = "last",
  o = "only",
}) do
  leader("<tab>" .. key, "<cmd>tab" .. action .. "<cr>", "Tab " .. action)
end
map("<C-w><space>", function() require("which-key").show({ keys = "<c-w>", loop = true }) end, "Window Mode")
leader("-", "<C-w>s", "Split Window Below")
leader("|", "<C-w>v", "Split Window Right")
leader("wd", "<C-w>c", "Close Window")
leader("wm", function() Snacks.zen.zoom() end, "Toggle Zoom Mode")
leader("?", function() require("which-key").show({ global = false }) end, "Buffer Keymaps")
leader("l", "<cmd>Lazy<cr>", "Plugins")
leader("L", "<cmd>Lazy log<cr>", "Plugin Changelog")
leader("fn", "<cmd>enew<cr>", "New File")
leader("qq", "<cmd>qa<cr>", "Quit All")
leader("K", "<cmd>norm! K<cr>", "Keywordprg")
leader("cm", "<cmd>Mason<cr>", "Mason")
leader("cl", "<cmd>silent checkhealth vim.lsp<cr>", "LSP Info")
leader("cd", vim.diagnostic.open_float, "Line Diagnostics")

local function code_action(opts)
  if #vim.lsp.get_clients({ bufnr = 0, method = "textDocument/codeAction" }) == 0 then
    local ft = vim.bo.filetype ~= "" and vim.bo.filetype or "this buffer"
    return vim.notify(
      "No provider attached for " .. ft .. ".\nSpace c l  ·  Check language servers",
      vim.log.levels.INFO,
      { title = "Code Actions" }
    )
  end
  vim.lsp.buf.code_action(opts)
end
map("<leader>ca", code_action, "Code Action", { "n", "x" })
leader("cA", function() code_action({ context = { only = { "source" }, diagnostics = {} } }) end, "Source Action")

leader("xl", "<cmd>lopen<cr>", "Location List")
leader("xq", "<cmd>copen<cr>", "Quickfix List")

for key, direction in pairs({ ["["] = -1, ["]"] = 1 }) do
  local prev = direction == -1
  local label = prev and "Previous " or "Next "
  for suffix, severity in pairs({ d = 0, e = vim.diagnostic.severity.ERROR, w = vim.diagnostic.severity.WARN }) do
    map(
      key .. suffix,
      function()
        vim.diagnostic.jump({
          count = direction * vim.v.count1,
          severity = severity ~= 0 and severity or nil,
          float = true,
        })
      end,
      label .. ({ d = "Diagnostic", e = "Error", w = "Warning" })[suffix]
    )
  end
  map(key .. "q", function()
    local trouble = package.loaded.trouble
    if trouble and trouble.is_open() then
      trouble[prev and "prev" or "next"]({ skip_groups = true, jump = true })
    else
      vim.cmd(prev and "cprevious" or "cnext")
    end
  end, label .. "Quickfix Item")
  map(key .. "t", function() require("todo-comments")[prev and "jump_prev" or "jump_next"]() end, label .. "Todo")
  map(key .. "b", prev and "<cmd>bprev<cr>" or "<cmd>bnext<cr>", label .. "Buffer")
  map(key .. "B", prev and "<cmd>BufferLineMovePrev<cr>" or "<cmd>BufferLineMoveNext<cr>", "Move Buffer " .. label)
end

map("H", "<cmd>bprev<cr>", "Prev Buffer")
map("L", "<cmd>bnext<cr>", "Next Buffer")
map("gco", "ox<esc><cmd>normal gcc<cr>fxa<bs>", "Add Comment Below")
map("gcO", "Ox<esc><cmd>normal gcc<cr>fxa<bs>", "Add Comment Above")
leader("bb", "<C-^>", "Switch to Other Buffer")
leader("`", "<C-^>", "Switch to Other Buffer")
leader("bD", "<cmd>bdelete<cr>", "Delete Buffer and Window")
leader("bd", function() Snacks.bufdelete() end, "Delete Buffer")
leader("bo", function() Snacks.bufdelete.other() end, "Delete Other Buffers")
leader("bi", function() Snacks.bufdelete.invisible() end, "Delete Invisible Buffers")
leader("bp", "<cmd>BufferLineTogglePin<cr>", "Toggle Pin")
leader("bP", "<cmd>BufferLineGroupClose ungrouped<cr>", "Delete Non-Pinned Buffers")
leader("bj", "<cmd>BufferLinePick<cr>", "Pick Buffer")
leader("bl", "<cmd>BufferLineCloseLeft<cr>", "Delete Buffers to the Left")
leader("br", "<cmd>BufferLineCloseRight<cr>", "Delete Buffers to the Right")
