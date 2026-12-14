local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

local eq = MiniTest.expect.equality

T['the explorer is wired'] = function()
  local missing = child.lua_get([[(function()
    local names = { 'dir_entries', 'explorer', 'directories', 'explorer_buffer_dir', 'browse_workspace' }
    local explorer, out = require('config.explorer'), {}
    for _, name in ipairs(names) do
      if type(explorer[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['Space E opens the workspace root in the built-in directory browser'] = function()
  child.lua([[
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/elsewhere', 'p')
    vim.fn.mkdir(tmp .. '/project #1 | notes/src', 'p')
    local base = assert(vim.uv.fs_realpath(tmp))
    _G.browse_root = base .. '/project #1 | notes'
    _G.browse_file = browse_root .. '/src/main.txt'
    _G.original_cwd = base .. '/elsewhere'
    vim.fn.system({ 'git', '-C', browse_root, 'init', '-q' })
    assert(vim.v.shell_error == 0)
    vim.fn.writefile({ 'file' }, browse_file)
    vim.fn.chdir(original_cwd)
    vim.cmd.edit({ args = { browse_file }, magic = { file = false, bar = false } })
  ]])
  child.type_keys('<Space>E')
  eq(child.lua_get([[{
    vim.bo.filetype, vim.bo.modifiable, vim.fs.normalize(vim.api.nvim_buf_get_name(0), { plain = true }) == browse_root,
    vim.fn.getcwd() == browse_root, vim.fn.getcwd(0) == original_cwd,
  }]]), { 'directory', false, true, true, true })
  child.lua([[assert(vim.fn.search('^src/$', 'cw') > 0)]])
  child.type_keys('<CR>')
  eq(child.lua_get([[{
    vim.fs.normalize(vim.api.nvim_buf_get_name(0), { plain = true }) == browse_root .. '/src',
    vim.api.nvim_buf_get_lines(0, 0, -1, false),
  }]]), { true, { 'main.txt' } })
  child.type_keys('-')
  eq(child.lua_get([[{
    vim.fs.normalize(vim.api.nvim_buf_get_name(0), { plain = true }) == browse_root,
    vim.api.nvim_get_current_line(),
  }]]), { true, 'src/' })
  child.type_keys('<C-^>')
  eq(child.lua_get([[vim.api.nvim_buf_get_name(0) == browse_file]]), true)
end

T['dir_entries lists parent, then dirs, then files, sorted'] = function()
  local entries = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    for _, d in ipairs({ 'zeta', 'alpha' }) do
      vim.fn.mkdir(tmp .. '/' .. d, 'p')
    end
    for _, f in ipairs({ 'b.txt', 'a.txt' }) do
      vim.fn.writefile({}, tmp .. '/' .. f)
    end
    return require('config.explorer').dir_entries(tmp)
  end)()]])
  eq(entries, { '../', 'alpha/', 'zeta/', 'a.txt', 'b.txt' })
end

T['dir_entries of an empty directory offers only the parent'] = function()
  local entries = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp, 'p')
    return require('config.explorer').dir_entries(tmp)
  end)()]])
  eq(entries, { '../' })
end

T['dir_entries hides .git and gitignored entries'] = function()
  local entries = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/node_modules', 'p')
    vim.fn.mkdir(tmp .. '/src', 'p')
    vim.fn.writefile({ 'node_modules' }, tmp .. '/.gitignore')
    vim.fn.system({ 'git', '-C', tmp, 'init', '-q' })
    return require('config.explorer').dir_entries(tmp)
  end)()]])
  eq(entries, { '../', 'src/', '.gitignore' })
end

T['directory_entries finds directories recursively, minus .git and ignored'] = function()
  local result = child.lua_get([[(function()
    local tmp = vim.fn.tempname()
    vim.fn.mkdir(tmp .. '/a', 'p')
    vim.fn.mkdir(tmp .. '/b/c', 'p')
    vim.fn.mkdir(tmp .. '/vendor', 'p')
    vim.fn.writefile({}, tmp .. '/z.txt')
    vim.fn.writefile({}, tmp .. '/a/x.txt')
    vim.fn.writefile({}, tmp .. '/b/c/y.txt')
    vim.fn.writefile({}, tmp .. '/vendor/v.txt')
    vim.fn.writefile({ 'vendor' }, tmp .. '/.gitignore')
    vim.fn.system({ 'git', '-C', tmp, 'init', '-q' })
    return require('config.explorer').directory_entries(tmp):wait(5000)
  end)()]])
  eq(result, { '.', 'a', 'b/c' })
end

T['a new directory scan supersedes the pending picker'] = function()
  child.lua([[
    local explorer = require('config.explorer')
    local shown = 0
    vim.ui.select = function() shown = shown + 1 end
    explorer.directory_entries = function()
      return vim.async.run(function()
        vim.async.await(vim.schedule)
        return { 'src' }
      end)
    end
    local first = explorer.directories()
    local second = explorer.directories()
    assert(shown == 0)
    local ok, err = first:pwait(5000)
    assert(not ok and err == 'closed')
    second:wait(5000)
    assert(shown == 1)
  ]])
