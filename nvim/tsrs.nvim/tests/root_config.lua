-- nvim -u NONE -n -i NONE -l tests/root_config.lua
local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"))
vim.cmd("filetype on")
vim.o.hidden = true
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp .. "/node_modules/@types/node", "p")
vim.fn.mkdir(tmp .. "/lib")
local root = assert(vim.uv.fs_realpath(tmp))
local function write(name, text) assert(vim.fn.writefile({ text }, root .. "/" .. name) == 0) end
local function wait(label, test) assert(vim.wait(5000, test, 10), label) end
local config = root .. "/tsconfig.json"
local opens, closes = 0, 0
api.nvim_create_autocmd("LspNotify", {
  callback = function(event)
    local data = event.data
    local doc = data.params and data.params.textDocument
    if not doc or doc.uri ~= vim.uri_from_fname(config) then return end
    if data.method == "textDocument/didOpen" then opens = opens + 1 end
    if data.method == "textDocument/didClose" then closes = closes + 1 end
  end,
})

local client
local function edit(name)
  vim.cmd.edit(vim.fn.fnameescape(root .. "/" .. name))
  wait("tsrs did not attach to " .. name, function()
    local attached = vim.lsp.get_clients({ bufnr = 0, name = "tsrs" })[1]
    if not attached then return false end
    client = client or attached
    return client == attached and attached.initialized
  end)
  return api.nvim_get_current_buf()
end

local function has(buf, code)
  for _, item in ipairs(vim.diagnostic.get(buf)) do
    if item.code == code then return true end
  end
  return false
end

local function info()
  local notify, message = vim.notify, nil
  vim.notify = function(text, ...) message = text end
  vim.cmd.TsrsInfo()
  vim.notify = notify
  return message
end

local function check()
  write("nx.json", "{}")
  write("tsconfig.base.json", [[{"compilerOptions":{"types":["node"]}}]])
  write("node_modules/@types/node/index.d.ts", [[declare const process: { env: { NAME: string } };]])
  write("lib/tsconfig.json", [[{"compilerOptions":{"types":[]}}]])
  local source = [[export const value: number = process.env.NAME;]]
  for _, name in ipairs({ "lib/main.ts", "drizzle.config.ts", "second.mts", "later.ts" }) do
    write(name, source)
  end
  require("tsrs").setup()
  local nested = edit("lib/main.ts")
  wait("nested project must report missing process", function() return has(nested, 2591) end)
  assert(opens == 0)
  local first = edit("drizzle.config.ts")
  wait("base types must expose the actual string-to-number mismatch", function() return has(first, 2322) end)
  assert(not has(first, 2591) and not vim.bo[first].modified)
  assert(info():find("tsconfig.base.json", 1, true))
  assert(not vim.uv.fs_stat(config) and vim.fn.bufnr(config) == -1)
  local second = edit("second.mts")
  wait("second root file", function() return has(second, 2322) end)
  assert(opens == 1 and closes == 0)
  local request = { textDocument = { uri = vim.uri_from_bufnr(nested) } }
  local response = client:request_sync("textDocument/diagnostic", request, 3000, nested)
  assert(response.result.items[1].code == 2591, "nested project inherited root types")
  -- A second pull diagnostic provider, like ESLint, stays attached on a tsrs restart.
  local other = vim.lsp.start(
    { name = "other", cmd = { "tsrs", "--lsp", "-stdio" }, root_dir = root },
    { bufnr = first }
  )
  wait("second diagnostic provider", function()
    local peer = vim.lsp.get_client_by_id(other)
    return peer and peer.initialized and peer:supports_method("textDocument/diagnostic", first)
  end)
  local ns = vim.lsp.diagnostic.get_namespace(other, true)
  vim.diagnostic.set(ns, first, { { lnum = 0, col = 0, message = "unrelated" } })
  assert(has(first, 2322))
  vim.lsp.buf_detach_client(first, client.id)
  assert(not has(first, 2322), "detached tsrs diagnostics survived")
  assert(#vim.diagnostic.get(first, { namespace = ns }) == 1 and has(second, 2322))
  assert(closes == 0)
  write("tsconfig.json", [[{"compilerOptions":{"types":[]}}]])
  api.nvim_exec_autocmds("FocusGained", {})
  wait("real tsconfig must take precedence", function() return closes == 1 and has(second, 2591) end)
  assert(not info():find("tsconfig.base.json", 1, true))
  vim.fn.delete(config)
  api.nvim_exec_autocmds("FocusGained", {})
  wait("return to base types", function() return opens == 2 and has(second, 2322) end)
  vim.lsp.buf_detach_client(second, client.id)
  wait("release virtual config after last root file", function() return closes == 2 end)
  write("jsconfig.json", [[{"compilerOptions":{"types":[]}}]])
  local later = edit("later.ts")
  wait("real jsconfig must take precedence", function() return has(later, 2591) end)
  assert(opens == 2 and not vim.uv.fs_stat(config))
end

local ok, err = xpcall(check, debug.traceback)
for _, server in ipairs(vim.lsp.get_clients()) do
  server:stop()
  vim.wait(1200, function() return server:is_stopped() end)
end
vim.fn.delete(tmp, "rf")
assert(ok, err)
print("tsrs.nvim root config test passed")
