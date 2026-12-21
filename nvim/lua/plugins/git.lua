local function attach(buf)
  local git = require("gitsigns")
  local function map(key, action, desc, mode)
    vim.keymap.set(mode or "n", key, action, { buffer = buf, silent = true, desc = desc })
  end

  for prefix, direction in pairs({ ["["] = "prev", ["]"] = "next" }) do
    map(prefix .. "h", function()
      if vim.wo.diff then return vim.cmd.normal({ prefix .. "c", bang = true }) end
      git.nav_hunk(direction)
    end, direction == "prev" and "Prev Hunk" or "Next Hunk")
  end
  map("[H", function() git.nav_hunk("first") end, "First Hunk")
  map("]H", function() git.nav_hunk("last") end, "Last Hunk")
  map("ih", ":<C-u>Gitsigns select_hunk<cr>", "Select Hunk", { "o", "x" })
  map("<leader>ghs", ":Gitsigns stage_hunk<cr>", "Stage Hunk", { "n", "x" })
  map("<leader>ghr", ":Gitsigns reset_hunk<cr>", "Reset Hunk", { "n", "x" })
  map("<leader>ghS", git.stage_buffer, "Stage Buffer")
  map("<leader>ghR", git.reset_buffer, "Reset Buffer")
  map("<leader>ghu", git.undo_stage_hunk, "Undo Stage Hunk")
  map("<leader>ghp", git.preview_hunk_inline, "Preview Hunk Inline")
  map("<leader>ghb", function() git.blame_line({ full = true }) end, "Blame Line")
  map("<leader>ghB", function() git.blame() end, "Blame Buffer")
  map("<leader>ghd", git.diffthis, "Diff This")
  -- A tilde in the revision URI can stop :diffsplit from opening the buffer.
  map("<leader>ghD", function() git.diffthis("HEAD^") end, "Diff Against Previous Revision")
end

local signs = {
  add = { text = "▎" },
  change = { text = "▎" },
  changedelete = { text = "▎" },
  delete = { text = "" },
  topdelete = { text = "" },
}
return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPost", "BufNewFile" },
    opts = {
      on_attach = attach,
      signs = signs,
      signs_staged = vim.deepcopy(signs),
      preview_config = { border = "rounded", row = 1, col = 0 },
    },
  },
}
