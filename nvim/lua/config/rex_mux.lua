-- Rex adapter for Navigator.nvim, which only knows tmux and WezTerm.
local M = {}

local directions = { h = "left", j = "down", k = "up", l = "right" }

local function rex(args)
  local ok, process = pcall(vim.system, vim.list_extend({ "rex" }, args), { text = true })
  if not ok then return nil end
  local result = process:wait(1000)
  return result.code == 0 and result.stdout or nil
end

---Returns a mux when nvim runs directly in a Rex pane, or nil elsewhere.
function M.detect()
  local block = vim.env.REX_BLOCK
  -- Inside tmux, the neighbouring panes belong to tmux.
  if not block or vim.env.TMUX then return nil end

  local mux = require("Navigator.mux.vi"):new()

  function mux:navigate(direction)
    local target = directions[direction]
    if target then rex({ "focus", target, "--wrap", "-s", block }) end
    return self
  end

  function mux.zoomed()
    local output = rex({ "session", "inspect", block, "--json" })
    local ok, session = pcall(vim.json.decode, output or "")
    if not ok then return false end
    for _, window in ipairs(session.windows or {}) do
      if window.zoomed_block_id == block then return true end
    end
    return false
  end

  return mux
end

return M
