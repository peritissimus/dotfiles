local function formatters()
  local formats = {
    lua = { "stylua" },
    fish = { "fish_indent" },
    python = { "ruff_fix", "ruff_format" },
    rust = { "rustfmt" },
    swift = { "swiftformat" },
  }
  for _, ft in ipairs({
    "javascript",
    "javascriptreact",
    "typescript",
    "typescriptreact",
    "css",
    "html",
    "astro",
    "json",
    "jsonc",
    "markdown",
    "yaml",
    "graphql",
    "handlebars",
    "less",
    "scss",
    "vue",
    "markdown.mdx",
  }) do
    formats[ft] = { "prettierd", "prettier", stop_after_first = true }
  end
  return formats
end

return {
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    keys = {
      { "<leader>cf", function() require("conform").format() end, mode = { "n", "x" }, desc = "Format" },
      {
        "<leader>cF",
        function() require("conform").format({ formatters = { "injected" } }) end,
        mode = { "n", "v" },
        desc = "Format Injected Langs",
      },
    },
    opts = function()
      -- Don't let a different project's .prettierignore disable formatting.
      local config_dir = require("conform.formatters.prettierd").cwd
      local function cwd(self, ctx)
        return config_dir(self, ctx)
          or vim.fs.root(ctx.dirname, { ".prettierignore", ".git", "package.json" })
          or ctx.dirname
      end
      return {
        formatters_by_ft = formatters(),
        formatters = {
          prettierd = { cwd = cwd },
          prettier = { cwd = cwd },
          injected = { options = { ignore_errors = true } },
        },
        default_format_opts = { timeout_ms = 3000, lsp_format = "fallback" },
        format_on_save = function(buf)
          if vim.b[buf].autoformat == false or (vim.b[buf].autoformat == nil and vim.g.autoformat == false) then
            return
          end
          return { timeout_ms = 3000, lsp_format = "fallback" }
        end,
      }
    end,
  },
}
