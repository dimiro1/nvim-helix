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

T['exactly the configured plugins are active'] = function()
  local names = child.lua_get([[(function()
    local out = {}
    for _, p in ipairs(vim.pack.get()) do
      if p.active then table.insert(out, p.spec.name) end
    end
    table.sort(out)
    return out
  end)()]])
  eq(names, {
    'Oshen.nvim', 'claudecode.nvim', 'flash.nvim', 'fzf-lua', 'melange-nvim', 'mini.nvim',
    'nvim-treesitter', 'nvim-treesitter-context',
    'nvim-treesitter-textobjects', 'rose-pine', 'vim-fugitive', 'vim-repeat', 'vim-surround',
    'which-key.nvim',
  })
end

T['updating removes the retired tree from vim.pack and preserves its checkout'] = function()
  local temp = vim.fn.tempname()
  local script = temp .. '/upgrade.lua'
  vim.fn.mkdir(temp, 'p')
  vim.fn.writefile(vim.split([[
    vim.opt.packpath:prepend(vim.fn.stdpath('data') .. '/site')
    vim.opt.runtimepath:prepend(vim.fn.getcwd())
    vim.o.packlockfile = vim.env.TEST_PACK_LOCK
    if vim.env.TEST_PACK_SEED == '1' then
      vim.pack.add({})
      assert(vim.pack.get({ 'nvim-tree.lua' }, { info = false })[1])
    else
      local plugins = require('config.plugins')
      plugins.specs = {}
      plugins.setup_packages()
    end
  ]], '\n', { plain = true }), script)

  for _, previous_boot in ipairs({ false, true }) do
    local data = temp .. '/' .. tostring(previous_boot)
    local checkout = data .. '/nvim/site/pack/core/opt/nvim-tree.lua'
    local lock = data .. '/nvim-pack-lock.json'
    vim.fn.mkdir(checkout, 'p')

    local function run(argv, options)
      local result = vim.system(argv, options):wait()
      eq(result.code, 0, (result.stderr or '') .. (result.stdout or ''))
    end

    run({ 'git', 'init', '-q' }, { cwd = checkout })
    run({ 'git', '-c', 'user.name=Test', '-c', 'user.email=test@example.com', '-c', 'commit.gpgsign=false',
      'commit', '--allow-empty', '-qm', 'Retired plugin' }, { cwd = checkout })
    run({ 'git', 'remote', 'add', 'origin', 'https://github.com/nvim-tree/nvim-tree.lua' }, { cwd = checkout })
    vim.fn.writefile({ 'local changes' }, checkout .. '/notes.txt')

    local function boot(seed)
      run({ vim.v.progpath, '--clean', '--headless', '-i', 'NONE', '-l', script }, {
        env = {
          NVIM_APPNAME = 'nvim',
          XDG_DATA_HOME = data,
          TEST_PACK_LOCK = lock,
          TEST_PACK_SEED = seed and '1' or '0',
        },
      })
    end

    if previous_boot then boot(true) end
    boot(false)
    boot(false)
    eq(vim.uv.fs_stat(checkout), nil)
    local backups = vim.fn.glob(data .. '/nvim/nvim-tree-backup.*/nvim-tree.lua', false, true)
    eq(#backups, 1)
    eq(vim.fn.readfile(backups[1] .. '/notes.txt'), { 'local changes' })
    local entries = vim.json.decode(table.concat(vim.fn.readfile(lock), '\n')).plugins
    eq(entries['nvim-tree.lua'], nil)
  end
end

T['treesitter-context is set up'] = function()
  local commands = child.lua_get([[(function()
    local out = {}
    for name in pairs(vim.api.nvim_get_commands({})) do
      if vim.startswith(name, 'TSContext') then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(#commands > 0, true)
end

T['treesitter branches are pinned to main'] = function()
  local versions = child.lua_get([[(function()
    local out = {}
    for _, p in ipairs(vim.pack.get()) do
      out[p.spec.name] = p.spec.version
    end
    return { ts = out['nvim-treesitter'], txo = out['nvim-treesitter-textobjects'] }
  end)()]])
  eq(versions, { ts = 'main', txo = 'main' })
end

T['installed parsers are discoverable in a clean child'] = function()
  -- regression: children boot --clean, which drops data/site from rtp;
  -- init.lua must re-add it or no parser (and no highlighting) loads
  eq(child.lua_get([[vim.treesitter.language.add('go') == true]]), true)
end

T['the treesitter FileType hook is registered'] = function()
  local count = child.lua_get(
    [[#vim.api.nvim_get_autocmds({ group = 'config.treesitter', event = 'FileType' })]]
  )
  eq(count, 1)
end

T['every installed parser highlights its filetypes'] = function()
  -- the filetype -> parser map is derived, so the react variants must reach
  -- the javascript and tsx parsers through nvim-treesitter's registrations
  local got = child.lua_get([[(function()
    local p = require('config.plugins')
    local out = {}
    for _, ft in ipairs({
      'go', 'gomod', 'java', 'javascript', 'javascriptreact',
      'typescript', 'typescriptreact', 'python', 'lua', 'fennel',
    }) do
      out[ft] = p.treesitter_lang(ft) or false
    end
    return out
  end)()]])
  eq(got, {
    go = 'go', gomod = 'gomod', java = 'java',
    javascript = 'javascript', javascriptreact = 'javascript',
    typescript = 'typescript', typescriptreact = 'tsx',
    python = 'python', lua = 'lua', fennel = 'fennel',
  })
end

T['filetypes without an installed parser are left to legacy syntax'] = function()
  eq(child.lua_get([[require('config.plugins').treesitter_lang('markdown') == nil]]), true)
  eq(child.lua_get([[require('config.plugins').treesitter_lang('text') == nil]]), true)
end

T['opening a typescriptreact file starts the tsx highlighter'] = function()
  local lang = child.lua_get([[(function()
    local path = vim.fn.tempname() .. '.tsx'
    vim.fn.writefile({ 'export const A = () => <div />' }, path)
    vim.cmd.edit(path)
    local hl = vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()]
    return hl and hl.tree:lang() or false
  end)()]])
  eq(lang, 'tsx')
end

T['Fennel source and macro files get highlighting and Lisp indentation'] = function()
  for _, file in ipairs({ 'keymap_specs.fnl', 'macros.fnlm' }) do
    child.cmd('edit fnl/config/' .. file)
    eq(child.bo.filetype, 'fennel')
    eq(child.bo.lisp, true)
    eq(child.lua_get([[vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()].tree:lang()]]), 'fennel')
  end
end

T['mini.pairs inserts a closing bracket and skips over it when typed'] = function()
  child.type_keys('i(')
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), { '()' })
  child.type_keys(')<Esc>')
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), { '()' })
end

T['claudecode runs Claude in the native terminal, never snacks'] = function()
  eq(child.lua_get([[require('claudecode').state.initialized]]), true)
  eq(child.lua_get([[require('claudecode.terminal').defaults.provider]]), 'native')
end

T['claudecode commands are defined'] = function()
  local commands = child.lua_get([[vim.tbl_keys(vim.api.nvim_get_commands({}))]])
  for _, name in ipairs({
    'ClaudeCode', 'ClaudeCodeFocus', 'ClaudeCodeSend', 'ClaudeCodeAdd',
    'ClaudeCodeTreeAdd', 'ClaudeCodeDiffAccept', 'ClaudeCodeDiffDeny', 'ClaudeCodeStatus',
  }) do
    eq(vim.tbl_contains(commands, name), true, name)
  end
end

T['claudecode is reached by commands only, no mappings'] = function()
  local hits = child.lua_get([[(function()
    local out = {}
    for _, mode in ipairs({ 'n', 'x', 'o', 'i', 't' }) do
      for _, m in ipairs(vim.api.nvim_get_keymap(mode)) do
        if (m.rhs or ''):find('ClaudeCode') or (m.desc or ''):find('Claude') then
          table.insert(out, mode .. ' ' .. m.lhs)
        end
      end
    end
    return out
  end)()]])
  eq(hits, {})
end

T['claudecode server starts at boot and advertises this Neovim to the CLI'] = function()
  local lock = child.lua_get([[(function()
    local cc = require('claudecode')
    local dir = require('claudecode.lockfile').lock_dir
    local path = dir .. '/' .. cc.state.port .. '.lock'
    local data = vim.json.decode(table.concat(vim.fn.readfile(path), '\n'))
    return { dir = dir, ide = data.ideName, pid = data.pid == vim.fn.getpid() }
  end)()]])
  eq(lock.ide, 'Neovim')
  eq(lock.pid, true)
  -- the Makefile points CLAUDE_CONFIG_DIR into .testenv, so test children
  -- never write lock files into the real ~/.claude/ide
  eq(vim.startswith(lock.dir, vim.fn.getcwd() .. '/.testenv/'), true, lock.dir)
end

T['mini.diff draws gutter signs'] = function()
  -- 'number' is on, which would otherwise flip mini.diff to number style
  eq(child.lua_get([[vim.o.number]]), true)
  eq(child.lua_get([[MiniDiff.config.view.style]]), 'sign')
  eq(child.lua_get([[MiniDiff.config.view.signs]]), { add = '▍', change = '▍', delete = '▔' })
end

T['mini.diff places a gutter sign for each hunk type'] = function()
  child.lua([[
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'one', 'TWO', 'three', 'five', 'six' })
    -- no file behind the buffer, so the git source would refuse to attach
    vim.b[buf].minidiff_config = { source = MiniDiff.gen_source.none() }
    MiniDiff.enable(buf)
    MiniDiff.set_ref_text(buf, { 'one', 'two', 'three', 'four', 'five' })
    vim.wait(2000, function()
      return #(MiniDiff.get_buf_data(buf) or {}).hunks > 0
    end)
  ]])
  local signs = child.lua_get([[(function()
    local out = {}
    local ns = vim.api.nvim_get_namespaces().MiniDiffViz
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true })) do
      table.insert(out, { m[2] + 1, m[4].sign_text, m[4].sign_hl_group })
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
  end)()]])
  eq(signs, {
    { 2, '▍ ', 'MiniDiffSignChange' },
    { 3, '▔ ', 'MiniDiffSignDelete' },
    { 5, '▍ ', 'MiniDiffSignAdd' },
  })
