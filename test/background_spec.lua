-- test/background_spec.lua
-- Tests for tasks.background: running tasks in the background with job.nvim

local lu = require('luaunit')
local tasks = require('tasks')
local background = require('tasks.background')

------------------------------------------------------------------
-- Fake job.nvim
------------------------------------------------------------------
local fake_job = {
  started = {},
  next_id = 100,
}

local function install_fake_job()
  fake_job.next_id = 100
  fake_job.started = {}
  package.loaded['job'] = {
    start = function(cmd, opts)
      fake_job.next_id = fake_job.next_id + 1
      table.insert(fake_job.started, { id = fake_job.next_id, cmd = cmd, opts = opts })
      return fake_job.next_id
    end,
    stop = function() end,
  }
end

local function with_fake_job(fn)
  local saved = package.loaded['job']
  install_fake_job()
  background.reset()
  local ok, err = pcall(fn)
  package.loaded['job'] = saved
  background.reset()
  if not ok then
    error(err)
  end
end

------------------------------------------------------------------
-- TestBackgroundStart: starting a background job
------------------------------------------------------------------
TestBackgroundStart = {}

function TestBackgroundStart:test_start_calls_job_start()
  with_fake_job(function()
    local id = background.start('my task', 'echo hi', {})
    lu.assertEquals(id, 101)
    lu.assertEquals(#fake_job.started, 1)
    lu.assertEquals(fake_job.started[1].cmd, 'echo hi')
    lu.assertEquals(background.ids()[1], id)
  end)
end

function TestBackgroundStart:test_start_forwards_job_options()
  with_fake_job(function()
    background.start('my task', 'make', {
      cwd = '/tmp/project',
      env = { CC = 'clang' },
      encoding = 'gbk',
    })
    local opts = fake_job.started[1].opts
    lu.assertEquals(opts.cwd, '/tmp/project')
    lu.assertEquals(opts.env.CC, 'clang')
    lu.assertEquals(opts.encoding, 'gbk')
  end)
end

function TestBackgroundStart:test_start_installs_exit_callback()
  with_fake_job(function()
    background.start('my task', 'echo hi', {})
    lu.assertEquals(type(fake_job.started[1].opts.on_exit), 'function')
  end)
end

function TestBackgroundStart:test_start_without_job_module_returns_zero()
  local saved = package.loaded['job']
  package.loaded['job'] = nil
  local id = background.start('my task', 'echo hi', {})
  package.loaded['job'] = saved
  lu.assertEquals(id, 0)
end

function TestBackgroundStart:test_start_with_invalid_command_returns_zero()
  local saved = package.loaded['job']
  package.loaded['job'] = {
    start = function()
      return -1
    end,
  }
  background.reset()
  local id = background.start('my task', 'no-such-binary', {})
  package.loaded['job'] = saved
  background.reset()
  lu.assertEquals(id, 0)
end

------------------------------------------------------------------
-- TestBackgroundExit: exit handling and status
------------------------------------------------------------------
TestBackgroundExit = {}

function TestBackgroundExit:test_exit_marks_job_done()
  with_fake_job(function()
    background.start('my task', 'echo hi', {})
    lu.assertNotEquals(background.status():find('1 running', 1, true), nil)
    local opts = fake_job.started[1].opts
    opts.on_exit(101, 0, 0)
    lu.assertNotNil(background.status():find('0 running', 1, true))
    lu.assertNotNil(background.status():find('1 done', 1, true))
  end)
end

function TestBackgroundExit:test_exit_with_problem_matcher_fills_quickfix()
  with_fake_job(function()
    background.start('my task', 'make', {}, {
      useStdout = true,
      errorformat = '%f:%l:%c %m',
    })
    local opts = fake_job.started[1].opts
    lu.assertEquals(type(opts.on_stdout), 'function')
    lu.assertEquals(type(opts.on_stderr), 'function')
    opts.on_stdout(101, { 'tasks_background.lua:3:1 a problem' })
    opts.on_exit(101, 0, 0)
    local qf = vim.fn.getqflist({ title = 1, items = 1 })
    lu.assertEquals(qf.title, ' task: my task')
    lu.assertEquals(#qf.items, 1)
    lu.assertEquals(qf.items[1].lnum, 3)
    pcall(vim.cmd, 'cclose')
  end)
end

function TestBackgroundExit:test_status_starts_empty()
  background.reset()
  lu.assertEquals(background.status(), ' 0 running, 0 done')
end

function TestBackgroundExit:test_stop_without_job_module_does_not_throw()
  background.reset()
  local ok, err = pcall(background.stop)
  lu.assertTrue(ok, 'stop() should not throw: ' .. tostring(err))
end

------------------------------------------------------------------
-- TestTasksRunBackground: tasks.run() routes isBackground to tasks.background
------------------------------------------------------------------
TestTasksRunBackground = {}

function TestTasksRunBackground:test_background_task_does_not_use_code_runner()
  with_fake_job(function()
    local saved = package.loaded['code-runner']
    local opened = 0
    package.loaded['code-runner'] = {
      open = function()
        opened = opened + 1
      end,
    }
    local ok, err = pcall(function()
      tasks.run({
        command = 'echo',
        args = { 'bg' },
        isBackground = true,
      })
    end)
    package.loaded['code-runner'] = saved
    if not ok then
      error(err)
    end
    lu.assertEquals(opened, 0, 'background tasks must not open the runner window')
    lu.assertEquals(#fake_job.started, 1)
    lu.assertEquals(fake_job.started[1].cmd, 'echo bg')
  end)
end

function TestTasksRunBackground:test_background_task_expands_variables()
  with_fake_job(function()
    tasks.run({
      command = 'echo ${workspaceFolderBasename}',
      isBackground = true,
    })
    lu.assertEquals(#fake_job.started, 1)
    lu.assertNil(
      fake_job.started[1].cmd:find('${', 1, true),
      'variables should be expanded before starting the job'
    )
  end)
end

function TestTasksRunBackground:test_background_flag_survives_os_override()
  -- expand_task() replaces the task table with the OS sub-table, so the flag
  -- has to be read before expansion
  with_fake_job(function()
    local saved = package.loaded['code-runner']
    local opened = 0
    package.loaded['code-runner'] = {
      open = function()
        opened = opened + 1
      end,
    }
    local ok, err = pcall(function()
      tasks.run({
        command = 'echo default',
        isBackground = true,
        linux = { command = 'echo linux' },
        osx = { command = 'echo osx' },
        windows = { command = 'echo windows' },
      })
    end)
    package.loaded['code-runner'] = saved
    if not ok then
      error(err)
    end
    lu.assertEquals(opened, 0)
    lu.assertEquals(#fake_job.started, 1)
  end)
end

------------------------------------------------------------------
-- Run the test suite
------------------------------------------------------------------
-- Note: os.exit(lu.LuaUnit.run()) is intentionally NOT called here.
-- The test runner (test/run.lua) loads all test files and runs them
-- together via runner:runSuite().

