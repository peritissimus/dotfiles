-- Supplement tsrs only at explicit diagnostics. A missing parser, an
-- ambiguous edit or an initializer with side effects must leave the code alone.
local M = {}
local functions =
  { function_declaration = true, function_expression = true, arrow_function = true, method_definition = true }
local literal = { number = true, string = true, ["true"] = true, ["false"] = true, null = true }
local function enclosing_async(node)
  while node and not functions[node:type()] do
    if node:type():find("generator") then return end
    node = node:parent()
  end
  if not node or node:field("return_type")[1] then return end
  for child in node:iter_children() do
    if vim.tbl_contains({ "async", "get", "set", "*" }, child:type()) then return end
  end
  if node:type() == "method_definition" then return node:field("name")[1] end
  return node
end

local function unused(node)
  local parent = node:parent()
  if not parent then return end
  local kind = parent:type()
  if kind == "type_alias_declaration" or kind == "interface_declaration" then return parent end
  if kind ~= "variable_declarator" or parent:field("name")[1] ~= node then return end
  local value = parent:field("value")[1]
  if value and not literal[value:type()] then return end
  local decl = parent:parent()
  if decl and decl:type() == "lexical_declaration" and decl:named_child_count() == 1 then return decl end
end

local function offset(buf, pos, encoding)
  local line = vim.api.nvim_buf_get_lines(buf, pos.line, pos.line + 1, false)[1] or ""
  return vim.str_byteindex(line, encoding, pos.character, false)
end

local function position(buf, row, byte, encoding)
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
  return { line = row, character = vim.str_utfindex(line, encoding, byte, false) }
end

local function change(ctx, diagnostic)
  local buf, encoding = ctx.buf, ctx.client.offset_encoding
  local range = diagnostic.range
  local row, col = range.start.line, offset(buf, range.start, encoding)
  local tree = vim.treesitter.get_parser(buf):parse()[1]
  local node = tree:root():named_descendant_for_range(row, col, row, col)
  if not node then return end
  if diagnostic.code == 1308 then
    local fn = enclosing_async(node)
    if not fn or vim.treesitter.get_node_text(fn, buf) == "constructor" then return end
    local r, c = fn:start()
    local pos = position(buf, r, c, encoding)
    return { range = { start = pos, ["end"] = pos }, newText = "async " }
  end
  if diagnostic.code == 7027 then
    local stop = offset(buf, range["end"], encoding)
    while node and not node:type():match("_statement$") do
      node = node:parent()
    end
    if not node then return end
    local first, start, last, finish = node:range()
    if first ~= row or start ~= col or last ~= range["end"].line or finish ~= stop then return end
  else
    node = unused(node)
  end
  if not node or not node:parent() then return end
  if not vim.tbl_contains({ "statement_block", "program" }, node:parent():type()) then return end
  local a, b, c, d = node:range()
  return { range = { start = position(buf, a, b, encoding), ["end"] = position(buf, c, d, encoding) }, newText = "" }
end

local function before(a, b) return a.line < b.line or (a.line == b.line and a.character < b.character) end

local function intersects(edits, range)
  for _, edit in ipairs(edits) do
    if not before(range["end"], edit.range.start) and not before(edit.range["end"], range.start) then return true end
  end
end

local function file_edits(edit, uri)
  if edit.changes then return edit.changes[uri] or {} end
  for _, document in ipairs(edit.documentChanges or {}) do
    if document.textDocument and document.textDocument.uri == uri then return document.edits end
  end
end

function M.extend(ctx, action, diagnostics)
  local codes = ctx.name == "FixAll" and { 1308, 7027 } or { 6133, 6196 }
  local edit = action and action.edit or { changes = {} }
  local edits = file_edits(edit, ctx.doc.uri)
  if not edits then return action end
  for _, item in ipairs(diagnostics) do
    if vim.tbl_contains(codes, item.code) then
      local ok, extra = pcall(change, ctx, item)
      if ok and extra and not intersects(edits, extra.range) then edits[#edits + 1] = extra end
    end
  end
  if edit.changes and #edits > 0 then edit.changes[ctx.doc.uri] = edits end
  return { edit = edit }
end

return M