end

T['flash.nvim is set up with the colemak labels and grammar modes off'] = function()
  eq(child.lua_get([[type(require('flash').jump)]]), 'function')
  -- colemak home row plus a few easy neighbours
  eq(child.lua_get([[require('flash.config').labels]]), 'arstneiodhgm')
  -- no uppercase labels: excess matches must not spill into shift-typed letters
  eq(child.lua_get([[require('flash.config').label.uppercase]]), false)
  -- char (f/t/F/T) and search (/) integrations stay off: Vim owns that grammar
  eq(child.lua_get([[require('flash.config').modes.char.enabled]]), false)
  eq(child.lua_get([[require('flash.config').modes.search.enabled]]), false)
end

T['the indent scope guide is the dotted vertical, drawn without animation'] = function()
  eq(child.lua_get([[MiniIndentscope.config.symbol]]), '┊')
  -- gen_animation.none yields a function that always returns 0ms wait, so
  -- the scope line appears instantly rather than easing into view
  eq(child.lua_get([[type(MiniIndentscope.config.draw.animation)]]), 'function')
  eq(child.lua_get([[MiniIndentscope.config.draw.animation(1, 10)]]), 0)
end

T['mini.indentscope is visualization only: no scope mappings'] = function()
  -- the textobjects/motions stay disabled so native [i/]i keep their
  -- meaning and ii/ai never shadow the i/a grammar
  local shadowed = child.lua_get([[(function()
    local out = {}
    for _, lhs in ipairs({ '[i', ']i' }) do
      if vim.fn.maparg(lhs, 'n') ~= '' then table.insert(out, 'n ' .. lhs) end
    end
    for _, mode in ipairs({ 'x', 'o' }) do
      for _, lhs in ipairs({ 'ii', 'ai' }) do
        if vim.fn.maparg(lhs, mode) ~= '' then
          table.insert(out, mode .. ' ' .. lhs)
        end
      end
    end
    return out
  end)()]])
  eq(shadowed, {})
