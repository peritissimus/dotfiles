local M = {}
M.filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" }

local actions = {
  GoToSourceDefinition = { "gD", "Go to Source Definition" },
  FileReferences = { "gR", "Find File References" },
  OrganizeImports = { "<leader>co", "Organize Imports" },
  AddMissingImports = { "<leader>cM", "Add Missing Imports" },
  RemoveUnusedImports = { "<leader>cu", "Remove Unused Imports" },
  FixAll = { "<leader>cD", "Fix All" },
  SortImports = {},
  RemoveUnused = {},
  RenameFile = {},
}

-- Library tsconfigs belong to the same server when there is a workspace lockfile.
function M.root(buf)
  local filename = vim.api.nvim_buf_get_name(buf)
  if filename == "" then return vim.fn.getcwd() end
  return vim.fs.root(buf, {
    { "pnpm-lock.yaml", "yarn.lock", "package-lock.json", "bun.lock", "bun.lockb", "nx.json", ".git" },
    { "package.json", "tsconfig.json", "jsconfig.json" },
  }) or vim.fs.dirname(filename)
end

function M.executable(root)
  local local_bin = vim.fs.joinpath(root, "node_modules", ".bin", "tsrs")
  if vim.fn.executable(local_bin) == 1 then return local_bin end
  return vim.fn.exepath("tsrs")
end

local function attach(client, buf, keys)
  local root_config = require("tsrs.root_config")
  local project = root_config.attach(client, buf)
  local commands = {}
  local function command(name, callback, opts)
    vim.api.nvim_buf_create_user_command(buf, name, callback, opts or {})
    commands[#commands + 1] = name
  end
  command("TsrsInfo", function()
    local info = { client.config.tsrs_binary, client.root_dir }
    if project and project.open then table.insert(info, "Using tsconfig.base.json in memory") end
    vim.notify(table.concat(info, "\n"), vim.log.levels.INFO, { title = "tsrs" })
  end)
  for name, binding in pairs(actions) do
    local function run(cmd)
      if cmd.args ~= "" and cmd.args ~= "sync" then return vim.notify("Expected sync", vim.log.levels.ERROR) end
      require("tsrs.actions").run(client, buf, name, cmd.args == "sync")
    end
    local opts = { nargs = "?", complete = function() return { "sync" } end, desc = binding[2] or name }
    command("Tsrs" .. name, run, opts)
    command("TSTools" .. name, run, opts)
    if keys and binding[1] then
      vim.keymap.set("n", binding[1], "<cmd>Tsrs" .. name .. "<cr>", { buffer = buf, desc = binding[2], silent = true })
    end
  end
  vim.api.nvim_create_autocmd("LspDetach", {
    buffer = buf,
    callback = function(event)
      if event.data.client_id ~= client.id then return end
      -- Neovim 0.11 leaves pull diagnostics behind when ESLint stays attached.
      vim.diagnostic.reset(vim.lsp.diagnostic.get_namespace(client.id, true), buf)
      if project then root_config.detach(client, buf) end
      for _, cmd in ipairs(commands) do
        pcall(vim.api.nvim_buf_del_user_command, buf, cmd)
      end
      if keys then
        for _, binding in pairs(actions) do
          if binding[1] then pcall(vim.keymap.del, "n", binding[1], { buffer = buf }) end
        end
      end
      return true
    end,
  })
end

function M.setup(opts)
  opts = opts or {}
  vim.lsp.config("tsrs", {
    filetypes = M.filetypes,
    -- ESLint also edits these buffers and uses UTF-16 positions.
    capabilities = { general = { positionEncodings = { "utf-16" } } },
    root_dir = function(buf, on_dir)
      local root = M.root(buf)
      if M.executable(root) == "" then
        vim.notify_once("tsrs is missing. Install tsrs in your workspace or on PATH.", vim.log.levels.ERROR)
        return
      end
      on_dir(root)
    end,
    cmd = function(dispatchers, config)
      config.tsrs_binary = M.executable(config.root_dir)
      local cmd = { config.tsrs_binary, "--lsp", "-stdio" }
      return vim.lsp.rpc.start(cmd, dispatchers, { cwd = config.root_dir })
    end,
    handlers = {
      ["textDocument/diagnostic"] = function(err, report, ctx)
        if report and report.items and opts.ignore then
          report.items = vim.tbl_filter(
            function(item) return not vim.tbl_contains(opts.ignore, item.code) end,
            report.items
          )
        end
        return vim.lsp.diagnostic.on_diagnostic(err, report, ctx)
      end,
    },
    on_attach = function(client, buf) attach(client, buf, opts.keys ~= false) end,
  })
  vim.lsp.enable("tsrs")
end

return M
