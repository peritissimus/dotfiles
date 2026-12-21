local function with_args(config)
  local copy = vim.deepcopy(config)
  local args = type(config.args) == "function" and config.args() or config.args
  copy.args = function()
    local input = vim.fn.input("Run with args: ", type(args) == "table" and table.concat(args, " ") or args or "")
    return config.type == "java" and input or require("dap.utils").splitstr(input)
  end
  return copy
end

local function sessions()
  if not require("dap").session() then return vim.notify("No active debug session") end
  local widgets = require("dap.ui.widgets")
  widgets.centered_float(widgets.sessions)
  local width = math.min(68, vim.o.columns - 4)
  local height = math.min(vim.api.nvim_buf_line_count(0), math.floor(vim.o.lines * 0.6))
  vim.api.nvim_win_set_config(0, {
    relative = "editor",
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2) - 1,
    row = math.floor((vim.o.lines - height) / 2) - 1,
    border = "rounded",
    title = " Debug sessions ",
  })
  -- Keep Enter on the focused child instead of switching to its launcher.
  vim.fn.search("^→ ", "cw")
end

local function keys()
  local binds = {
    { "<leader>da", function() require("dap").continue({ before = with_args }) end, desc = "Run with Args" },
    {
      "<leader>dB",
      function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end,
      desc = "Breakpoint Condition",
    },
    { "<leader>dr", function() require("dap").repl.toggle() end, desc = "Toggle REPL" },
    { "<leader>dw", function() require("dap.ui.widgets").hover() end, desc = "Widgets" },
    { "<leader>ds", sessions, desc = "Debug Sessions" },
    { "<leader>du", function() require("dapui").toggle() end, desc = "DAP UI" },
    { "<leader>de", function() require("dapui").eval() end, mode = { "n", "v" }, desc = "Eval" },
  }
  for key, method in pairs({
    b = "toggle_breakpoint",
    c = "continue",
    C = "run_to_cursor",
    g = "goto_",
    i = "step_into",
    j = "down",
    k = "up",
    l = "run_last",
    o = "step_out",
    O = "step_over",
    P = "pause",
    t = "terminate",
  }) do
    binds[#binds + 1] = { "<leader>d" .. key, function() require("dap")[method]() end, desc = method:gsub("_", " ") }
  end
  return binds
end

local function setup()
  local dap = require("dap")
  local ui = require("dapui")
  ui.setup()
  dap.listeners.after.event_initialized.ui = function() ui.open() end
  dap.listeners.before.event_terminated.ui = function() ui.close() end
  dap.listeners.before.event_exited.ui = function() ui.close() end
  dap.adapters["pwa-node"] = {
    type = "server",
    host = "127.0.0.1",
    port = "${port}",
    executable = { command = "js-debug-adapter", args = { "${port}" } },
  }
  dap.adapters.python = { type = "executable", command = "debugpy-adapter" }
  dap.adapters.delve = {
    type = "server",
    port = "${port}",
    executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } },
  }
  dap.adapters.codelldb = {
    type = "server",
    port = "${port}",
    executable = { command = "codelldb", args = { "--port", "${port}" } },
  }
  dap.adapters.bashdb = { type = "executable", command = "bash-debug-adapter" }
  dap.configurations.python = {
    {
      type = "python",
      request = "launch",
      name = "Launch file",
      program = "${file}",
      pythonPath = function()
        return vim.env.VIRTUAL_ENV and vim.env.VIRTUAL_ENV .. "/bin/python" or vim.fn.exepath("python3")
      end,
    },
  }
  for _, ft in ipairs({ "typescript", "javascript", "typescriptreact", "javascriptreact" }) do
    dap.configurations[ft] = {
      { type = "pwa-node", request = "launch", name = "Launch file", program = "${file}", cwd = "${workspaceFolder}" },
      {
        type = "pwa-node",
        request = "attach",
        name = "Attach",
        processId = require("dap.utils").pick_process,
        cwd = "${workspaceFolder}",
      },
    }
  end
  dap.configurations.go = {
    { type = "delve", request = "launch", name = "Debug", program = "${file}" },
    { type = "delve", request = "launch", name = "Debug test", mode = "test", program = "${file}" },
    {
      type = "delve",
      request = "launch",
      name = "Debug module test",
      mode = "test",
      program = "./${relativeFileDirname}",
    },
  }
  for _, ft in ipairs({ "c", "cpp", "rust" }) do
    dap.configurations[ft] = {
      {
        type = "codelldb",
        request = "launch",
        name = "Launch",
        cwd = "${workspaceFolder}",
        program = function()
          return vim.fn.input(
            "Path to executable: ",
            vim.fn.getcwd() .. (ft == "rust" and "/target/debug/" or "/"),
            "file"
          )
        end,
      },
    }
  end
  local vscode = require("dap.ext.vscode")
  vscode.json_decode = function(str) return vim.json.decode(require("plenary.json").json_strip_comments(str)) end
end

return {
  {
    "mfussenegger/nvim-dap",
    keys = keys,
    cmd = { "DapContinue", "DapToggleBreakpoint", "DapTerminate", "DapNew" },
    dependencies = { "nvim-lua/plenary.nvim", { "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } } },
    config = setup,
  },
}