end

T['mini.ai leaves the i/a grammar unshadowed'] = function()
  -- module-wide remaps must stay disabled: only the explicit iq/aq/im/am
  -- keymaps go through mini.ai; everything else stays stock Vim
  local shadowed = child.lua_get([[(function()
    local out = {}
    for _, mode in ipairs({ 'x', 'o' }) do
      for _, lhs in ipairs({ 'i', 'a', 'il', 'al' }) do
        if vim.fn.maparg(lhs, mode) ~= '' then
          table.insert(out, mode .. ' ' .. lhs)
        end
      end
    end
    for _, lhs in ipairs({ 'g[', 'g]' }) do
      if vim.fn.maparg(lhs, 'n') ~= '' then table.insert(out, 'n ' .. lhs) end
    end
    return out
  end)()]])
  eq(shadowed, {})
end

T['Neovim node objects in and an keep their defaults'] = function()
  -- in/an are core defaults (select child/parent node); mini.ai's
  -- inside_next/around_next would sit on the same keys if ever re-enabled
  for _, mode in ipairs({ 'x', 'o' }) do
    eq(
      child.lua_get(([[vim.fn.maparg('in', '%s', false, true).desc]]):format(mode)),
      'Select child (inner) node'
    )
    eq(
      child.lua_get(([[vim.fn.maparg('an', '%s', false, true).desc]]):format(mode)),
      'Select parent (outer) node'
    )
  end
