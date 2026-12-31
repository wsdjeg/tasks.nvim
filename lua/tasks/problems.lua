--=============================================================================
-- problems.lua --- problem matcher: task output -> quickfix list
-- Copyright (c) 2016-2022 Wang Shidong & Contributors
-- Author: Wang Shidong < wsdjeg@outlook.com >
-- License: GPLv3
--=============================================================================

local M = {}

--- Normalize a captured severity into a quickfix item type.
---@param value string|nil
---@return string|nil
local function normalize_type(value)
  if type(value) ~= 'string' or value == '' then
    return nil
  end
  local first = value:sub(1, 1):upper()
  if first == 'E' or first == 'W' or first == 'I' or first == 'N' then
    return first
  end
  return nil
end

--- Match one output line with a custom pattern table.
---@param line string
---@param pattern table
---@return table|nil item
local function match_pattern(line, pattern)
  if type(pattern.regexp) ~= 'string' or pattern.regexp == '' then
    return nil
  end
  local rst = vim.fn.matchlist(line, pattern.regexp)
  if #rst == 0 then
    return nil
  end
  -- matchlist() returns { matched, submatch1, submatch2, ... }
  local function group(index)
    local value = rst[index + 1]
    if value == nil or value == '' then
      return nil
    end
    return value
  end
  local filename = group(pattern.file or 1)
  if filename == nil then
    return nil
  end
  local text = group(pattern.message or 4) or line
  local item = {
    filename = vim.trim(filename),
    lnum = tonumber(group(pattern.line or 2)) or 1,
    col = tonumber(group(pattern.column or 3)) or 1,
    text = vim.trim(text),
  }
  if pattern.severity then
    local severity = normalize_type(group(pattern.severity))
    if severity then
      item.type = severity
    end
  end
  return item
end

--- Parse {lines} with an `errorformat` string.
---@param lines string[]
---@param efm string
---@return table[] items
local function parse_errorformat(lines, efm)
  local ok, info = pcall(vim.fn.getqflist, { lines = lines, efm = efm })
  if not ok or type(info) ~= 'table' or type(info.items) ~= 'table' then
    return {}
  end
  local items = {}
  for _, item in ipairs(info.items) do
    -- getqflist() reports the file as a buffer number, not as a name
    local filename = item.filename
    if (filename == nil or filename == '') and type(item.bufnr) == 'number' and item.bufnr > 0 then
      filename = vim.fn.bufname(item.bufnr)
    end
    if type(filename) == 'string' and filename ~= '' then
      local entry = {
        filename = filename,
        lnum = item.lnum or 1,
        col = item.col or 1,
        text = item.text or '',
      }
      if item.type then
        entry.type = item.type
      end
      table.insert(items, entry)
    end
  end
  return items
end

--- Parse {lines} with {matcher} and return quickfix items.
---
--- When `matcher.pattern` is defined it is used, otherwise
--- `matcher.errorformat` is used (falling back to `&errorformat`).
---
---@param lines string[]
---@param matcher table
---@return table[] items
function M.parse(lines, matcher)
  if type(lines) ~= 'table' or type(matcher) ~= 'table' or vim.tbl_isempty(matcher) then
    return {}
  end

  if type(matcher.pattern) == 'table' and not vim.tbl_isempty(matcher.pattern) then
    local items = {}
    for _, line in ipairs(lines) do
      local item = match_pattern(line, matcher.pattern)
      if item then
        table.insert(items, item)
      end
    end
    return items
  end

  local efm = matcher.errorformat
  if type(efm) ~= 'string' or efm == '' then
    efm = vim.o.errorformat
  end
  return parse_errorformat(lines, efm)
end

--- Replace the quickfix list with {items} and open the quickfix window.
---@param items table[]
---@param title? string
---@return boolean opened
function M.apply(items, title)
  if type(items) ~= 'table' or #items == 0 then
    return false
  end
  vim.fn.setqflist({}, 'r', { title = title or ' task output', items = items })
  pcall(vim.cmd, 'copen')
  return true
end

--- Create a collector that buffers the output of a job and fills the quickfix
--- list when `finish()` is called.
---
--- `matcher.useStdout` selects which stream is parsed; stderr is the default.
---@param matcher table
---@param title? string quickfix list title
---@return table collector
function M.collector(matcher, title)
  local stdout = {}
  local stderr = {}

  local function append(target, lines)
    if type(lines) ~= 'table' then
      return
    end
    for _, line in ipairs(lines) do
      table.insert(target, line)
    end
  end

  local collector = {}

  ---@param lines string[]
  function collector.on_stdout(lines)
    append(stdout, lines)
  end

  ---@param lines string[]
  function collector.on_stderr(lines)
    append(stderr, lines)
  end

  --- Parse the buffered output and fill the quickfix list.
  ---@return table[] items
  function collector.finish()
    local lines = stderr
    if type(matcher) == 'table' and matcher.useStdout then
      lines = stdout
    end
    local items = M.parse(lines, matcher)
    M.apply(items, title)
    return items
  end

  return collector
end

--- Build code-runner callbacks that fill the quickfix list when the job exits.
---@param matcher table
---@param title? string quickfix list title
---@return fun(lines: string[]) on_stdout
---@return fun(lines: string[]) on_stderr
---@return fun(code?: integer, signal?: integer) on_exit
function M.callbacks(matcher, title)
  local collector = M.collector(matcher, title)
  return collector.on_stdout, collector.on_stderr, function()
    collector.finish()
  end
end

return M

