-- test/background_spec.lua
-- Tests for background tasks: `isBackground` is translated into the
-- `keep` / `show` options of code-runner, so tasks.nvim has a single
-- execution path and never starts a job itself.

local lu = require('luaunit')
local tasks = require('tasks')

------------------------------------------------------------------
-- Fake code-runner
------------------------------------------------------------------
local fake_runner = {
  calls = {},
  stopped = nil,
  next_id = 500,
}

local function with_fake_code_runner(fn)
  local saved = package.loaded['code-runner']
  fake_runner.calls = {}
  fake_runner.stopped = nil
  package.loaded['code-runner'] = {
    open = function(cmd, opts)
      fake_runner.next_id = fake_runner.next_id + 1
      table.insert(fake_runner.calls, { id = fake_runner.next_id, cmd = cmd, opts = opts })
      return fake_runner.next_id
    end,
    stop = function(id)
      fake_runner.stopped = id
    end,
    status = function()
      return ' 1 running, 0 done'
    end,
  }
  local ok, err = pcall(fn)
  package.loaded['code-runner'] = saved
  if not ok then
    error(err)
  end
end

------------------------------------------------------------------
-- TestBackgroundTask: isBackground -> keep + show
------------------------------------------------------------------
TestBackgroundTask = {}

function TestBackgroundTask:test_background_task_keeps_job_and_hides_window()
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo',
      args = { 'bg' },
      isBackground = true,
    })
    lu.assertEquals(#fake_runner.calls, 1)
    local opts = fake_runner.calls[1].opts
    lu.assertEquals(fake_runner.calls[1].cmd, 'echo bg')
    lu.assertTrue(opts.keep, 'a background task must not be stopped by the next task')
    lu.assertFalse(opts.show, 'a background task must not open the runner window')
  end)
end

function TestBackgroundTask:test_foreground_task_has_no_keep_or_show()
  with_fake_code_runner(function()
    tasks.run({ command = 'make build' })
    lu.assertEquals(#fake_runner.calls, 1)
    local opts = fake_runner.calls[1].opts
    lu.assertNil(opts.keep)
    lu.assertNil(opts.show)
  end)
end

function TestBackgroundTask:test_background_task_expands_variables()
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo ${workspaceFolderBasename}',
      isBackground = true,
    })
    lu.assertEquals(#fake_runner.calls, 1)
    lu.assertNil(
      fake_runner.calls[1].cmd:find('${', 1, true),
      'variables should be expanded before handing the task to code-runner'
    )
  end)
end

function TestBackgroundTask:test_background_flag_survives_os_override()
  -- the OS sub-table is merged into the task, so isBackground is kept even
  -- when the override only replaces the command
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo default',
      isBackground = true,
      linux = { command = 'echo linux' },
      osx = { command = 'echo osx' },
      windows = { command = 'echo windows' },
    })
    lu.assertEquals(#fake_runner.calls, 1)
    lu.assertTrue(fake_runner.calls[1].opts.keep)
    lu.assertFalse(fake_runner.calls[1].opts.show)
  end)
end

function TestBackgroundTask:test_background_task_with_problem_matcher()
  with_fake_code_runner(function()
    tasks.run({
      command = 'make',
      description = 'my task',
      isBackground = true,
      problemMatcher = {
        useStdout = true,
        errorformat = '%f:%l:%c %m',
      },
    })
    lu.assertEquals(#fake_runner.calls, 1)
    local opts = fake_runner.calls[1].opts
    lu.assertEquals(type(opts.on_stdout), 'function')
    lu.assertEquals(type(opts.on_stderr), 'function')
    lu.assertEquals(type(opts.on_exit), 'function')
    lu.assertNil(opts.problemMatcher)
    opts.on_stdout({ 'tasks_background.lua:3:1 a problem' })
    opts.on_exit(0, 0)
    local qf = vim.fn.getqflist({ title = 1, items = 1 })
    lu.assertEquals(qf.title, ' task: my task')
    lu.assertEquals(#qf.items, 1)
    lu.assertEquals(qf.items[1].lnum, 3)
    pcall(vim.cmd, 'cclose')
  end)
end

------------------------------------------------------------------
-- TestTasksJobControl: status() / stop() delegate to code-runner
------------------------------------------------------------------
TestTasksJobControl = {}

function TestTasksJobControl:test_status_delegates_to_code_runner()
  with_fake_code_runner(function()
    lu.assertEquals(tasks.status(), ' 1 running, 0 done')
  end)
end

function TestTasksJobControl:test_status_without_code_runner_returns_empty()
  local saved = package.loaded['code-runner']
  package.loaded['code-runner'] = nil
  local ok, status = pcall(tasks.status)
  package.loaded['code-runner'] = saved
  lu.assertTrue(ok, 'status() should not throw without code-runner: ' .. tostring(status))
  lu.assertEquals(status, '')
end

function TestTasksJobControl:test_stop_delegates_to_code_runner()
  with_fake_code_runner(function()
    tasks.stop(42)
    lu.assertEquals(fake_runner.stopped, 42)
    tasks.stop()
    lu.assertNil(fake_runner.stopped)
  end)
end

function TestTasksJobControl:test_stop_without_code_runner_does_not_throw()
  local saved = package.loaded['code-runner']
  package.loaded['code-runner'] = nil
  local ok, err = pcall(tasks.stop)
  package.loaded['code-runner'] = saved
  lu.assertTrue(ok, 'stop() should not throw without code-runner: ' .. tostring(err))
end

------------------------------------------------------------------
-- Run the test suite
------------------------------------------------------------------
-- Note: os.exit(lu.LuaUnit.run()) is intentionally NOT called here.
-- The test runner (test/run.lua) loads all test files and runs them
-- together via runner:runSuite().

