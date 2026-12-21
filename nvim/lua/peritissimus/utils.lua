-- RGB to HSL adapted from https://github.com/EmmanuelOga/columns/blob/master/utils/color.lua
local M = {}

local function hex_to_hsl(hex)
  if hex:match("^#%x%x%x$") then hex = hex:gsub("%x", "%0%0") end
  if not hex:match("^#%x%x%x%x%x%x$") then return hex end

  local function channel(i) return tonumber(hex:sub(i, i + 1), 16) / 255 end
  local r, g, b = channel(2), channel(4), channel(6)
  local high, low = math.max(r, g, b), math.min(r, g, b)
  local lightness = (high + low) / 2
  local hue, saturation = 0, 0
  if high ~= low then
    local delta = high - low
    saturation = delta / (lightness > 0.5 and (2 - high - low) or (high + low))
    if high == r then
      hue = (g - b) / delta + (g < b and 6 or 0)
    elseif high == g then
      hue = (b - r) / delta + 2
    else
      hue = (r - g) / delta + 4
    end
  end
  local function round(x) return math.floor(x + 0.5) end
  return ("hsl(%d, %d, %d)"):format(round(hue / 6 * 360), round(saturation * 100), round(lightness * 100))
end

function M.replaceHexWithHSL()
  if not vim.bo.modifiable then return vim.notify("Buffer is read-only", vim.log.levels.WARN) end
  local line = vim.api.nvim_get_current_line()
  local updated = line:gsub("#[%w_%-]+", hex_to_hsl)
  if line ~= updated then vim.api.nvim_set_current_line(updated) end
end

function M.remove_empty_lines()
  -- Visual marks refer to the last completed selection until Visual mode ends.
  local anchor, cursor = vim.fn.line("v"), vim.fn.line(".")
  local first, last = math.min(anchor, cursor) - 1, math.max(anchor, cursor)
  vim.cmd("normal! \27")
  local selected = vim.api.nvim_buf_get_lines(0, first, last, false)
  local kept = vim.tbl_filter(function(line) return line:find("%S") end, selected)
  if #kept ~= #selected then vim.api.nvim_buf_set_lines(0, first, last, false, kept) end
end

return M
