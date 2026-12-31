vim.api.nvim_create_user_command('TasksList', function()
  require('tasks').list()
end, {})
vim.api.nvim_create_user_command('TasksEdit', function(opt)
  require('tasks').edit(opt.bang)
end, {bang = true})
vim.api.nvim_create_user_command('TasksSelect', function()
  local tasks = require('tasks')
  tasks.run(tasks.get())
end, {})

require('tasks').setup()

