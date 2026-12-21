-- Search the current package while the language server shares a workspace.
return function(buf)
  buf = buf or 0
  if vim.bo[buf].buftype ~= "" or vim.api.nvim_buf_get_name(buf) == "" then return vim.fn.getcwd() end
  return vim.fs.root(buf, {
    {
      "tsconfig.json",
      "jsconfig.json",
      "package.json",
      "Cargo.toml",
      "pyproject.toml",
      "go.mod",
      "Package.swift",
      ".git",
    },
  }) or vim.fn.getcwd()
end
