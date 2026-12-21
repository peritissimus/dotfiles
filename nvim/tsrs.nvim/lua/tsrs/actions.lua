-- Keep requests scoped to the initiating buffer and reject edits after typing.
local M = {}
local sources = {
  OrganizeImports = "source.organizeImports.ts",
  SortImports = "source.sortImports.ts",
  RemoveUnusedImports = "source.removeUnusedImports.ts",
}

local function locations(result, encoding, title, jump)
  if not result or #result == 0 then return vim.notify("No " .. title:lower() .. " found") end
  if jump and #result == 1 then return vim.lsp.util.show_document(result[1], encoding, { focus = true }) end
  vim.fn.setqflist({}, " ", { title = title, items = vim.lsp.util.locations_to_items(result, encoding) })
  vim.cmd("botright copen")
end

-- A same-directory rename preview identifies an import of this module.
-- Only ask for references at that import. Never apply the preview edits.
local function import_position(edit, uri)
  -- Neovim can negotiate either WorkspaceEdit representation with tsrs.
  local changes = edit.changes or {}
  for _, change in ipairs(edit.documentChanges or {}) do
    if change.textDocument then changes[change.textDocument.uri] = change.edits end
  end
  for file, edits in pairs(changes) do
    if file ~= uri and file:match("%.[cm]?[jt]sx?$") and edits[1] then
      return { textDocument = { uri = file }, position = edits[1].range.start, context = { includeDeclaration = false } }
    end
  end
end

local function references(ctx)
  local uri = ctx.doc.uri
  local preview = { files = { { oldUri = uri, newUri = uri:gsub("([^/]+)$", "__refs__%1") } } }
  ctx.request("workspace/willRenameFiles", preview, function(edit)
    local params = import_position(edit, uri)
    if not params then return ctx.done(nil, {}) end
    ctx.request("textDocument/references", params, function(result) ctx.done(nil, result) end)
  end)
end

-- Only the requested rename touches disk. Keep text document versions intact.
local function retarget(edit, from, to)
  if not edit then return true end
  for _, change in ipairs(edit.documentChanges or {}) do
    if not change.textDocument then return false end
    if change.textDocument.uri == from then change.textDocument.uri = to end
  end
  if edit.changes and edit.changes[from] then
    edit.changes[to], edit.changes[from] = edit.changes[from], nil
  end
  return true
end

-- Keep the source buffer and its unsaved edits. Never replace another file
-- or buffer, and only update importers after the filesystem rename succeeds.
local function rename_file(client, buf)
  local source = vim.api.nvim_buf_get_name(buf)
  vim.ui.input({ prompt = "New path: ", default = source, completion = "file" }, function(value)
    if not value or value == "" then return end
    local target = vim.fn.fnamemodify(value, ":p")
    if source == target then return end
    local from, to = vim.uri_from_fname(source), vim.uri_from_fname(target)
    local params = { files = { { oldUri = from, newUri = to } } }
    local tick = vim.api.nvim_buf_get_changedtick(buf)
    local requested = client:request("workspace/willRenameFiles", params, function(err, edit)
      if err then return vim.notify(err.message, vim.log.levels.ERROR) end
      if not vim.api.nvim_buf_is_loaded(buf) or vim.api.nvim_buf_get_name(buf) ~= source then return end
      if tick ~= vim.api.nvim_buf_get_changedtick(buf) then
        return vim.notify("Buffer changed, retry the rename", vim.log.levels.WARN)
      end
      if vim.uv.fs_lstat(target) or vim.fn.bufexists(target) == 1 then
        return vim.notify("Destination already exists", vim.log.levels.ERROR)
      end
      if not retarget(edit, from, to) then
        return vim.notify("Rename includes additional file operations", vim.log.levels.ERROR)
      end
      local ok, reason = vim.uv.fs_rename(source, target)
      if not ok then return vim.notify(reason, vim.log.levels.ERROR) end
      vim.api.nvim_buf_set_name(buf, target)
      if edit then vim.lsp.util.apply_workspace_edit(edit, client.offset_encoding) end
    end, buf)
    if not requested then vim.notify("TypeScript server unavailable", vim.log.levels.ERROR) end
  end)
end