end

T['the m textobject is the closest-surrounding-pair alternation'] = function()
  eq(child.lua_get([[MiniAi.config.custom_textobjects.m]]), {
    { '%b()', '%b[]', '%b{}', '%b""', "%b''", '%b``' },
    '^.().*().$',
  })
end

T['the built-in oldfiles menu uses the configured fuzzy provider'] = function()
  eq(child.lua_get([[require('fzf-lua.providers.ui_select').is_registered()]]), true)
  child.o.columns = 120
  child.o.lines = 35
  child.lua([[
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, 'p')
    _G.browse_target = dir .. '/desired.txt'
    local other = dir .. '/other.txt'
    vim.fn.writefile({ 'first file' }, other)
    vim.fn.writefile({ 'second file' }, browse_target)
    vim.cmd.cd(dir)
    vim.v.oldfiles = { 'other.txt', 'desired.txt' }
    vim.cmd('browse oldfiles')
  ]])
  local ready = child.lua_get([[vim.wait(5000, function()
    local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    return vim.bo.filetype == 'fzf' and screen:find('desired.txt', 1, true) ~= nil
  end, 20)]])
  eq(ready, true, { fail_reason = not ready and vim.inspect(child.lua_get([[
    { filetype = vim.bo.filetype, lines = vim.api.nvim_buf_get_lines(0, 0, -1, false), messages = vim.fn.execute('messages') }
  ]])) or nil })
  child.type_keys('desired')
  eq(child.lua_get([[vim.wait(5000, function()
    local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
    return screen:find('desired', 1, true) ~= nil and screen:find('other.txt', 1, true) == nil
  end, 20)]]), true)
  child.type_keys('<CR>')
  local opened = child.lua_get([[vim.wait(5000, function()
    return vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0)) == vim.uv.fs_realpath(browse_target)
  end, 20)]])
  eq(opened, true, { fail_reason = not opened and vim.inspect(child.lua_get([[
    { name = vim.api.nvim_buf_get_name(0), messages = vim.fn.execute('messages') }
  ]])) or nil })
end

T['fzf-lua pickers lead with the path tail (filename_first)'] = function()
  local resolved = child.lua_get([[(function()
    local config = require('fzf-lua.config')
    local files = config.normalize_opts({}, 'files')
    return {
      files = files.formatter,
      files_fmt = files._fmt and type(files._fmt.to) == 'function',
    }
  end)()]])
  eq(resolved, {
    files = 'path.filename_first',
    files_fmt = true,
  })
end

T['ctrl-d/ctrl-u scroll the picker preview by half a page'] = function()
  local km = child.lua_get([[(function()
    local km = require('fzf-lua.config').normalize_opts({}, 'files').keymap
    return {
      b_down = km.builtin['<c-d>'], b_up = km.builtin['<c-u>'],
      f_down = km.fzf['ctrl-d'], f_up = km.fzf['ctrl-u'],
    }
  end)()]])
  eq(km, {
    b_down = 'preview-half-page-down',
    b_up = 'preview-half-page-up',
    f_down = 'preview-half-page-down',
    f_up = 'preview-half-page-up',
  })
