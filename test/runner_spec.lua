-- test/runner_spec.lua
-- Tests for tasks.runner: converting a task definition into a code-runner
-- runner string + job options, and tasks.run() handing it to
-- code-runner.open(runner, opts)

local lu = require('luaunit')
local tasks = require('tasks')
local runner = require('tasks.runner')

------------------------------------------------------------------
-- TestToRunnerCommand: building the shell command string
------------------------------------------------------------------
TestToRunnerCommand = {}

function TestToRunnerCommand:test_command_only()
  local cmd, opts = runner.to_runner({ command = 'make build' })
  lu.assertEquals(cmd, 'make build')
  -- file = false: code-runner must not append the current buffer name and
  -- must not run the command through printf()
  lu.assertEquals(opts.file, false)
end

function TestToRunnerCommand:test_command_with_args()
  local cmd = runner.to_runner({
    command = 'echo',
    args = { 'hello', 'world' },
  })
  lu.assertEquals(cmd, 'echo hello world')
end

function TestToRunnerCommand:test_command_with_empty_args()
  local cmd = runner.to_runner({
    command = 'make build',
    args = {},
  })
  lu.assertEquals(cmd, 'make build')
end

function TestToRunnerCommand:test_empty_task_returns_nil()
  local cmd, opts = runner.to_runner({})
  lu.assertNil(cmd)
  lu.assertEquals(opts, {})
end

function TestToRunnerCommand:test_no_command_returns_nil()
  local cmd = runner.to_runner({ description = 'no command here' })
  lu.assertNil(cmd)
end

function TestToRunnerCommand:test_non_table_returns_nil()
  local cmd = runner.to_runner('not a table')
  lu.assertNil(cmd)
  local cmd2 = runner.to_runner(nil)
  lu.assertNil(cmd2)
end

function TestToRunnerCommand:test_percent_is_not_escaped()
  -- code-runner only runs string runners through printf() when a file is
  -- passed; with file = false the command is used verbatim
  local cmd, opts = runner.to_runner({ command = 'date +%Y-%m-%d' })
  lu.assertEquals(cmd, 'date +%Y-%m-%d')
  lu.assertEquals(opts.file, false)
end

function TestToRunnerCommand:test_expanded_file_variable_kept()
  -- ${file} is expanded by expand_task() before to_runner(), so the path is
  -- part of the command string and code-runner must not add its own
  local cmd = runner.to_runner({
    command = 'nvim -l',
    args = { '/tmp/script.lua' },
  })
  lu.assertEquals(cmd, 'nvim -l /tmp/script.lua')
end

------------------------------------------------------------------
-- TestToRunnerOptions: passing task options as code-runner opts
------------------------------------------------------------------
TestToRunnerOptions = {}

function TestToRunnerOptions:test_cwd()
  local _, opts = runner.to_runner({
    command = 'make',
    options = { cwd = '/tmp/project' },
  })
  lu.assertEquals(opts.cwd, '/tmp/project')
end

function TestToRunnerOptions:test_env()
  local _, opts = runner.to_runner({
    command = 'make',
    options = { env = { NODE_ENV = 'test' } },
  })
  lu.assertEquals(opts.env.NODE_ENV, 'test')
end

function TestToRunnerOptions:test_encoding()
  local _, opts = runner.to_runner({
    command = 'make',
    options = { encoding = 'gbk' },
  })
  lu.assertEquals(opts.encoding, 'gbk')
end

function TestToRunnerOptions:test_no_options_gives_no_extra_opts()
  local _, opts = runner.to_runner({ command = 'make' })
  lu.assertNil(opts.cwd)
  lu.assertNil(opts.env)
  lu.assertNil(opts.encoding)
  lu.assertEquals(opts.file, false)
end

function TestToRunnerOptions:test_foreground_task_has_no_keep_or_show()
  -- code-runner defaults: keep = false (stopped by the next open()),
  -- show = true (runner window is opened)
  local _, opts = runner.to_runner({ command = 'make' })
  lu.assertNil(opts.keep)
  lu.assertNil(opts.show)
end

function TestToRunnerOptions:test_background_task_sets_keep_and_show_false()
  local _, opts = runner.to_runner({
    command = 'npm run watch',
    isBackground = true,
  })
  lu.assertTrue(opts.keep, 'background tasks must survive the next open()')
  lu.assertFalse(opts.show, 'background tasks must not open a runner window')
end

function TestToRunnerOptions:test_is_background_not_forwarded_raw()
  -- the task-level spelling is not a code-runner option, only keep/show are
  local _, opts = runner.to_runner({
    command = 'make',
    isBackground = true,
  })
  lu.assertNil(opts.isBackground)
end

function TestToRunnerOptions:test_problem_matcher_not_in_opts()
  -- problemMatcher is passed as the on_stdout / on_stderr / on_exit callbacks
  -- of code-runner.open(), never as an option of its own
  local _, opts = runner.to_runner({
    command = 'make',
    problemMatcher = { errorformat = '%f:%l:%m' },
  })
  lu.assertNil(opts.problemMatcher)
  lu.assertNil(opts.on_stdout)
  lu.assertNil(opts.on_stderr)
  lu.assertNil(opts.on_exit)
