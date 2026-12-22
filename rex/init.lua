-- Ctrl+A is the prefix. AeroSpace owns Alt+number for workspaces.
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
rex.bind("ctrl+a>r", "client.config.reload")
rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+a>-", "pane.split", { direction = "down" })
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>m", "pane.zoom")
rex.bind("ctrl+a>y", "pane.copy_id")

-- Repeat mode keeps resize and zoom available until Enter or Escape.
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>ctrl+r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/m", "pane.zoom")

-- These programs move between their own splits, so they receive Ctrl+H/J/K/L.
local navigators = {
  nvim = true, vim = true, vi = true, view = true, vimdiff = true, nvimdiff = true,
  tmux = true,
}

local function focus_unless_navigator(direction)
  return function()
    local process = rex.block.call("com.superlogical.terminal", "process", {})
    local foreground = process and process.foreground
    if foreground and navigators[foreground.name] then
      return false
    end
    rex.session.focus_direction{ direction = direction, wrap = true }
    return true
  end
end

local directions = { h = "left", j = "down", k = "up", l = "right" }
for key, direction in pairs(directions) do
  rex.bind("ctrl+" .. key, focus_unless_navigator(direction))
  rex.bind("ctrl+a>" .. key, "pane.focus", { direction = direction })
  local resize = { amount = 10, direction = direction }
  rex.bind("ctrl+a>shift+" .. key, "pane.resize", resize)
  rex.bind("repeat/shift+" .. key, "pane.resize", resize)
end

rex.bind("ctrl+a>n", "client.tab.next")
rex.bind("ctrl+a>p", "client.tab.previous")
rex.bind("ctrl+a>,", "client.tab.rename")
rex.bind("ctrl+a>/", "client.find.open")
for index = 1, 9 do
  rex.bind("ctrl+a>" .. index, "client.tab.goto", { index = index })
end
