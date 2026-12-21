local function motions()
  local modes = { "n", "x", "o" }
  for prefix, direction in pairs({ ["["] = "previous", ["]"] = "next" }) do
    for key, name in pairs({ f = "function", c = "class", a = "parameter" }) do
      for suffix, point in pairs({ [key] = "start", [key:upper()] = "end" }) do
        local method = "goto_" .. direction .. "_" .. point
        vim.keymap.set(
          modes,
          prefix .. suffix,
          function() require("nvim-treesitter-textobjects.move")[method]("@" .. name .. ".outer", "textobjects") end,
          { desc = table.concat({ direction, name, point }, " ") }
        )
      end
    end
  end
  vim.keymap.set(
    modes,
    "<C-space>",
    function() require("flash").treesitter({ actions = { ["<C-space>"] = "next", ["<bs>"] = "prev" } }) end,
    { desc = "Treesitter Incremental Selection" }
  )
end

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    cmd = { "TSInstall", "TSUpdate", "TSUninstall" },
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(e)
          if vim.bo[e.buf].buftype ~= "" or vim.bo[e.buf].filetype == "bigfile" then return end
          local lang = vim.treesitter.language.get_lang(vim.bo[e.buf].filetype)
          if lang then pcall(vim.treesitter.start, e.buf, lang) end
        end,
      })
    end,
  },
  { "nvim-treesitter/nvim-treesitter-textobjects", branch = "main", init = motions, opts = {} },
  {
    "windwp/nvim-ts-autotag",
    ft = { "html", "javascript", "typescript", "javascriptreact", "typescriptreact", "astro", "vue", "svelte" },
    opts = {},
  },
}
