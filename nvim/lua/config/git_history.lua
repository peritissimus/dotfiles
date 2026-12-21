-- Stream results in one Git process. Snacks' default finder makes a separate
-- --follow pass before showing the first commit, even for ordinary file logs.
local function command(file, row, follow)
  local args = {
    "-c",
    "core.quotepath=false",
    "--literal-pathspecs",
    "log",
    "--abbrev=8",
    "--format=%h%x09%cs%x09%an%x09%s",
    "--no-color",
    "--no-show-signature",
  }
  if row then
    -- -L follows line moves but only supports patch output or no paths at all.
    return vim.list_extend(args, { "--no-ext-diff", "--dst-prefix=b/", "-L", row .. ",+1:" .. file })
  end
  if follow then return vim.list_extend(args, { "--follow", "--name-only", "-z", "--", file }) end
  return vim.list_extend(args, { "--no-patch", "--", file })
end

local function historical_path(text, row)
  if not row then return text:match("^\n(.+)$") end
  local path = text:match("^%+%+%+ (.-)\t?$")
  -- Git still quotes tabs, backslashes and double quotes with quotepath off.
  if path and path:sub(1, 1) == '"' then
    local ok, decoded = pcall(vim.json.decode, path)
    if not ok then return end
    path = decoded
  end
  return path and path:match("^b/(.+)$")
end

local function parse(cwd, file, row, follow)
  local pending
  return function(item)
    local commit, date, author, msg = item.text:match("^(%x+)\t([^\t]+)\t([^\t]*)\t(.*)$")
    if commit then
      item.commit, item.date, item.author, item.msg = commit, date, author, msg
      item.cwd, item.file = cwd, file
      if not row and not follow then return item end
      pending = item
    elseif pending then
      -- Preview the path as it was at this commit, including before a rename.
      local path = historical_path(item.text, row)
      if path then
        local entry = pending
        pending = nil
        entry.file = vim.fs.joinpath(cwd, path)
        return entry
      end
    end
    return false
  end
end

local function find(opts, ctx)
  local file = vim.fs.normalize(vim.api.nvim_buf_get_name(ctx.filter.current_buf))
  local cwd = file ~= "" and Snacks.git.get_root(vim.fs.dirname(file))
  if not cwd then
    Snacks.notify.warn("Open a file in a Git repository to view its history")
    return {}
  end
  local row = opts.current_line and vim.api.nvim_win_get_cursor(ctx.filter.current_win)[1]
  return require("snacks.picker.source.proc").proc(
    ctx:opts({
      cwd = cwd,
      cmd = "git",
      args = command(file, row, opts.follow),
      sep = not row and opts.follow and "\0" or "\n",
      transform = parse(cwd, file, row, opts.follow),
    }),
    ctx
  )
end

local function preview(ctx)
  local item = ctx.item
  local cmd =
    { "git", "--no-pager", "--literal-pathspecs", "show", "--no-ext-diff", "--no-show-signature", "--no-color" }
  if vim.o.lines < 36 then vim.list_extend(cmd, { "--format=%an  ·  %cs  ·  %s", "--unified=1" }) end
  -- With only the new path, a move otherwise looks like an added file.
  if item.file then
    vim.list_extend(cmd, { "--follow", item.commit, "--", item.file })
  else
    cmd[#cmd + 1] = item.commit
  end
  Snacks.picker.preview.cmd(cmd, ctx, { ft = "git" })
end

return function(kind, follow)
  local opts = { follow = follow, preview = preview }
  if kind ~= "git_log" then opts.finder = find end
  if vim.o.lines < 36 then opts.previewers = { diff = { style = "syntax" } } end
  if vim.o.columns < 120 then
    -- Keep the patch visible below the commit list on short panes.
    opts.layout = {
      preset = "vertical",
      layout = { width = 0.94, min_width = 1, height = 0.95, min_height = 1 },
      config = function(layout) layout.layout[3].height = 0.62 end,
    }
  else
    opts.layout = { preset = "default", layout = { width = 0.92, height = 0.8 } }
  end
  Snacks.picker[kind](opts)
end
