local M = {}
local modes = {
  n = { "NORMAL", "Normal" },
  i = { "INSERT", "Insert" },
  c = { "COMMAND", "Command" },
  v = { "VISUAL", "Visual" },
  V = { "V-LINE", "Visual" },
  ["\22"] = { "V-BLOCK", "Visual" },
  R = { "REPLACE", "Command" },
  t = { "TERMINAL", "Insert" },
  s = { "SELECT", "Visual" },
}

local function badge(width)
  local mode = vim.api.nvim_get_mode().mode
  local label = modes[mode] or modes[mode:sub(1, 1)] or modes.n
  local text = width < 56 and label[1]:sub(1, 1) or label[1]
  return "%#Mode" .. label[2] .. "# " .. text .. " %*"
end

local function file(width, active)
  local name = vim.api.nvim_buf_get_name(0)
  if vim.bo.buftype == "terminal" then
    local term = vim.b.snacks_terminal or {}
    local cwd = vim.fn.fnamemodify(term.cwd or vim.fn.getcwd(), ":~:.")
    return (vim.fn.fnamemodify(vim.o.shell, ":t") .. "  ·  " .. cwd):gsub("%%", "%%%%")
  end
  if vim.bo.filetype == "qf" then return "Quickfix" end
  if vim.bo.filetype:match("^snacks_") then return "" end
  if vim.bo.filetype == "checkhealth" then return "Health" end
  if name == "" then return vim.bo.buftype == "" and "Untitled" or vim.bo.filetype end
  if active and width >= 112 and vim.fn.strdisplaywidth(vim.fn.fnamemodify(name, ":~:.")) < width - 64 then
    return "%f%m%r"
  end
  return "%t%m%r"
end

function M.render()
  local width = vim.api.nvim_win_get_width(0)
  local active = tonumber(vim.g.actual_curwin) == vim.api.nvim_get_current_win()
  local name = file(width, active)
  if not active then return " %<" .. name .. " " end
  local left = badge(width) .. " "
  if vim.bo.buftype ~= "" then return left .. name end
  if width >= 90 and (vim.b.gitsigns_head or "") ~= "" then left = left .. " %{b:gitsigns_head}  " end
  local right = width >= 48 and "  %l:%v " or ""
  if width >= 68 and (vim.b.servers or "") ~= "" then right = "  %{b:servers}" .. right end
  return left .. "%<" .. name .. "%=" .. (vim.b.issues or "") .. right
end

function M.setup()
  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    callback = function(e)
      local count = vim.diagnostic.count(e.buf)
      local errors, warnings = count[1] or 0, count[2] or 0
      vim.b[e.buf].issues = (errors > 0 and " %#DiagnosticError# " .. errors .. "%*" or "")
        .. (warnings > 0 and " %#DiagnosticWarn# " .. warnings .. "%*" or "")
    end,
  })
  vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
    callback = vim.schedule_wrap(function(e)
      if not vim.api.nvim_buf_is_valid(e.buf) then return end
      local names = {}
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = e.buf })) do
        names[#names + 1] = client.name
      end
      table.sort(names)
      vim.b[e.buf].servers = table.concat(names, " · ")
      vim.cmd.redrawstatus()
    end),
  })
  vim.opt.statusline = "%{%v:lua.require'config.status'.render()%}"
end

return M