end

T['a scan from another workspace cannot open a picker'] = function()
  child.lua([[
    local explorer = require('config.explorer')
    local worktrees = require('config.worktrees')
    local root, shown = 'original', false
    worktrees.workspace_root = function() return root end
    vim.ui.select = function() shown = true end
    explorer.directory_entries = function()
      return vim.async.run(function()
        vim.async.await(vim.schedule)
        return { 'src' }
      end)
    end
    local task = explorer.directories()
    root = 'elsewhere'
    task:wait(5000)
    assert(not shown)
  ]])
end

T['a scan from another window cannot take focus even in the same workspace'] = function()
  child.lua([[
    local explorer = require('config.explorer')
    local shown = 0
    vim.ui.select = function() shown = shown + 1 end
    explorer.directory_entries = function()
      return vim.async.run(function()
        vim.async.await(vim.schedule)
        return { 'src' }
      end)
    end
    local task = explorer.directories()
    vim.cmd.vsplit()
    local win = vim.api.nvim_get_current_win()
    task:wait(5000)
    assert(shown == 0 and vim.api.nvim_get_current_win() == win)
    explorer.directories():wait(5000)
    assert(shown == 1)
  ]])
end

T['a failed scan reports its error and an empty retry stays quiet'] = function()
  eq(child.lua([[
    local explorer = require('config.explorer')
    local logs, attempt = {}, 0
    vim.notify = function(msg, level) table.insert(logs, { msg, level }) end
    vim.ui.select = function() error('unexpected picker') end
    explorer.directory_entries = function()
      attempt = attempt + 1
      return vim.async.run(function()
        if attempt == 1 then error('scan failed', 0) end
        return {}
      end)
    end
    assert(not explorer.directories():pwait(5000))
    explorer.directories():wait(5000)
    return logs
  ]]), { { 'scan failed', vim.log.levels.ERROR } })
end

T['Space e opens the selected directory and previews and opens a literal path'] = function()
  child.lua([[
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir .. '/nested', 'p')
    _G.explorer_target = assert(vim.uv.fs_realpath(dir)) .. '/nested/note #2 | draft.txt'
    vim.fn.writefile({ 'directory fixture' }, explorer_target)
    vim.cmd.cd(dir)
    _G.explorer_choices = {}
    vim.ui.select = function(items, opts, on_choice)
      local selected = items[#items]
      table.insert(explorer_choices, { opts.kind, selected })
      local preview
      if opts.preview_item then
        preview = opts.preview_item(selected)
        _G.explorer_preview = vim.api.nvim_buf_get_lines(preview.buf, 0, -1, false)
      end
      on_choice(selected)
      if preview then _G.explorer_preview_disposed = not vim.api.nvim_buf_is_valid(preview.buf) end
    end
  ]])
  child.type_keys('<Space>e')
  eq(child.lua_get([[vim.wait(5000, function() return #explorer_choices == 2 end, 10)]]), true)
  eq(child.lua_get([[explorer_choices]]), { { 'directories', 'nested' }, { 'explorer', 'note #2 | draft.txt' } })
  eq(child.lua_get([[explorer_preview]]), { 'directory fixture' })
  eq(child.lua_get([[explorer_preview_disposed]]), true)
  eq(child.lua_get([[vim.api.nvim_buf_get_name(0) == explorer_target]]), true)
end

T['terminal previews reuse a scratch buffer and release it on cancel'] = function()
  child.o.columns = 120
  child.o.lines = 35
  child.lua([[
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, 'p')
    vim.fn.writefile({ 'preview fixture first' }, dir .. '/target-first.txt')
    vim.fn.writefile({ 'preview fixture second' }, dir .. '/target-second.txt')
    local fzf = require('fzf-lua')
    fzf.deregister_ui_select()
    fzf.register_ui_select({ preview_type = 'native' })
    require('config.explorer').explorer(dir)

    _G.preview_buffer_for_line = function(line)
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == 'nofile'
          and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == line then
          return buf
        end
      end
    end
  ]])
  eq(child.lua_get([[vim.wait(5000, function() return vim.bo.filetype == 'fzf' end, 20)]]), true)
  child.type_keys('target')
  eq(child.lua_get([[vim.wait(5000, function()
    _G.original_preview_buf = preview_buffer_for_line('preview fixture first')
    return original_preview_buf ~= nil
  end, 20)]]), true)
  child.type_keys('<Down>')
  eq(child.lua_get([[vim.wait(5000, function()
    return preview_buffer_for_line('preview fixture second') == original_preview_buf
  end, 20)]]), true)
  child.type_keys('<C-c>')
  eq(child.lua_get([[vim.wait(5000, function()
    return not vim.api.nvim_buf_is_valid(original_preview_buf)
  end, 20)]]), true)
end

return T
