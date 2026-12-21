-- nvim --headless -n -i NONE -c 'luafile tests/picker_swap.lua'
assert(#vim.api.nvim_list_uis() == 0, "Run in a fresh headless Neovim")
local root = vim.fn.tempname()
assert(vim.fn.mkdir(root, "p") == 1)
root = assert(vim.uv.fs_realpath(root))

local function run()
  vim.opt.directory = root .. "//"
  vim.o.updatecount = 200
  vim.o.undofile = false
  local file = root .. "/example [one] #%.txt"
  vim.fn.writefile({ "one", "two", "three" }, file)
  -- Retain a real swap with a live owner without opening a second editor.
  vim.cmd.edit(vim.fn.fnameescape(file))
  local swap = vim.fn.swapname("")
  assert(swap ~= "" and vim.uv.fs_copyfile(swap, root .. "/saved"))
  vim.cmd.bwipeout()
  assert(vim.uv.fs_rename(root .. "/saved", swap))

  require("lazy").load({ plugins = { "fzf-lua" } })
  local actions = require("fzf-lua.config").globals.actions.files
  local choice, prompts = "q", 0
  vim.api.nvim_create_autocmd("SwapExists", {
    callback = function()
      assert(vim.v.swapname == swap)
      prompts = prompts + 1
      vim.v.swapchoice = choice
    end,
  })
  local start = root .. "/start.txt"
  vim.fn.writefile({ "before" }, start)
  vim.cmd.edit(start)
  local before, more = vim.api.nvim_get_current_buf(), vim.o.more
  local selection = { file .. ":2:2:two" }
  actions.enter(selection, {})
  assert(prompts == 1, "Picker skipped SwapExists")
  assert(vim.api.nvim_get_current_buf() == before and vim.o.more == more, "Quit failed")

  choice = "o"
  actions.enter(selection, {})
  assert(prompts == 2 and vim.bo.readonly and vim.bo.buflisted, "Read-only choice lost")
  assert(vim.api.nvim_buf_get_name(0) == file and vim.fn.line(".") == 2 and vim.fn.col(".") == 2)
  assert(vim.fn.filereadable(swap) == 1 and vim.o.more == more, "Swap or pager changed")
  local target = vim.api.nvim_get_current_buf()
  vim.cmd("normal! " .. vim.keycode("<C-o>"))
  assert(vim.api.nvim_get_current_buf() == before, "Ctrl-o should return to the source in one jump")
  vim.cmd.bwipeout(target)

  choice = "e"
  for _, key in ipairs({ "ctrl-s", "ctrl-v" }) do
    actions[key](selection, {})
    assert(vim.fn.winnr("$") == 2 and vim.bo.buflisted and not vim.bo.readonly, key)
    assert(vim.api.nvim_buf_get_name(0) == file and vim.fn.line(".") == 2, key)
    vim.cmd.bwipeout()
  end
  assert(prompts == 4 and vim.fn.filereadable(swap) == 1, "Expected a choice for each open")
  actions.enter({ file, start }, require("fzf-lua.config").normalize_opts({ copen = false }, "files"))
  assert(prompts == 4 and #vim.fn.getqflist() == 2, "Multi-select must use quickfix")
end

local ok, err = xpcall(run, debug.traceback)
vim.fn.delete(root, "rf")
if not ok then
  print(err)
  vim.cmd.cquit()
end
print("Picker swap test passed")
vim.cmd.qa()
