vim.loader.enable()
require("config.options")

-- Plugin management only. All editor defaults and mappings live here.
local path = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(path) then
  local output = vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "--branch=stable",
    "https://github.com/folke/lazy.nvim.git",
    path,
  })
  if vim.v.shell_error ~= 0 then error("Could not install lazy.nvim\n" .. output) end
end
vim.opt.rtp:prepend(path)
require("lazy").setup({
  spec = { { import = "plugins" } },
  defaults = { lazy = true },
  change_detection = { enabled = false },
  performance = { rtp = { disabled_plugins = { "gzip", "tarPlugin", "zipPlugin", "tutor", "tohtml" } } },
})

require("config.autocmds")
require("config.keymaps")
require("config.pickers")
require("config.toggles")
_G.dd = vim.print
