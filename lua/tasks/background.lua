--=============================================================================
-- background.lua --- run tasks in the background with job.nvim
-- Copyright (c) 2016-2022 Wang Shidong & Contributors
-- Author: Wang Shidong < wsdjeg@outlook.com >
-- License: GPLv3
--=============================================================================

local M = {}

local log = require('tasks.logger')
local problems = require('tasks.problems')

--- Background jobs started by tasks.nvim, keyed by job id.
---@type table<integer, table>
local jobs = {}

---@type integer
local done_count = 0

--- Resolve job.nvim lazily, so tasks.nvim keeps working when job.nvim is
--- missing (only the background feature is unavailable then).
---@return table|nil
local function load_job()
  local ok, job = pcall(require, 'job')
  if not ok then
    return nil
  end
  return job
end

--- Status line string of the background jobs.
---@return string
function M.status()
  local running = 0
  for _, info in pairs(jobs) do
    if info.is_running then
      running = running + 1
    end
  end
  return string.format(' %d running, %d done', running, done_count)
end

--- Stop a background job, or all of them when {id} is nil.
---@param id? integer
function M.stop(id)
  local job = load_job()
  if not job then
    return
  end
  if id then
    job.stop(id)
    return
  end
  for jid, info in pairs(jobs) do
    if info.is_running then
      job.stop(jid)
    end
  end
end

---@param start_time any
---@return string
local function elapsed(start_time)
  local ok, str = pcall(function()
    return vim.trim(vim.fn.reltimestr(vim.fn.reltime(start_time)))
  end)
  if not ok then
    return '0'
  end
  return str
end

--- Start a task as a background job.
---
--- Background tasks are not routed through `code-runner.open()`: code-runner
--- runs one job at a time and stops the previous runner whenever a new one is
--- opened, so a background task launched there would be killed by the next
--- task. tasks.nvim starts them with job.nvim directly and keeps its own
--- status list.
---
---@param name string task label used in notifications and the quickfix title
---@param cmd string shell command string, `<command> <args...>`
---@param opts table job options: `cwd`, `env`, `encoding`
---@param matcher? table problemMatcher of the task
---@return integer id job id, 0 when the job could not be started
function M.start(name, cmd, opts, matcher)
  local job = load_job()
  if not job then
    vim.notify('[tasks.nvim] job.nvim is required to run background tasks', vim.log.levels.ERROR)
    return 0
  end
  opts = opts or {}
  local job_opts = {}
  if opts.cwd then
    job_opts.cwd = opts.cwd
  end
  if opts.env then
    job_opts.env = opts.env
  end
  if opts.encoding then
    job_opts.encoding = opts.encoding
  end

  local collector
  if type(matcher) == 'table' and not vim.tbl_isempty(matcher) then
    collector = problems.collector(matcher, ' task: ' .. name)
    job_opts.on_stdout = function(id, data)
      collector.on_stdout(data)
    end
    job_opts.on_stderr = function(id, data)
      collector.on_stderr(data)
    end
  end

  local start_time = vim.fn.reltime()
  job_opts.on_exit = function(id, code, signal)
    local info = jobs[id]
    if info then
      info.is_running = false
      info.exit_code = code
    end
    done_count = done_count + 1
    if collector then
      collector.finish()
    end
    local msg = string.format(
      '[tasks.nvim] %s finished with code=%d, signal=%d in %s seconds',
      name,
      code,
      signal,
      elapsed(start_time)
    )
    log.info(msg)
    vim.notify(msg)
  end

  local id = job.start(cmd, job_opts)
  if id <= 0 then
    log.warn('failed to start background task: ' .. cmd)
    vim.notify(
      '[tasks.nvim] failed to start background task: ' .. cmd,
      vim.log.levels.ERROR
    )
    return 0
  end
  jobs[id] = {
    name = name,
    is_running = true,
    exit_code = 0,
    start_time = start_time,
  }
  log.debug('background task started: ' .. name .. ' jobid=' .. id)
  return id
end

--- Ids of the background jobs known to tasks.nvim.
---@return integer[]
function M.ids()
  local rst = {}
  for id, _ in pairs(jobs) do
    table.insert(rst, id)
  end
  table.sort(rst)
  return rst
end

--- Reset the recorded jobs (used by tests).
function M.reset()
  jobs = {}
  done_count = 0
end

return M

