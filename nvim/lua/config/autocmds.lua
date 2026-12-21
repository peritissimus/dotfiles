local autocmd = vim.api.nvim_create_autocmd
autocmd("InsertLeave", { command = "set nopaste" })
autocmd("TextYankPost", { callback = function() vim.highlight.on_yank({ timeout = 150 }) end })
autocmd("VimResized", { callback = function() vim.cmd("wincmd =") end })
-- Neovim retains the old scroll position after a centered dashboard shrinks.
autocmd("User", {
  pattern = "SnacksDashboardUpdatePost",
  callback = function()
    if vim.bo.filetype == "snacks_dashboard" then vim.fn.winrestview({ topline = 1 }) end
  end,
})
autocmd("BufReadPost", {
  callback = function(event)
    local buf = event.buf
    if vim.bo[buf].buftype ~= "" or vim.bo[buf].filetype == "gitcommit" then return end
    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    if mark[1] > 1 and mark[1] <= vim.api.nvim_buf_line_count(buf) then vim.api.nvim_win_set_cursor(0, mark) end
  end,
})
autocmd("BufWritePre", {
  callback = function(e)
    if vim.bo[e.buf].buftype ~= "" or e.match:find("://", 1, true) then return end
    local dir = vim.fs.dirname(e.match)
    if dir and vim.fn.isdirectory(dir) == 0 then vim.fn.mkdir(dir, "p") end
  end,
})
autocmd("FileType", {
  pattern = { "json", "jsonc", "markdown" },
  callback = function(e)
    if vim.bo[e.buf].buftype == "" then vim.opt_local.conceallevel = 0 end
  end,
})
autocmd("FileType", {
  pattern = { "text", "markdown", "norg", "gitcommit" },
  callback = function(e)
    if vim.bo[e.buf].buftype ~= "" then return end
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})
autocmd("FileType", {
  pattern = "checkhealth",
  command = "setlocal nonumber norelativenumber signcolumn=no",
})
autocmd("BufWinEnter", {
  pattern = "gitsigns://*",
  callback = function(e)
    local rev, path = e.match:match("^gitsigns://.+//(:?[^:]+):(.+)$")
    local commit = e.match:match("//(%x+)$")
    if commit then
      vim.b[e.buf].git_revision = "Commit  ·  " .. commit:sub(1, 8)
    elseif path then
      if rev:match("^%x+$") then rev = rev:sub(1, 8) end
      vim.b[e.buf].git_revision = (rev == ":0" and "Index" or rev) .. "  ·  " .. vim.fn.fnamemodify(path, ":t")
    else
      return
    end
    vim.keymap.set("n", "q", function()
      -- Gitsigns can edit the index. Its temporary buffer is wiped on close.
      if vim.bo.modified then return vim.notify("Save or undo the index edits first", vim.log.levels.WARN) end
      vim.cmd.close()
    end, { buffer = e.buf, desc = "Close Git Revision" })
  end,
})
autocmd("FileType", {
  pattern = { "help", "checkhealth", "gitsigns-blame", "qf", "lspinfo", "man", "notify" },
  callback = function(e) vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = e.buf, silent = true }) end,
})
