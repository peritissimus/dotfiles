-- From this checkout, with plugins installed:
-- nvim --headless -n -i NONE -c 'luafile tests/git_history.lua'
assert(#vim.api.nvim_list_uis() == 0, "Run in a fresh headless Neovim")
local root = vim.fn.tempname()
assert(vim.fn.mkdir(root, "p") == 1)
local old, file = [[old "retail" prices.txt]], "prices [today].txt"

local function git(...)
  local result = vim
    .system({ "git", ... }, {
      cwd = root,
      clear_env = true,
      env = {
        PATH = vim.env.PATH,
        HOME = root,
        GIT_CONFIG_NOSYSTEM = "1",
        GIT_AUTHOR_NAME = "Test",
        GIT_AUTHOR_EMAIL = "test@example.invalid",
        GIT_COMMITTER_NAME = "Test",
        GIT_COMMITTER_EMAIL = "test@example.invalid",
      },
    })
    :wait()
  assert(result.code == 0, result.stderr)
  return result.stdout
end

local function check(keys, expected, last_file)
  vim.fn.maparg(" " .. keys, "n", false, true).callback()
  local picker
  assert(
    vim.wait(3000, function()
      picker = Snacks.picker.get({ tab = false })[1]
      return picker and picker.shown and not picker:is_active() and picker:count() > 0
    end),
    keys
  )
  local items = picker:items()
  assert(vim.deep_equal(vim.tbl_map(function(item) return item.msg end, items), expected), keys)
  if last_file then assert(vim.fs.basename(items[#items].file) == last_file, keys) end
  assert(picker.opts.confirm == "focus_preview", keys)
  picker:action("confirm")
  assert(vim.wait(1000, function() return vim.api.nvim_get_current_win() == picker.preview.win.win end), keys)
  picker:close()
end

local function run()
  vim.o.columns, vim.o.lines = 140, 40
  vim.cmd.cd(vim.fn.fnameescape(root))
  git("init", "-q")
  vim.fn.writefile({ "10", "USD" }, old)
  git("add", "--", old)
  git("commit", "-qm", "Create")
  git("mv", "--", old, file)
  git("commit", "-qm", "Rename")
  vim.fn.writefile({ "15", "USD" }, file)
  git("commit", "-qam", "Update")
  vim.fn.writefile({ "15", "EUR" }, file)
  git("add", "--", file)
  vim.fn.writefile({ "15", "GBP" }, file)
  vim.cmd.edit(vim.fn.fnameescape(file))
  check("gf", { "Update", "Rename" }, file)
  check("gF", { "Update", "Rename", "Create" }, old)
  check("gb", { "Update", "Create" }, old)
  check("gL", { "Update", "Rename", "Create" })
  assert(git("show", "HEAD:" .. file) == "15\nUSD\n")
  assert(git("show", ":" .. file) == "15\nEUR\n")
  assert(vim.fn.readfile(file)[2] == "GBP")
end

local cwd = vim.fn.getcwd()
local ok, err = xpcall(run, debug.traceback)
vim.cmd.cd(vim.fn.fnameescape(cwd))
vim.fn.delete(root, "rf")
if not ok then
  print(err)
  vim.cmd.cquit()
end
print("Git history smoke test passed")
vim.cmd.qa()