end

------------------------------------------------------------------
-- TestTasksRun: tasks.run() converts and calls code-runner.open()
------------------------------------------------------------------
TestTasksRun = {}

local fake_runner = { calls = {} }

local function with_fake_code_runner(fn)
  local saved = package.loaded['code-runner']
  fake_runner.calls = {}
  package.loaded['code-runner'] = {
    open = function(cmd, opts)
      table.insert(fake_runner.calls, { cmd = cmd, opts = opts })
      return #fake_runner.calls
    end,
  }
  local ok, err = pcall(fn)
  package.loaded['code-runner'] = saved
  if not ok then
    error(err)
  end
end

function TestTasksRun:test_run_calls_open()
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo',
      args = { 'hi' },
    })
  end)
  lu.assertEquals(#fake_runner.calls, 1)
  lu.assertEquals(fake_runner.calls[1].cmd, 'echo hi')
  lu.assertEquals(fake_runner.calls[1].opts.file, false)
end

function TestTasksRun:test_run_expands_variables_before_open()
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo ${workspaceFolderBasename}',
    })
  end)
  lu.assertEquals(#fake_runner.calls, 1)
  lu.assertNil(fake_runner.calls[1].cmd:find('${', 1, true), 'variables should be expanded')
end

function TestTasksRun:test_run_passes_options()
  with_fake_code_runner(function()
    tasks.run({
      command = 'make test',
      options = { cwd = '/tmp' },
    })
  end)
  lu.assertEquals(#fake_runner.calls, 1)
  lu.assertEquals(fake_runner.calls[1].opts.cwd, '/tmp')
end

function TestTasksRun:test_run_ignores_empty_task()
  with_fake_code_runner(function()
    tasks.run({})
    tasks.run(nil)
  end)
  lu.assertEquals(#fake_runner.calls, 0)
end

function TestTasksRun:test_run_without_code_runner_does_not_throw()
  local saved = package.loaded['code-runner']
  package.loaded['code-runner'] = nil
  local ok, err = pcall(function()
    tasks.run({ command = 'echo hi' })
  end)
  package.loaded['code-runner'] = saved
  lu.assertTrue(ok, 'run() should not throw when code-runner is missing: ' .. tostring(err))
end

function TestTasksRun:test_run_without_problem_matcher_has_no_callbacks()
  with_fake_code_runner(function()
    tasks.run({ command = 'make test' })
  end)
  lu.assertEquals(#fake_runner.calls, 1)
  lu.assertNil(fake_runner.calls[1].opts.on_stdout)
  lu.assertNil(fake_runner.calls[1].opts.on_stderr)
  lu.assertNil(fake_runner.calls[1].opts.on_exit)
end

function TestTasksRun:test_run_with_problem_matcher_passes_callbacks()
  with_fake_code_runner(function()
    tasks.run({
      command = 'make test',
      problemMatcher = { useStdout = true, errorformat = '%f:%l:%c %m' },
    })
  end)
  lu.assertEquals(#fake_runner.calls, 1)
  local opts = fake_runner.calls[1].opts
  lu.assertEquals(type(opts.on_stdout), 'function')
  lu.assertEquals(type(opts.on_stderr), 'function')
  lu.assertEquals(type(opts.on_exit), 'function')
  lu.assertNil(opts.problemMatcher)
end

function TestTasksRun:test_run_problem_matcher_callbacks_fill_quickfix()
  with_fake_code_runner(function()
    tasks.run({
      command = 'make test',
      description = 'unit test',
      problemMatcher = { useStdout = true, errorformat = '%f:%l:%c %m' },
    })
    local opts = fake_runner.calls[1].opts
    opts.on_stdout({ 'tasks_runner.lua:9:2 something is off' })
    opts.on_exit(0, 0)
    local qf = vim.fn.getqflist({ title = 1, items = 1 })
    lu.assertEquals(qf.title, ' task: unit test')
    lu.assertEquals(#qf.items, 1)
    lu.assertEquals(qf.items[1].lnum, 9)
    pcall(vim.cmd, 'cclose')
  end)
end

function TestTasksRun:test_run_uses_task_fields_from_os_override()
  -- OS override is merged, not replacing the task table
  with_fake_code_runner(function()
    tasks.run({
      command = 'echo default',
      args = { 'default-arg' },
      description = 'os task',
      linux = { command = 'echo linux', args = { 'linux-arg' } },
      osx = { command = 'echo osx', args = { 'osx-arg' } },
      windows = { command = 'echo windows', args = { 'win-arg' } },
    })
    lu.assertEquals(#fake_runner.calls, 1)
    lu.assertNotNil(fake_runner.calls[1].cmd:find('arg', 1, true))
  end)
end

------------------------------------------------------------------
-- Run the test suite
------------------------------------------------------------------
-- Note: os.exit(lu.LuaUnit.run()) is intentionally NOT called here.
-- The test runner (test/run.lua) loads all test files and runs them
-- together via runner:runSuite().

