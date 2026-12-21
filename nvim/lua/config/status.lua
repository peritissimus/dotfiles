local function width() return vim.api.nvim_win_get_width(0) end
local function wide() return width() >= 110 end
local function regular() return vim.bo.buftype == "" end

local function branch()
  local head = vim.b.gitsigns_head or ""
  if vim.fn.strdisplaywidth(head) > 24 then head = vim.fn.strcharpart(head, 0, 22) .. "…" end
  return (head:gsub("%%", "%%%%"))
end

local function directory()
  if not wide() or not regular() then return "" end
  local path = vim.fn.expand("%:~:.")
  local dir = path:match("^(.+)/")
  if not dir then return "" end
  if path:match("^[/~]") or vim.fn.strdisplaywidth(path) > width() - 88 then dir = vim.fn.fnamemodify(dir, ":t") end
  return dir:gsub("%%", "%%%%") .. "/"
end

local function label(filename)
  if vim.bo.buftype == "terminal" then
    local term = vim.b.snacks_terminal or {}
    local cwd = vim.fn.fnamemodify(term.cwd or vim.fn.getcwd(), ":~:.")
    return (" " .. vim.fn.fnamemodify(vim.o.shell, ":t") .. "  ·  " .. cwd):gsub("%%", "%%%%")
  end
  if vim.bo.filetype == "gitsigns-blame" then return " 󰊢 Blame  ·  q close" end
  if vim.b.git_revision then
    return (" 󰊢 " .. vim.b.git_revision .. (vim.bo.modified and " ●" or "")):gsub("%%", "%%%%")
  end
  if not regular() then return vim.bo.filetype == "checkhealth" and " Health" or " " .. vim.bo.filetype end
  return vim.bo.filetype == "" and " " .. filename or filename
end

local function changes()
  local git = vim.b.gitsigns_status_dict
  if git then return { added = git.added, modified = git.changed, removed = git.removed } end
end

local file = {
  "filename",
  fmt = label,
  padding = { left = 0, right = 1 },
  color = { gui = "bold" },
  symbols = { modified = "●", readonly = "", unnamed = "Untitled" },
}

return {
  options = {
    theme = "tokyonight",
    globalstatus = false,
    ignore_focus = { "snacks_layout_box", "snacks_picker_list", "snacks_picker_input", "snacks_picker_preview" },
    disabled_filetypes = { statusline = { "snacks_dashboard", "snacks_layout_box", "snacks_picker_list" } },
  },
  sections = {
    lualine_a = { { "mode", fmt = function(text) return width() < 56 and text:sub(1, 1) or text end } },
    lualine_b = {
      { branch, icon = "", cond = function() return width() >= 92 end },
    },
    lualine_c = {
      { "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 }, cond = regular },
      { directory, color = "StatusLineNC", separator = "", padding = 0 },
      file,
    },
    lualine_x = {
      { "diff", source = changes, symbols = { added = " ", modified = " ", removed = " " }, cond = wide },
      { "diagnostics", symbols = { error = " ", warn = " ", info = " ", hint = "󰌵 " } },
      { "lsp_status", symbols = { done = "", separator = " · " }, cond = function() return width() >= 70 end },
    },
    lualine_y = {
      {
        "progress",
        separator = " ",
        padding = { left = 1, right = 0 },
        cond = function() return wide() and regular() end,
      },
      { "location", cond = function() return width() >= 48 and regular() end },
    },
    lualine_z = { { function() return " " .. os.date("%R") end, cond = wide } },
  },
  inactive_sections = {
    lualine_c = { { "filename", fmt = label, color = "StatusLineNC", padding = { left = 1, right = 0 } } },
    lualine_x = {},
  },
  extensions = { "lazy", "fzf", "quickfix", "trouble" },
}
