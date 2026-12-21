local types = { "javascript", "javascriptreact", "typescript", "typescriptreact" }
return {
  {
    dir = vim.fn.stdpath("config") .. "/tsrs.nvim",
    name = "tsrs.nvim",
    main = "tsrs",
    ft = types,
    opts = { ignore = { 80001 } },
  },
  {
    "mason-org/mason.nvim",
    cmd = { "Mason", "MasonInstall", "MasonUninstall", "MasonUpdate", "MasonLog" },
    opts = { PATH = "skip" },
  },
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    config = function() require("config.lsp") end,
  },
}
