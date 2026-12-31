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
---   opts.keep           `true` for `isBackground` tasks: the job survives the
---                       next `code-runner.open()` instead of being stopped
---   opts.show           `false` for `isBackground` tasks: no runner window is
---                       opened for them
---
--- `isBackground` is the task-level spelling of code-runner's `keep` + `show`
--- pair. `problemMatcher` is not part of the opts either: `tasks.run()` passes
--- it as `on_stdout` / `on_stderr` / `on_exit` callbacks (see
--- `tasks.problems.callbacks()`).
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
  if task.isBackground then
    -- a background task keeps running while other tasks are launched, and it
    -- does not need a window to show anything in
    opts.keep = true
    opts.show = false
  end
  return cmd, opts
end

return M

