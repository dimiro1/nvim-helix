-- Plugin set: each entry covers something Neovim
-- structurally lacks. Managed by native vim.pack; lockfile is committed.
local M = {}

M.specs = {
  { src = 'https://github.com/ibhagwan/fzf-lua' },
  -- 'main' pins are load-bearing: the default branches are frozen legacy.
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter', version = 'main' },
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter-textobjects', version = 'main' },
  -- pinning the enclosing scope while scrolling needs a managed overlay
  -- window Neovim has no primitive for
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter-context' },
  { src = 'https://github.com/tpope/vim-surround' },
  { src = 'https://github.com/tpope/vim-repeat' },
  -- interactive Git status, staging, commits, and repository buffers
  { src = 'https://github.com/tpope/vim-fugitive' },
  -- Claude Code IDE integration: the WebSocket MCP server the claude CLI
  -- connects to for selections, diagnostics, and diff proposals
  { src = 'https://github.com/coder/claudecode.nvim' },
  -- prefix-key infobox with built-in help for Vim's grammar
  { src = 'https://github.com/folke/which-key.nvim' },
  -- Independent editing and highlighting modules; only the ones explicitly
  -- set up below are enabled. mini.test powers the test suite.
  { src = 'https://github.com/nvim-mini/mini.nvim' },
  -- incremental search-with-labels jump: type to narrow and labels update
  -- live, a form native search lacks
  { src = 'https://github.com/folke/flash.nvim' },
  -- colorschemes; the repo is named 'neovim', so pin the plugin name
  { src = 'https://github.com/rose-pine/neovim', name = 'rose-pine' },
  { src = 'https://github.com/savq/melange-nvim' },
  { src = 'https://github.com/54L1M/Oshen.nvim' },
}

-- Parsers in priority order. lua is bundled with Neovim, but installing
-- nvim-treesitter's keeps it in lockstep with the plugin's queries.
M.parsers = { 'go', 'gomod', 'java', 'javascript', 'typescript', 'tsx', 'python', 'lua' }

-- The parser that highlights `filetype`, or nil when it isn't one of
-- M.parsers. Resolved at FileType time, not setup time: nvim-treesitter's
-- filetype registrations (typescriptreact -> tsx, …) live in its plugin/
-- file, which startup sources only after init.lua.
function M.treesitter_lang(filetype)
  local lang = vim.treesitter.language.get_lang(filetype)
  return lang and vim.tbl_contains(M.parsers, lang) and lang or nil
end

function M.setup_packages()
  vim.pack.add(M.specs)

  -- vim.pack rediscovers installed checkouts when an updated lockfile omits them.
  local name = 'nvim-tree.lua'
  local tree
  for _, plugin in ipairs(vim.pack.get(nil, { info = false })) do
    if plugin.spec.name == name and plugin.spec.src == 'https://github.com/nvim-tree/nvim-tree.lua' and not plugin.active then
      tree = plugin
      break
    end
  end
  if not tree then return end

  local backup, err = vim.uv.fs_mkdtemp(vim.fn.stdpath('data') .. '/nvim-tree-backup.XXXXXX')
  if not backup then
    vim.notify('Could not back up nvim-tree: ' .. tostring(err), vim.log.levels.WARN)
    return
  end

  local saved = vim.fs.joinpath(backup, name)
  local moved, move_err = vim.uv.fs_rename(tree.path, saved)
  if not moved then
    vim.uv.fs_rmdir(backup)
    vim.notify('Could not move nvim-tree to its backup: ' .. tostring(move_err), vim.log.levels.WARN)
    return
  end

  -- vim.pack has already read the checkout, so :packdel can clear the lock entry.
  local removed, remove_err = pcall(vim.pack.del, { name })
  if not removed then
    if vim.uv.fs_rename(saved, tree.path) then vim.uv.fs_rmdir(backup) end
    vim.notify('Could not remove nvim-tree from the lockfile: ' .. tostring(remove_err), vim.log.levels.WARN)
  end
end

