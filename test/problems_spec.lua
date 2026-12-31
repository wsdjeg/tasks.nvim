-- test/problems_spec.lua
-- Tests for tasks.problems: turning task output into quickfix items

local lu = require('luaunit')
local problems = require('tasks.problems')

------------------------------------------------------------------
-- TestProblemsPattern: custom pattern matcher
------------------------------------------------------------------
TestProblemsPattern = {}

local function pattern_matcher()
  return {
    pattern = {
      regexp = '\\(.*\\):\\(\\d\\+\\):\\(\\d\\+\\)\\s\\(\\S.*\\)',
      file = 1,
      line = 2,
      column = 3,
      message = 4,
    },
  }
end

function TestProblemsPattern:test_pattern_parses_line()
  local items = problems.parse({ 'foo.lua:12:3 something failed' }, pattern_matcher())
  lu.assertEquals(#items, 1)
  lu.assertEquals(items[1].filename, 'foo.lua')
  lu.assertEquals(items[1].lnum, 12)
  lu.assertEquals(items[1].col, 3)
  lu.assertEquals(items[1].text, 'something failed')
end

function TestProblemsPattern:test_pattern_ignores_non_matching_line()
  local items = problems.parse({
    'just a normal line',
    'foo.lua:1:1 first problem',
    '',
  }, pattern_matcher())
  lu.assertEquals(#items, 1)
  lu.assertEquals(items[1].filename, 'foo.lua')
  lu.assertEquals(items[1].lnum, 1)
end

function TestProblemsPattern:test_pattern_severity()
  local matcher = {
    pattern = {
      regexp = '\\([^:]\\+\\):\\(\\d\\+\\):\\(\\d\\+\\):\\([ewinEWIN]\\):\\(.*\\)',
      file = 1,
      line = 2,
      column = 3,
      severity = 4,
      message = 5,
    },
  }
  local items = problems.parse({
    'foo.lua:7:2:w:a warning',
    'bar.lua:9:4:E:an error',
  }, matcher)
  lu.assertEquals(#items, 2)
  lu.assertEquals(items[1].type, 'W')
  lu.assertEquals(items[1].text, 'a warning')
  lu.assertEquals(items[2].type, 'E')
  lu.assertEquals(items[2].text, 'an error')
end

function TestProblemsPattern:test_pattern_without_regexp_returns_empty()
  local items = problems.parse({ 'foo.lua:1:1 boom' }, { pattern = { file = 1 } })
  lu.assertEquals(#items, 0)
end

------------------------------------------------------------------
-- TestProblemsErrorformat: errorformat matcher
------------------------------------------------------------------
TestProblemsErrorformat = {}

function TestProblemsErrorformat:test_errorformat_parses_lines()
  local items = problems.parse({
    'just a normal line',
    'tasks_problems_test.lua:5:2 some message',
  }, { errorformat = '%f:%l:%c %m' })
  lu.assertEquals(#items, 1)
  lu.assertNotNil(
    items[1].filename:find('tasks_problems_test.lua', 1, true),
    'filename should be resolved from the buffer number'
  )
  lu.assertEquals(items[1].lnum, 5)
  lu.assertEquals(items[1].col, 2)
  lu.assertEquals(items[1].text, 'some message')
end

function TestProblemsErrorformat:test_errorformat_falls_back_to_option()
  local saved = vim.o.errorformat
  vim.o.errorformat = '%f:%l: %m'
  local ok, items = pcall(problems.parse, { 'tasks_problems_efm.lua:8: not so good' }, {
    useStdout = true,
  })
  vim.o.errorformat = saved
  lu.assertTrue(ok, 'parse() should not throw: ' .. tostring(items))
  lu.assertEquals(#items, 1)
  lu.assertNotNil(items[1].filename:find('tasks_problems_efm.lua', 1, true))
  lu.assertEquals(items[1].lnum, 8)
  lu.assertEquals(items[1].text, 'not so good')
end

function TestProblemsErrorformat:test_empty_matcher_returns_empty()
  lu.assertEquals(#problems.parse({ 'foo.lua:1:1 boom' }, {}), 0)
  lu.assertEquals(#problems.parse({}, { errorformat = '%f:%l:%m' }), 0)
  lu.assertEquals(#problems.parse('not a table', { errorformat = '%f:%l:%m' }), 0)
end

------------------------------------------------------------------
-- TestProblemsApply: quickfix list integration
------------------------------------------------------------------
TestProblemsApply = {}

function TestProblemsApply:test_apply_empty_items_returns_false()
  lu.assertFalse(problems.apply({}))
  lu.assertFalse(problems.apply(nil))
end

function TestProblemsApply:test_apply_sets_quickfix_and_title()
  local items = { { filename = 'a.lua', lnum = 3, col = 1, text = 'boom' } }
  lu.assertTrue(problems.apply(items, ' my title'))
  local qf = vim.fn.getqflist({ title = 1, items = 1 })
  lu.assertEquals(qf.title, ' my title')
  lu.assertEquals(#qf.items, 1)
  lu.assertEquals(qf.items[1].lnum, 3)
  -- close the quickfix window again, it was opened by apply()
  pcall(vim.cmd, 'cclose')
end

------------------------------------------------------------------
-- TestProblemsCollector: buffering stdout/stderr
------------------------------------------------------------------
TestProblemsCollector = {}

function TestProblemsCollector:test_collector_picks_stderr_by_default()
  local applied = {}
  local saved_apply = problems.apply
  problems.apply = function(items, title)
    table.insert(applied, { items = items, title = title })
    return #items > 0
  end
  local ok, err = pcall(function()
    local collector = problems.collector({ errorformat = '%f:%l: %m' }, ' title')
    collector.on_stdout({ 'tasks_collector.lua:1: from stdout' })
    collector.on_stderr({ 'tasks_collector.lua:2: from stderr' })
    local items = collector.finish()
    lu.assertEquals(#items, 1)
    lu.assertEquals(items[1].lnum, 2)
    lu.assertEquals(#applied, 1)
    lu.assertEquals(applied[1].title, ' title')
  end)
  problems.apply = saved_apply
  if not ok then
    error(err)
  end
end

function TestProblemsCollector:test_collector_picks_stdout_when_asked()
  local saved_apply = problems.apply
  problems.apply = function()
    return false
  end
  local ok, err = pcall(function()
    local collector = problems.collector({
      useStdout = true,
      errorformat = '%f:%l: %m',
    })
    collector.on_stdout({ 'tasks_collector2.lua:7: from stdout' })
    collector.on_stderr({ 'tasks_collector2.lua:8: from stderr' })
    local items = collector.finish()
    lu.assertEquals(#items, 1)
    lu.assertEquals(items[1].lnum, 7)
  end)
  problems.apply = saved_apply
  if not ok then
    error(err)
  end
end

function TestProblemsCollector:test_callbacks_fill_quickfix_on_exit()
  local on_stdout, on_stderr, on_exit = problems.callbacks({
    useStdout = true,
    errorformat = '%f:%l:%c %m',
  }, ' task: test')
  lu.assertEquals(type(on_stdout), 'function')
  lu.assertEquals(type(on_stderr), 'function')
  lu.assertEquals(type(on_exit), 'function')
  on_stdout({ 'tasks_callbacks.lua:4:2 a message' })
  on_exit(0, 0)
  local qf = vim.fn.getqflist({ title = 1, items = 1 })
  lu.assertEquals(qf.title, ' task: test')
  lu.assertEquals(#qf.items, 1)
  lu.assertEquals(qf.items[1].lnum, 4)
  pcall(vim.cmd, 'cclose')
end

------------------------------------------------------------------
-- Run the test suite
------------------------------------------------------------------
-- Note: os.exit(lu.LuaUnit.run()) is intentionally NOT called here.
-- The test runner (test/run.lua) loads all test files and runs them
-- together via runner:runSuite().

