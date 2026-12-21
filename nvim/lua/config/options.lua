vim.g.mapleader = " "
vim.g.maplocalleader = ","
vim.g.snacks_animate = false

-- Installed servers and formatters work before opening the package manager.
local bin = vim.fn.stdpath("data") .. "/mason/bin"
if vim.fn.isdirectory(bin) == 1 then vim.env.PATH = bin .. ":" .. vim.env.PATH end

local opt = vim.opt
opt.title = true
opt.termguicolors = true
opt.number = true
opt.cursorline = true
opt.cursorlineopt = "number"
opt.fillchars:append({ eob = " " })
opt.relativenumber = true
opt.signcolumn = "yes"
opt.laststatus = 2
opt.showmode = false
opt.cmdheight = 0
opt.scrolloff = 10
opt.sidescrolloff = 8
opt.wrap = false
opt.linebreak = true
opt.breakindent = true
opt.splitbelow = true
opt.splitright = true
opt.splitkeep = "cursor"
opt.foldmethod = "marker"
opt.foldlevel = 99
opt.ignorecase = true
opt.smartcase = true
opt.inccommand = "split"
opt.expandtab = true
opt.smartindent = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.mouse = ""
opt.spelllang = "en_us"
opt.timeoutlen = 300
opt.updatetime = 200
opt.undofile = true
opt.jumpoptions = "view"
opt.completeopt = "menu,menuone,noselect"
opt.wildmode = "longest:full,full"
opt.wildignore:append({ "*/node_modules/*", "*/.git/*", "*/dist/*", "*/build/*" })
opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp", "folds" }
if not vim.env.SSH_CONNECTION then opt.clipboard = "unnamedplus" end

vim.filetype.add({
  extension = { astro = "astro", fs = "glsl", vs = "glsl" },
  filename = { Podfile = "ruby" },
})