function M.setup()
  M.setup_packages()

  require('nvim-treesitter').install(M.parsers)
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('config.treesitter', {}),
    callback = function(args)
      local lang = M.treesitter_lang(args.match)
      if lang then
        -- Missing parser (e.g. still compiling on first boot) falls back to
        -- legacy syntax instead of erroring.
        pcall(vim.treesitter.start, args.buf, lang)
      end
    end,
  })

  require('nvim-treesitter-textobjects').setup({
    select = { lookahead = true },
    move = { set_jumps = true },
  })

  -- sticky scope headers while scrolling; capped so it never eats the view
  require('treesitter-context').setup({ max_lines = 3 })

  -- Lead every path entry with its tail (file name, or leaf directory for
  -- zoxide) and trail the parent dimmed. Long lines then truncate the
  -- redundant parent prefix instead of the identifying tail.
  --
  -- <C-d>/<C-u> scroll the preview by half a page, as they scroll a window
  -- in Vim; `true` keeps fzf-lua's default binds alongside. Both tables are
  -- needed: `builtin` drives the Neovim-window previewer, `fzf` the native
  -- one (bat/git/…). This shadows fzf's ctrl-u clear-query; ctrl-w and
  -- alt-backspace still delete backwards.
  require('fzf-lua').setup({
    defaults = { formatter = 'path.filename_first' },
    ui_select = function(opts)
      if opts.kind == 'zoxide' then
        return { fzf_opts = { ['--no-sort'] = true } }
      end
      return {}
    end,
    keymap = {
      builtin = {
        true,
        ['<C-d>'] = 'preview-half-page-down',
        ['<C-u>'] = 'preview-half-page-up',
      },
      fzf = {
        true,
        ['ctrl-d'] = 'preview-half-page-down',
        ['ctrl-u'] = 'preview-half-page-up',
      },
    },
  })
  require('mini.pairs').setup()

  require('mini.splitjoin').setup() -- gS toggles single/multiline arguments
  require('mini.bufremove').setup()
  require('mini.move').setup() -- Alt-h/j/k/l move a line or visual selection

  -- Space o contains text operations. Keep ga/gm/gx and the LSP gr intact;
  -- module-created mappings supply operator-pending and dot-repeat support.
  require('mini.align').setup({
    mappings = { start = '', start_with_preview = '<Leader>oa' },
  })
  require('mini.operators').setup({
    evaluate = { prefix = '<Leader>o=' },
    exchange = { prefix = '<Leader>ox' },
    multiply = { prefix = '<Leader>od' },
    replace = { prefix = '<Leader>or' },
    sort = { prefix = '<Leader>os' },
  })

  local hipatterns = require('mini.hipatterns')
  hipatterns.setup({
    highlighters = {
      fixme = { pattern = '%f[%w]()FIXME()%f[%W]', group = 'MiniHipatternsFixme' },
      hack = { pattern = '%f[%w]()HACK()%f[%W]', group = 'MiniHipatternsHack' },
      todo = { pattern = '%f[%w]()TODO()%f[%W]', group = 'MiniHipatternsTodo' },
      note = { pattern = '%f[%w]()NOTE()%f[%W]', group = 'MiniHipatternsNote' },
      hex_color = hipatterns.gen_highlighter.hex_color({ style = 'inline' }),
    },
  })

  -- Indent guide: a vertical line marking only the scope at the cursor,
  -- drawn instantly (no animation). Visualization only — the textobjects
  -- and motions stay off so native [i/]i and the i/a grammar are untouched.
  local indentscope = require('mini.indentscope')
  indentscope.setup({
    symbol = '┊',
    draw = { animation = indentscope.gen_animation.none() },
    mappings = {
      object_scope = '',
      object_scope_with_border = '',
      goto_top = '',
      goto_bottom = '',
    },
  })

  -- Pair textobjects beyond stock Vim: q (nearest quotes of any kind) and
  -- m (the closest surrounding pair). Only iq/aq/im/am are mapped, in
  -- config.keymaps; the module-wide i/a remap is disabled so stock objects
  -- (ib, i(, iw, …) keep Vim grammar semantics.
  require('mini.ai').setup({
    custom_textobjects = {
      -- nearest of brackets or quotes; <> excluded (comparison-operator
      -- false positives), as in mini.ai's own b builtin
      m = { { '%b()', '%b[]', '%b{}', '%b""', "%b''", '%b``' }, '^.().*().$' },
    },
    mappings = {
      around = '',
      inside = '',
      around_next = '',
      inside_next = '',
      around_last = '',
      inside_last = '',
      goto_left = '',
      goto_right = '',
    },
  })

  -- Incremental jump (gw, mapped in config.keymaps): type to narrow, labels
  -- update live, press one to jump. char/search modes are off so f/t/F/T and
  -- / stay stock grammar; flash only ever fires from its explicit invocation.
  -- Labels are the colemak home row plus a few easy neighbours, lowercase
  -- only (uppercase is off, so excess matches never spill into shift-typed
  -- labels).
  require('flash').setup({
    labels = 'arstneiodhgm',
    label = { uppercase = false },
    modes = {
      char = { enabled = false },
      search = { enabled = false },
    },
  })

  require('mini.diff').setup({
    -- Explicit 'sign': mini.diff defaults to tinting line numbers whenever
    -- 'number' is on, which leaves the gutter empty.
    view = {
      style = 'sign',
      signs = { add = '▍', change = '▍', delete = '▔' },
    },
    -- Unimpaired-style hunk navigation. Apply/reset/textobject keep
    -- mini.diff defaults (gh/gH/gh).
    mappings = {
      goto_first = '[G',
      goto_prev = '[g',
      goto_next = ']g',
      goto_last = ']G',
    },
  })

  -- Explicit 'native': 'auto' would switch to snacks.nvim if it ever
  -- appeared on the runtimepath. Commands only, like Fugitive (ADR 0010).
  require('claudecode').setup({ terminal = { provider = 'native' } })

  require('which-key').setup({
    preset = 'classic',
    delay = 250,
    icons = { mappings = false },
    plugins = {
      marks = false,
      spelling = { enabled = false },
    },
    -- Keep the infobox on the same prefixes; editing operators stay stock.
    triggers = {
      { '<Leader>', mode = { 'n', 'x' } },
      { '<C-w>', mode = 'n' },
      { 'g', mode = { 'n', 'x' } },
      { 'z', mode = { 'n', 'x' } },
      { ']', mode = 'n' },
      { '[', mode = 'n' },
      { '"', mode = 'n' },
      { '<C-r>', mode = 'i' },
    },
    spec = {
      { '<Leader>w', group = 'window', proxy = '<C-w>' },
      { '<Leader>o', group = 'text operations', mode = { 'n', 'x' } },
      { '<Leader>om', group = 'move text', mode = { 'n', 'x' } },
    },
  })

  -- Oshen resolves its colorschemes (oshen-night/oshen-day) only after its
  -- setup runs.
  require('oshen').setup()

  -- Load after plugin defaults so the picker, tree, and mini modules share
  -- the theme's palette as well.
  vim.cmd.colorscheme('redshift-midnight')
end

return M
