local lsp, buf = vim.lsp, vim.lsp.buf
vim.diagnostic.config({
  underline = true,
  severity_sort = true,
  update_in_insert = false,
  virtual_text = false,
  virtual_lines = { current_line = true },
  float = { border = "rounded", source = "if_many" },
  signs = { text = { " ", " ", " ", "󰌵 " } },
})

local preview = {
  border = "rounded",
  max_width = 92,
  close_events = { "CursorMoved", "CursorMovedI", "InsertCharPre", "BufWinLeave" },
}

local function attach(event)
  local b = event.buf
  local client = lsp.get_client_by_id(event.data.client_id)
  if not client then return end
  if client.name == "ruff" and vim.fn.executable("pyright-langserver") == 1 then
    client.server_capabilities.hoverProvider = false
  end
  local function map(key, action, desc, mode)
    vim.keymap.set(mode or "n", key, action, { buffer = b, desc = desc, silent = true })
  end
  local function jump(picker)
    return function() require("fzf-lua")[picker]({ jump1 = true, ignore_current_line = true }) end
  end
  -- Each additional client contributes only the operations it implements.
  local function supports(method) return client:supports_method("textDocument/" .. method, b) end
  if supports("definition") then map("gd", jump("lsp_definitions"), "Goto Definition") end
  if supports("declaration") and client.name ~= "tsrs" then map("gD", buf.declaration, "Goto Declaration") end
  if supports("typeDefinition") then map("gy", jump("lsp_typedefs"), "Goto Type Definition") end
  if supports("implementation") then map("gI", jump("lsp_implementations"), "Goto Implementation") end
  if supports("references") then
    map("gr", function() require("fzf-lua").lsp_references({ jump1 = true }) end, "References")
  end
  if supports("hover") then map("K", function() buf.hover(vim.deepcopy(preview)) end, "Hover") end
  if supports("signatureHelp") then
    local function signature() buf.signature_help(vim.deepcopy(preview)) end
    map("gK", signature, "Signature Help")
    map("<C-k>", signature, "Signature Help", "i")
  end
  if supports("codeAction") then
    map("<leader>ca", buf.code_action, "Code Action", { "n", "x" })
    map(
      "<leader>cA",
      function() buf.code_action({ context = { only = { "source" }, diagnostics = {} } }) end,
      "Source Action"
    )
  end
  if supports("codeLens") then
    map("<leader>cc", lsp.codelens.run, "Run Codelens", { "n", "x" })
    map("<leader>cC", lsp.codelens.refresh, "Refresh Codelens")
  end
  if supports("rename") then map("<leader>cr", buf.rename, "Rename") end
  map("<leader>cR", function()
    if vim.fn.exists(":TsrsRenameFile") == 2 then
      vim.cmd.TsrsRenameFile()
    else
      Snacks.rename.rename_file()
    end
  end, "Rename File")
  for key, delta in pairs({ ["]]"] = 1, ["[["] = -1, ["<M-n>"] = 1, ["<M-p>"] = -1 }) do
    map(key, function() Snacks.words.jump(delta, true) end, delta == 1 and "Next Reference" or "Prev Reference")
  end
  if client.name == "sourcekit" then
    for key, command in pairs({ b = "build", r = "run", t = "test", p = "package" }) do
      map("<leader>c" .. key, "<cmd>!swift " .. command .. "<cr>", "Swift " .. command)
    end
  end
end
vim.api.nvim_create_autocmd("LspAttach", { callback = attach })

lsp.config("eslint", { settings = { workingDirectory = { mode = "auto" }, format = false } })
lsp.config("ruff", {
  init_options = { settings = { logLevel = "warn" } },
  capabilities = { general = { positionEncodings = { "utf-16" } } },
})
lsp.config("pyright", {
  settings = {
    python = { analysis = { typeCheckingMode = "basic", autoSearchPaths = true, useLibraryCodeForTypes = true } },
  },
})
-- Neovim 0.11 health cannot print nested markers. Keep Lua's priority groups intact.
if vim.fn.has("nvim-0.12") == 0 then
  local markers = lsp.config.lua_ls.root_markers
  lsp.config("lua_ls", {
    root_markers = {},
    root_dir = function(bufnr, on_dir) on_dir(vim.fs.root(bufnr, markers)) end,
  })
end
lsp.config("lua_ls", {
  settings = {
    Lua = {
      workspace = { checkThirdParty = false },
      completion = { callSnippet = "Replace" },
      diagnostics = { globals = { "vim", "Snacks" } },
      hint = {
        enable = true,
        arrayIndex = "Enable",
        setType = true,
        paramName = "All",
        paramType = true,
        semicolon = "All",
      },
    },
  },
})
for name, exe in pairs({
  eslint = "vscode-eslint-language-server",
  lua_ls = "lua-language-server",
  pyright = "pyright-langserver",
  ruff = "ruff",
  terraformls = "terraform-ls",
  rust_analyzer = "rust-analyzer",
  sourcekit = "sourcekit-lsp",
  jsonls = "vscode-json-language-server",
  bashls = "bash-language-server",
  astro = "astro-ls",
}) do
  if vim.fn.executable(exe) == 1 then lsp.enable(name) end
end
