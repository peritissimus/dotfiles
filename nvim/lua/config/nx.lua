-- The graph includes targets inferred by Nx plugins as well as project.json.
local function actions(nodes)
  local items = {}
  for project, node in pairs(nodes) do
    for target, opts in pairs(node.data.targets or {}) do
      local name = project .. ":" .. target
      items[#items + 1] = name
      for config in pairs(opts.configurations or {}) do
        items[#items + 1] = name .. ":" .. config
      end
    end
  end
  table.sort(items)
  return items
end

local pending
return function()
  local workspace = vim.fs.root(0, "nx.json") or vim.fs.root(vim.fn.getcwd(), "nx.json")
  if not workspace then return vim.notify("No Nx workspace found", vim.log.levels.WARN) end
  local nx = vim.fs.joinpath(workspace, "node_modules", ".bin", "nx")
  if vim.fn.executable(nx) == 0 then nx = vim.fn.exepath("nx") end
  if nx == "" then return vim.notify("Install Nx in this workspace", vim.log.levels.ERROR) end
  if pending then pending:kill("sigterm") end
  local buf = vim.api.nvim_get_current_buf()
  local job
  job = vim.system(
    { nx, "graph", "--file=stdout" },
    { cwd = workspace, text = true },
    vim.schedule_wrap(function(result)
      if pending ~= job then return end
      pending = nil
      if buf ~= vim.api.nvim_get_current_buf() then return end
      local ok, data = pcall(vim.json.decode, result.stdout)
      if result.code ~= 0 or not (ok and data.graph and data.graph.nodes) then
        return vim.notify("Cannot load Nx targets\n" .. vim.trim(result.stderr), vim.log.levels.ERROR)
      end
      local items = actions(data.graph.nodes)
      if #items == 0 then return vim.notify("This Nx workspace has no targets") end
      vim.ui.select(items, { prompt = "Nx actions" }, function(target)
        if target then Snacks.terminal.open({ nx, "run", target }, { cwd = workspace, auto_close = false }) end
      end)
    end)
  )
  pending = job
end