local function code_action(ctx, kind, diag, callback)
  local pos = { line = 0, character = 0 }
  ctx.request("textDocument/codeAction", {
    textDocument = ctx.doc,
    range = diag and diag.range or { start = pos, ["end"] = pos },
    context = { only = { kind }, diagnostics = diag and { diag } or {} },
  }, callback)
end

local function import_fix(actions)
  local single
  for _, action in ipairs(actions) do
    if action.title == "Add all missing imports" then return action end
    if action.title:match("^Add import ") or action.title:match("^Update import ") then single = single or action end
  end
  return single
end

-- Import-only shortcuts must never accept a general "Fix All" edit.
local function add_imports(ctx, items, start)
  for i = start, #items do
    local item = items[i]
    if item.code == 2304 or item.code == 2552 then
      return code_action(ctx, "quickfix", item, function(actions)
        local action = import_fix(actions)
        if action then return ctx.done(nil, action) end
        add_imports(ctx, items, i + 1)
      end)
    end
  end
  ctx.done()
end

-- A pending didChange can trigger Neovim's own diagnostic refresh, which
-- cancels the command's request without calling its handler. Retry once.
local function diagnostics(ctx, callback, retried)
  local cancelled = false
  local id = ctx.request("textDocument/diagnostic", { textDocument = ctx.doc }, function(report)
    if not cancelled then callback(report) end
  end)
  if not id then return end
  vim.api.nvim_create_autocmd("LspRequest", {
    buffer = ctx.buf,
    callback = function(event)
      local data = event.data
      if data.client_id ~= ctx.client.id or data.request_id ~= id then return end
      if data.request.type == "cancel" then
        cancelled = true
        vim.schedule(function()
          if retried then return ctx.done("Diagnostic request cancelled") end
          diagnostics(ctx, callback, true)
        end)
      end
      return true
    end,
  })
end

local function fix(ctx)
  diagnostics(ctx, function(report)
    local items = report.items or {}
    if ctx.name == "AddMissingImports" then return add_imports(ctx, items, 1) end
    local kind = ctx.name == "FixAll" and "source.fixAll.ts" or sources.RemoveUnusedImports
    code_action(
      ctx,
      kind,
      nil,
      function(actions) ctx.done(nil, require("tsrs.fixes").extend(ctx, actions[1], items)) end
    )
  end)
end

local function dispatch(ctx)
  if ctx.name == "GoToSourceDefinition" then
    local params = vim.lsp.util.make_position_params(0, ctx.client.offset_encoding)
    ctx.request("custom/textDocument/sourceDefinition", params, function(result) ctx.done(nil, result) end)
  elseif ctx.name == "FileReferences" then
    references(ctx)
  elseif sources[ctx.name] then
    code_action(ctx, sources[ctx.name], nil, function(actions) ctx.done(nil, actions[1]) end)
  else
    fix(ctx)
  end
end

function M.run(client, buf, name, sync)
  if name == "RenameFile" then return rename_file(client, buf) end
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local complete = false
  local ctx = { client = client, buf = buf, name = name, doc = vim.lsp.util.make_text_document_params(buf) }
  local function valid() return vim.api.nvim_get_current_buf() == buf and vim.api.nvim_buf_get_changedtick(buf) == tick end
  function ctx.done(err, result, encoding)
    if complete then return end
    complete = true
    if err then return vim.notify(err.message or tostring(err), vim.log.levels.ERROR) end
    if not valid() then return vim.notify("Buffer changed, retry the TypeScript command", vim.log.levels.WARN) end
    encoding = encoding or client.offset_encoding
    if name == "FileReferences" then
      locations(result, encoding, "File References", false)
    elseif name == "GoToSourceDefinition" then
      locations(result, encoding, "Source Definitions", true)
    elseif result and result.edit then
      vim.lsp.util.apply_workspace_edit(result.edit, encoding)
    end
  end
  function ctx.request(method, params, callback)
    if complete then return end
    if not valid() then return ctx.done() end
    local ok, id = client:request(method, params, function(err, result)
      if complete then return end
      if err or not valid() then return ctx.done(err) end
      callback(result or {})
    end, buf)
    if not ok then return ctx.done("TypeScript server unavailable") end
    return id
  end
  dispatch(ctx)
  if sync and not vim.wait(30000, function() return complete end) then ctx.done("TypeScript action timed out") end
end

return M
