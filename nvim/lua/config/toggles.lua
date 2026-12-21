local function bind(key, action, desc) vim.keymap.set("n", "<leader>" .. key, action, { desc = desc, silent = true }) end
local toggle = Snacks.toggle
for key, name in pairs({
  uT = "treesitter",
  ul = "line_number",
  uh = "inlay_hints",
  ud = "diagnostics",
  ug = "indent",
  uD = "dim",
  uS = "scroll",
  uz = "zen",
  uZ = "zoom",
  ua = "animate",
  dpp = "profiler",
  dph = "profiler_highlights",
}) do
  toggle[name]():map("<leader>" .. key)
end
for key, option in pairs({ uL = "relativenumber", us = "spell", uw = "wrap" }) do
  toggle.option(option):map("<leader>" .. key)
end
toggle.option("background", { off = "light", on = "dark", name = "Dark Background" }):map("<leader>ub")
toggle.option("conceallevel", { off = 0, on = 2, name = "Conceal Level" }):map("<leader>uc")
toggle.option("showtabline", { off = 0, on = 2, name = "Tabline" }):map("<leader>uA")
toggle
  .new({
    name = "Auto Format (Global)",
    get = function() return vim.g.autoformat ~= false end,
    set = function(value)
      vim.g.autoformat, vim.b.autoformat = value, nil
    end,
  })
  :map("<leader>uf")
toggle
  .new({
    name = "Auto Format (Buffer)",
    get = function()
      if vim.b.autoformat ~= nil then return vim.b.autoformat end
      return vim.g.autoformat ~= false
    end,
    set = function(value) vim.b.autoformat = value end,
  })
  :map("<leader>uF")
toggle
  .new({
    name = "Mini Pairs",
    get = function() return not vim.g.minipairs_disable end,
    set = function(value) vim.g.minipairs_disable = not value end,
  })
  :map("<leader>up")
bind("uG", function() require("gitsigns").toggle_signs() end, "Toggle Git Signs")
bind("dps", function() Snacks.profiler.scratch() end, "Profiler Scratch Buffer")
bind("ui", "<cmd>Inspect<cr>", "Inspect Pos")
bind("uI", "<cmd>InspectTree<cr>", "Inspect Tree")
bind("ur", "<cmd>nohlsearch | diffupdate | redraw!<cr>", "Redraw / Clear Search / Diff Update")
bind("un", function() Snacks.notifier.hide() end, "Dismiss All Notifications")
bind("n", function() Snacks.notifier.show_history() end, "Notification History")
bind("sn", function() require("which-key").show({ keys = "<leader>sn" }) end, "Notifications")
bind("sna", "<cmd>messages<cr>", "All Messages")
bind("snh", function() Snacks.notifier.show_history() end, "Notification History")
bind("snd", function() Snacks.notifier.hide() end, "Dismiss All")
bind("snl", "<cmd>1messages<cr>", "Last Message")
bind("snt", function() Snacks.picker.notifications() end, "Find Notification")
bind(".", function() Snacks.scratch() end, "Toggle Scratch Buffer")
bind("S", function() Snacks.scratch.select() end, "Select Scratch Buffer")
