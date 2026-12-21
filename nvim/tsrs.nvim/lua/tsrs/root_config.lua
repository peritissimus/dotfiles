local M = {}
local projects = {}

-- tsrs discovers tsconfig.json by name. Inherit compiler options and aliases,
-- but keep the virtual project's include patterns at the workspace root.
local text = vim.json.encode({
  extends = "./tsconfig.base.json",
  include = { "*.ts", "*.tsx", "*.cts", "*.mts" },
  compilerOptions = { noEmit = true },
})

local function use_base(root)
  return not vim.uv.fs_stat(root .. "/tsconfig.json")
    and not vim.uv.fs_stat(root .. "/jsconfig.json")
    and vim.uv.fs_stat(root .. "/tsconfig.base.json") ~= nil
end

local function sync(client, project)
  local needed = next(project.buffers) ~= nil and use_base(client.root_dir)
  if needed == project.open or client:is_stopped() then return end

  local doc = { uri = vim.uri_from_fname(client.root_dir .. "/tsconfig.json") }
  if needed then
    doc.languageId, doc.version, doc.text = "jsonc", 1, text
  end
  local method = needed and "textDocument/didOpen" or "textDocument/didClose"
  if client:notify(method, { textDocument = doc }) then project.open = needed end
end

local function watch(client, project)
  -- Recheck when switching branches or creating a real project config.
  return vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained", "BufWritePost" }, {
    callback = function(event)
      if event.event == "BufEnter" and not project.buffers[event.buf] then return end
      local previous = project.open
      sync(client, project)
      if project.open == previous then return end
      for buf in pairs(project.buffers) do
        client:request("textDocument/diagnostic", { textDocument = { uri = vim.uri_from_bufnr(buf) } }, nil, buf)
      end
    end,
  })
end

function M.attach(client, buf)
  if not vim.bo[buf].filetype:match("^typescript") then return end
  if vim.fs.dirname(vim.api.nvim_buf_get_name(buf)) ~= client.root_dir then return end
  local project = projects[client.id]
  if not project then
    if not use_base(client.root_dir) then return end
    project = { buffers = {}, open = false }
    projects[client.id] = project
    project.watch = watch(client, project)
  end
  project.buffers[buf] = true
  sync(client, project)
  return project
end

function M.detach(client, buf)
  local project = projects[client.id]
  if not project then return end
  project.buffers[buf] = nil
  if next(project.buffers) then return end
  vim.api.nvim_del_autocmd(project.watch)
  projects[client.id] = nil
  sync(client, project)
end

return M
