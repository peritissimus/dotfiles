-- nvim -u NONE -i NONE -n -l tests/smoke.lua
local api = vim.api
local path = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
vim.opt.runtimepath:prepend(path)
vim.cmd("filetype on")
vim.opt.hidden = true
vim.g.mapleader = " "
local tsrs = require("tsrs")
assert(vim.fn.executable("tsrs") == 1, "Add tsrs to PATH for this test")
local tmp = vim.fn.tempname()
vim.fn.mkdir(tmp, "p")
local root = assert(vim.uv.fs_realpath(tmp))
local function write(file, lines) assert(vim.fn.writefile(lines, root .. "/" .. file) == 0) end
local function wait(label, condition) assert(vim.wait(10000, condition, 15), label) end
local function contents(buf) return table.concat(api.nvim_buf_get_lines(buf or 0, 0, -1, false), "\n") end
local function server() return vim.lsp.get_clients({ bufnr = 0, name = "tsrs" })[1] end
local function diagnostic(code)
  for _, item in ipairs(vim.diagnostic.get(0)) do
    if item.code == code then return item.user_data.lsp end
  end
end

local function check_rename()
  local target = root .. "/consumer.ts"
  local input, notify, notice = vim.ui.input, vim.notify, nil
  vim.ui.input = function(_, submit) submit(target) end
  vim.notify = function(message, ...) notice = message end
  vim.cmd("TsrsRenameFile")
  wait("existing destination", function() return notice and notice:find("already exists") end)
  assert(vim.fn.filereadable(root .. "/lib.ts") == 1 and vim.fn.readfile(target)[1]:match("import"))
  target = root .. "/renamed.ts"
  api.nvim_buf_set_lines(0, -1, -1, false, { "// unsaved" })
  vim.cmd("TsrsRenameFile")
  wait("rename", function() return api.nvim_buf_get_name(0) == target end)
  assert(vim.bo.modified and contents():find("unsaved"))
  assert(not table.concat(vim.fn.readfile(target)):find("unsaved"))
  for _, file in ipairs({ "/main.ts", "/consumer.ts" }) do
    assert(contents(vim.fn.bufnr(root .. file)):find("./renamed", 1, true))
    assert(vim.fn.readfile(root .. file)[1]:find("./lib", 1, true))
  end
  vim.ui.input, vim.notify = input, notify
end

local function check()
  write("tsconfig.json", {
    vim.json.encode({
      compilerOptions = {
        module = "ESNext",
        moduleResolution = "bundler",
        target = "ES2022",
        strict = true,
        allowUnreachableCode = false,
        noUnusedLocals = true,
        noEmit = true,
        types = {},
      },
    }),
  })
  write(
    "lib.ts",
    { "export const twice = (x: number) => x * 2", "export const answer = 42", "export const unused = 0" }
  )
  write("consumer.ts", { 'import { twice } from "./lib"', "export const value = twice(3)" })
  write("main.ts", {
    'import { twice, unused } from "./lib"',
    "export const value = twice(answer)",
    "export function example() {",
    '  const unusedLocal = "🦀"',
    "  const keepSideEffects = console.log(42)",
    "  /* 🍎 */ await Promise.resolve()",
    "  return 1",
    '  /* 🛑 */ console.log("unreachable")',
    "}",
  })
  assert(tsrs.executable(root) == vim.fn.exepath("tsrs"))
  vim.fn.mkdir(root .. "/node_modules/.bin", "p")
  local executable = root .. "/node_modules/.bin/tsrs"
  assert(vim.uv.fs_symlink(vim.fn.exepath("tsrs"), executable))
  assert(tsrs.executable(root) == executable)
  tsrs.setup()
  vim.cmd.edit(vim.fn.fnameescape(root .. "/main.ts"))
  wait("no tsrs", server)
  local client, buf = server(), api.nvim_get_current_buf()
  assert(client.root_dir == root and client.config.tsrs_binary == executable)
  assert(client.offset_encoding == "utf-16")
  assert(#vim.lsp.get_clients({ bufnr = buf }) == 1)
  wait("initial diagnostics", function() return diagnostic(2304) and diagnostic(1308) end)
  -- Merge local fixes into versioned edits without discarding the server's edits.
  local doc = { uri = vim.uri_from_bufnr(buf), version = 1 }
  local mark = { line = 0, character = 0 }
  local edits = { { newText = "// test", range = { start = mark, ["end"] = mark } } }
  local action = { edit = { documentChanges = { { textDocument = doc, edits = edits } } } }
  local ctx = { buf = buf, client = client, doc = doc, name = "FixAll" }
  local result = require("tsrs.fixes").extend(ctx, action, { diagnostic(1308) })
  local change = result.edit.documentChanges[1]
  assert(change.textDocument.version == 1 and change.edits[1].newText == "// test")
  assert(#change.edits == 2 and change.edits[2].newText == "async ")
  vim.cmd("TsrsInfo")
  vim.cmd("TSToolsAddMissingImports sync")
  assert(contents():match("import [^\n]+answer") and not contents():match("async function"))
  wait("missing import persists", function() return not diagnostic(2304) end)
  vim.cmd("TsrsFixAll sync")
  assert(contents():find("async function example") and not contents():find("unreachable"))
  assert(contents():find("/* 🍎 */ await", 1, true) and contents():find("/* 🛑 */", 1, true))
  vim.cmd("TsrsRemoveUnused sync")
  assert(not contents():find("unused") and contents():find("keepSideEffects"))
  vim.cmd("TsrsOrganizeImports sync")
  vim.cmd("TsrsSortImports sync")
  api.nvim_win_set_cursor(0, { 2, 22 })
  vim.cmd("TsrsGoToSourceDefinition sync")
  assert(api.nvim_buf_get_name(0) == root .. "/lib.ts")
  wait("shared workspace", function() return server() == client end)
  vim.cmd("TsrsFileReferences sync")
  assert(#vim.fn.getqflist() == 2)
  vim.cmd.cclose()
  check_rename()
  api.nvim_set_current_buf(buf)
  local notify, warning = vim.notify, nil
  vim.notify = function(msg, ...) warning = msg end
  vim.cmd("TsrsRemoveUnusedImports")
  api.nvim_buf_set_lines(buf, -1, -1, false, { "// intervening edit" })
  wait("stale command", function() return warning and warning:match("Buffer changed") end)
  assert(contents():find("intervening edit"))
  vim.notify = notify
  vim.lsp.buf_detach_client(buf, client.id)
  assert(not api.nvim_buf_get_commands(buf, {}).TsrsInfo)
end

local ok, failure = xpcall(check, debug.traceback)
for _, client in ipairs(vim.lsp.get_clients({ name = "tsrs" })) do
  client:stop()
  vim.wait(1200, function() return client:is_stopped() end)
end
vim.fn.delete(tmp, "rf")
assert(ok, failure)
print("tsrs.nvim smoke test passed")
