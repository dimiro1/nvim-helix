-- Verify that workspace switches resume Claude in the right directory.
local child = MiniTest.new_child_neovim()
local eq = MiniTest.expect.equality

-- A repository with a second worktree, and a stand-in `claude` that logs
-- where it started and with which arguments, then stays running like the
-- real one.
local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
      child.lua([[
        local base = vim.fn.tempname()
        local repo = base .. '/main'
        vim.fn.mkdir(repo, 'p')
        local function git(...)
          local cmd = { 'git', '-C', repo, '-c', 'user.email=t@t', '-c', 'user.name=t',
            '-c', 'commit.gpgsign=false', '-c', 'core.hooksPath=/dev/null' }
          local result = vim.system(vim.list_extend(cmd, { ... }), { text = true }):wait()
          assert(result.code == 0, result.stderr)
        end
        git('init', '-q', '-b', 'main')
        git('commit', '-q', '--allow-empty', '-m', 'init')
        git('worktree', 'add', '-q', '-b', 'feat', base .. '/feat')
        local worktrees = require('config.worktrees')
        worktrees.on_first_visit = function() end
        vim.cmd.cd(repo)
        _G.repo = worktrees.canonical(repo)
        _G.feat = worktrees.canonical(base .. '/feat')

        local bin = base .. '/bin'
        vim.fn.mkdir(bin, 'p')
        _G.claude_log = bin .. '/log'
        vim.fn.writefile({ '#!/bin/sh', 'echo "$(pwd -P) $*" >> ' .. _G.claude_log, 'exec sleep 600' }, bin .. '/claude')
        vim.fn.setfperm(bin .. '/claude', 'rwxr-xr-x')
        require('claudecode.terminal').setup({ provider = 'native' }, bin .. '/claude')
        _G.claude_starts = function(count)
          assert(vim.wait(5000, function()
            return vim.fn.filereadable(_G.claude_log) == 1 and #vim.fn.readfile(_G.claude_log) >= count
          end))
          return vim.tbl_map(vim.trim, vim.fn.readfile(_G.claude_log))
        end
      ]])
    end,
    post_once = child.stop,
  },
})

T['a switch restarts a running Claude hidden in the target, continuing there'] = function()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    local terminal = require('claudecode.terminal')
    terminal.open()
    _G.claude_starts(1)
    local first = terminal.get_active_terminal_bufnr()
    assert(worktrees.switch(_G.feat))
    local starts = _G.claude_starts(2)
    local second = terminal.get_active_terminal_bufnr()
    local saved = table.concat(vim.fn.readfile(worktrees.session_file(_G.repo)), '\n')
    local hidden = vim.fn.bufwinid(second) == -1
    vim.cmd('ClaudeCode')
    return {
      starts[1] == vim.uv.fs_realpath(_G.repo),
      starts[2] == vim.uv.fs_realpath(_G.feat) .. ' --continue',
      vim.api.nvim_buf_is_valid(first),
      second ~= nil and second ~= first,
      saved:find('term://', 1, true) == nil,
      hidden,
      -- :ClaudeCode shows the restarted Claude instead of starting another
      vim.fn.bufwinid(second) ~= -1,
      #vim.fn.readfile(_G.claude_log),
    }
  ]]), { true, true, false, true, true, true, true, 2 })
end

T['leaving a removed worktree restarts Claude in the main one'] = function()
  eq(child.lua([[
    local worktrees = require('config.worktrees')
    assert(worktrees.switch(_G.feat))
    require('claudecode.terminal').open()
    _G.claude_starts(1)
    assert(worktrees.evacuate(_G.feat, _G.repo))
    return _G.claude_starts(2)[2] == vim.uv.fs_realpath(_G.repo) .. ' --continue'
  ]]), true)
end

T['a switch starts no Claude when none was running'] = function()
  eq(child.lua([[
    assert(require('config.worktrees').switch(_G.feat))
    vim.wait(200)
    return {
      require('config.claude').running() == nil,
      vim.fn.filereadable(_G.claude_log),
    }
  ]]), { true, 0 })
end

T['repeating setup during a switch keeps exactly one pending restart'] = function()
  eq(child.lua([[
    local claude = require('config.claude')
    local terminal = require('claudecode.terminal')
    terminal.open()
    _G.claude_starts(1)
    vim.api.nvim_create_autocmd('User', {
      pattern = 'WorkspaceSave',
      once = true,
      callback = function()
        assert(not claude.running())
        claude.setup()
        claude.setup()
      end,
    })
    assert(require('config.worktrees').switch(_G.feat))
    local starts = _G.claude_starts(2)
    local buf = terminal.get_active_terminal_bufnr()
    vim.api.nvim_exec_autocmds('User', { pattern = 'WorkspaceEnter' })
    return {
      #vim.api.nvim_get_autocmds({ group = 'config.claude' }),
      #starts,
      starts[2] == vim.uv.fs_realpath(_G.feat) .. ' --continue',
      buf == terminal.get_active_terminal_bufnr(),
      vim.fn.bufwinid(buf) == -1,
    }
  ]]), { 2, 2, true, true, true })
end

T['the integration listens only to workspace leave and enter'] = function()
  eq(child.lua_get([[(function()
    local patterns = vim.tbl_map(function(autocmd) return autocmd.pattern end,
      vim.api.nvim_get_autocmds({ group = 'config.claude' }))
    table.sort(patterns)
    return patterns
  end)()]]), { 'WorkspaceEnter', 'WorkspaceLeave' })
end

return T
