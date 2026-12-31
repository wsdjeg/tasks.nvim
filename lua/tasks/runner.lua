--=============================================================================
-- runner.lua --- convert a task definition into a code-runner runner
-- Copyright (c) 2016-2022 Wang Shidong & Contributors
-- Author: Wang Shidong < wsdjeg@outlook.com >
-- License: GPLv3
--=============================================================================

local M = {}

--- Build the shell command string of a task.
---
--- code-runner runs string runners through the shell, so command and args
--- are joined with spaces, which is the same behaviour as task execution
--- used to have.
---
--- @param task table
--- @return string
local function build_command(task)
  local cmd = task.command or ''
  local args = task.args or {}
  if #args == 0 then
    return cmd
  end
  return cmd .. ' ' .. table.concat(args, ' ')
end

--- Convert an (expanded) task definition into a code-runner runner.
---
--- `code-runner.open(runner, opts)` takes a runner string and job options,
--- so the task is translated into:
---
---   runner: `<command> <args...>` (a shell command string)
---   opts:   `cwd`, `env`, `encoding`, `isBackground`, `problemMatcher`
---
--- The command string is escaped for `%`, because code-runner passes string
--- runners through `printf()` (with the current file name as `%s`) before
--- starting the job.
---
--- @param task table
--- @return string|nil runner
--- @return table opts
function M.to_runner(task)
  if type(task) ~= 'table' then
    return nil, {}
  end
  local cmd = build_command(task)
  if cmd == '' then
    return nil, {}
  end
  cmd = cmd:gsub('%%', '%%%%')
  local opts = {}
  local options = task.options or {}
  if options.cwd then
    opts.cwd = options.cwd
  end
  if options.env then
    opts.env = options.env
  end
  if options.encoding then
    opts.encoding = options.encoding
  end
  if task.isBackground then
    opts.isBackground = task.isBackground
  end
  if task.problemMatcher then
    opts.problemMatcher = task.problemMatcher
  end
  return cmd, opts
end

return M

