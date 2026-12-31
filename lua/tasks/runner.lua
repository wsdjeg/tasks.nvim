--=============================================================================
-- runner.lua --- convert a task definition into a code-runner runner
-- Copyright (c) 2016-2022 Wang Shidong & Contributors
-- Author: Wang Shidong < wsdjeg@outlook.com >
-- License: GPLv3
--=============================================================================

local M = {}

--- Build the shell command string of a task.
---
--- code-runner runs string runners through the shell, so `command` and `args`
--- are joined with spaces, the same behaviour task execution used to have.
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

--- Convert an (expanded) task definition into the arguments of
--- `code-runner.open(runner, opts)`.
---
--- `runner` is a shell command string, `opts` holds the job options:
---
---   opts.file = false   a task carries its own command line, `${file}` is
---                       already expanded by `expand_task()`, so code-runner
---                       must neither append the current buffer name nor run
---                       the command through `printf()`
---   opts.cwd            from `task.options.cwd`
---   opts.env            from `task.options.env`
---   opts.encoding       from `task.options.encoding`
---
--- `isBackground` and `problemMatcher` are handled by tasks.nvim itself
--- (`tasks.background` and `tasks.problems`) and are not part of the opts
--- handed to code-runner.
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
  local opts = { file = false }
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
  return cmd, opts
end

return M