end

T['the preview scroll binds keep the fzf-lua defaults'] = function()
  -- `true` in the bind tables merges with the defaults instead of replacing;
  -- fzf-lua lowercases builtin key names when it normalizes them
  local km = child.lua_get([[(function()
    local km = require('fzf-lua.config').normalize_opts({}, 'files').keymap
    return {
      help = km.builtin['<f1>'], page = km.builtin['<s-down>'],
      abort = km.fzf['ctrl-z'], first = km.fzf['alt-g'],
      inherit_flag = km.builtin[1] == nil and km.fzf[1] == nil,
    }
  end)()]])
  eq(km, {
    help = 'toggle-help',
    page = 'preview-page-down',
    abort = 'abort',
    first = 'first',
    inherit_flag = true,
  })
end

T['the path tail is rendered ahead of its parent'] = function()
  -- behavioral: the formatter must actually reorder so the long parent
  -- prefix (not the leaf) is what overflows and truncates
  local rendered = child.lua_get([[(function()
    local config = require('fzf-lua.config')
    local files = config.normalize_opts({}, 'files')
    local out = files._fmt.to('/Users/me/DevPersonal/Saldo/competition', files, {
      path = require('fzf-lua.path'),
      utils = require('fzf-lua.utils'),
    })
    -- strip the dir-part highlight's ansi escapes for a stable assertion
    return (out:gsub('\27%[[0-9;]*m', ''))
  end)()]])
  eq(rendered, 'competition\t/Users/me/DevPersonal/Saldo')
end

T['the infobox uses the standard wide layout and a short delay'] = function()
  eq(child.lua_get([[require('which-key.config').options.preset]]), 'classic')
  eq(child.lua_get([[require('which-key.config').options.delay]]), 250)
end

T['which-key shows the text operations after Space o'] = function()
  -- Capture the panel while which-key waits for its next key, then cancel
  -- before reading through RPC so the child is no longer blocked.
  child.lua([[
    vim.defer_fn(function()
      local text = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype == 'wk' then
          vim.list_extend(text, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
        end
      end
      _G.infobox_text = table.concat(text, '\n')
      vim.api.nvim_input('<Esc>')
    end, 600)
  ]])
  child.type_keys('<Space>o')
  local captured = vim.wait(2000, function()
    return not child.is_blocked() and child.lua_get([[_G.infobox_text ~= nil]])
  end)
  eq(captured, true)
  local text = child.lua_get([[_G.infobox_text]])
  eq(text:find('Align', 1, true) ~= nil, true)
  eq(text:find('Exchange', 1, true) ~= nil, true)
  eq(text:find('Multiply', 1, true) ~= nil, true)
  eq(text:find('Replace', 1, true) ~= nil, true)
  eq(text:find('Sort', 1, true) ~= nil, true)
  eq(text:find('Evaluate', 1, true) ~= nil, true)
end

T['hunk navigation uses bracket keys'] = function()
  eq(child.lua_get([[vim.fn.maparg(']g', 'n') ~= '']]), true)
  eq(child.lua_get([[vim.fn.maparg('[g', 'n') ~= '']]), true)
end

T['the colorscheme is redshift-midnight (dark)'] = function()
  eq(child.lua_get([[vim.g.colors_name]]), 'redshift-midnight')
  eq(child.lua_get([[vim.o.background]]), 'dark')
end

T['local and plugin themes provide loadable colorschemes'] = function()
  -- Oshen's night/day schemes only resolve once its setup has run at boot
  for _, name in ipairs({ 'redshift', 'redshift-midnight', 'anysphere', 'modus-vivendi-deuteranopia', 'rose-pine', 'melange', 'oshen-night', 'oshen-day' }) do
    eq(
      child.lua_get(([[pcall(vim.cmd.colorscheme, '%s')]]):format(name)),
      true
    )
  end
end

T['surround is the tpope flavor'] = function()
  eq(child.lua_get([[vim.fn.maparg('ys', 'n') ~= '']]), true)
  eq(child.lua_get([[vim.fn.maparg('cs', 'n') ~= '']]), true)
  eq(child.lua_get([[vim.fn.maparg('ds', 'n') ~= '']]), true)
end

return T
