-- Space mode, LSP jumps, and editing extensions. ]t/[t and ]a/[a
-- replace tag and argument list navigation with Tree-sitter motions.
local M = {}

local function pick(name)
  return function()
    require('config.pickers')[name]()
  end
end

local function textobject(query)
  return function()
    require('nvim-treesitter-textobjects.select').select_textobject(query, 'textobjects')
  end
end

local function move(dir, query)
  return function()
    require('nvim-treesitter-textobjects.move')['goto_' .. dir](query, 'textobjects')
  end
end

local function move_text(direction)
  return function()
    local action = vim.fn.mode() == 'n' and 'move_line' or 'move_selection'
    require('mini.move')[action](direction)
  end
end

-- mini.ai textobject with its module-wide i/a remap disabled, so
-- the operator-pending plumbing its own mappings would do is replicated
-- here: pass the forced-motion mode (v/V/<C-v> typed after an operator) and
-- the count through to select_textobject.
local function pair_textobject(ai_type, id)
  return function()
    local opts = { n_times = vim.v.count1 }
    local mode = vim.fn.mode(1)
    if mode:sub(1, 2) == 'no' then
      local forced = mode:sub(3)
      opts.operator_pending = true
      opts.vis_mode = forced == '' and 'v' or forced
    end
    require('mini.ai').select_textobject(ai_type, id, opts)
  end
end

-- Native <C-w>< / <C-w>> shrink / grow the current window, and growing
-- pushes the right border unless the window is rightmost, where it pulls
-- the left border instead. Treat the key as an arrow for the separator:
-- in the rightmost window, invert so the border still follows the key.
function M.width_resize_cmd(key, has_right_neighbor, count)
  local grow = (key == '>') == has_right_neighbor
  return ('vertical resize %s%d'):format(grow and '+' or '-', count)
end

-- Select a split in the current tab by reading order: left to right, then
-- down to the next row of window top edges. Skip floats; missing indices
-- leave focus unchanged. Recompute the order each time the mapping runs.
local function window_number(index)
  return function()
    local windows = vim.tbl_filter(function(win)
      return vim.api.nvim_win_get_config(win).relative == ''
    end, vim.api.nvim_tabpage_list_wins(0))
    table.sort(windows, function(a, b)
      local x, y = vim.api.nvim_win_get_position(a), vim.api.nvim_win_get_position(b)
      if x[1] == y[1] then return x[2] < y[2] end
      return x[1] < y[1]
    end)
    if windows[index] then vim.api.nvim_set_current_win(windows[index]) end
  end
end

local function resize_width(key)
  return function()
    local has_right = vim.fn.winnr('l') ~= vim.fn.winnr()
    vim.cmd(M.width_resize_cmd(key, has_right, vim.v.count1))
  end
end

-- { modes, lhs, rhs, desc, remap = bool, expr = bool, replace_keycodes = bool }
M.specs = {
  -- Space mode: pickers
  { 'n', '<Leader>f', pick('files'), 'Open file picker (workspace root)' },
  { 'n', '<Leader>F', pick('files_cwd'), 'Open file picker (current dir)' },
  { 'n', '<Leader>b', pick('buffers'), 'Open buffer picker' },
  { 'n', '<Leader>j', pick('jumps'), 'Open jumplist picker' },
  { 'n', '<Leader>g', pick('changed_files'), 'Open changed file picker' },
  { 'n', '<Leader>s', pick('document_symbols'), 'Open symbol picker' },
  { 'n', '<Leader>S', pick('workspace_symbols'), 'Open workspace symbol picker' },
  { 'n', '<Leader>d', pick('diagnostics_buffer'), 'Open diagnostic picker (buffer)' },
  { 'n', '<Leader>D', pick('diagnostics_workspace'), 'Open diagnostic picker (workspace)' },
  { 'n', '<Leader>/', pick('global_search'), 'Global search in workspace' },
  { 'n', '<Leader>?', pick('command_palette'), 'Open command palette' },
  { 'n', "<Leader>'", pick('resume'), 'Open last picker' },
  { 'n', '<Leader>e', pick('directories'), 'Search directories in workspace' },
  { 'n', '<Leader>E', function() require('config.explorer').browse_workspace() end, 'Browse workspace directory' },
  { 'n', '<Leader>z', pick('zoxide'), 'Open recent directory picker (zoxide)' },
  { 'n', '<Leader>W', pick('worktrees'), 'Open worktree picker (switch workspace)' },
  { 'n', '<Leader>.', pick('explorer_buffer_dir'), "Open file explorer (buffer's directory)" },

  -- Space mode: LSP
  {
    'n',
    '<Leader>k',
    function()
      require('config.lsp').hover()
    end,
    'Show docs under cursor',
  },
  { 'n', '<Leader>r', vim.lsp.buf.rename, 'Rename symbol' },
  { { 'n', 'x' }, '<Leader>a', vim.lsp.buf.code_action, 'Apply code action' },

  -- Space mode: system clipboard
  { { 'n', 'x' }, '<Leader>y', '"+y', 'Yank to clipboard' },
  { 'n', '<Leader>Y', '"+yy', 'Yank line to clipboard' },
  { { 'n', 'x' }, '<Leader>p', '"+p', 'Paste clipboard after' },
  { 'n', '<Leader>P', '"+P', 'Paste clipboard before' },
  { 'x', '<Leader>R', '"+p', 'Replace selection with clipboard' },

  -- Clear search highlights
  { 'n', '<Esc><Esc>', '<Cmd>nohlsearch<CR>', 'Clear search highlights' },

  -- Space mode: misc
  -- Portable alternatives to Alt-h/j/k/l, which need the terminal to send
  -- Option as Alt on macOS. Both routes use mini.move's undo grouping.
  { { 'n', 'x' }, '<Leader>omh', move_text('left'), 'Move text left' },
  { { 'n', 'x' }, '<Leader>omj', move_text('down'), 'Move text down' },
  { { 'n', 'x' }, '<Leader>omk', move_text('up'), 'Move text up' },
  { { 'n', 'x' }, '<Leader>oml', move_text('right'), 'Move text right' },
  {
    'n',
    '<Leader>q',
    function()
      require('mini.bufremove').delete()
    end,
    'Close buffer (keep splits)',
  },
  { 'n', '<Leader>c', 'gcc', 'Toggle comment', remap = true },
  { 'x', '<Leader>c', 'gc', 'Toggle comment', remap = true },
  {
    'n',
    '<Leader>G',
    function()
      require('mini.diff').toggle_overlay(0)
    end,
    'Toggle git diff overlay',
  },
  {
    { 'n', 'x' },
    '<Leader>l',
    function()
      require('config.permalink').copy()
    end,
    'Copy git permalink',
  },
  {
    { 'n', 'x' },
    '<Leader>L',
    function()
      require('config.permalink').open()
    end,
    'Open git permalink in browser',
  },

  -- Floating terminal
  {
    { 'n', 't' },
    '<C-\\>',
    function()
      require('config.terminal').toggle()
    end,
    'Toggle floating terminal',
  },
  { 't', '<Esc><Esc>', '<C-\\><C-n>', 'Leave terminal mode' },
  -- Opens the <C-w> infobox directly rather than remapping to <C-w>: when
  -- which-key's Space infobox runs a mapping typed within 'timeoutlen', it
  -- feeds the keys with its triggers suspended, leaving a bare pending ^W
  -- (no infobox, and the next key races Vim's own timeout). Keys the infobox
  -- doesn't list are still fed on as <C-w>{key}.
  {
    'n',
    '<Leader>w',
    function()
      require('which-key').show({ keys = '<C-w>' })
    end,
    'Window mode',
  },
  { 'n', '<C-w><', resize_width('<'), 'Move vertical separator left' },
  { 'n', '<C-w>>', resize_width('>'), 'Move vertical separator right' },
  { 'n', '<C-w>1', window_number(1), 'Go to window 1' },
  { 'n', '<C-w>2', window_number(2), 'Go to window 2' },
  { 'n', '<C-w>3', window_number(3), 'Go to window 3' },
  { 'n', '<C-w>4', window_number(4), 'Go to window 4' },
  { { 'n', 'i', 't' }, '<C-1>', window_number(1), 'Go to window 1' },
  { { 'n', 'i', 't' }, '<C-2>', window_number(2), 'Go to window 2' },
  { { 'n', 'i', 't' }, '<C-3>', window_number(3), 'Go to window 3' },
  { { 'n', 'i', 't' }, '<C-4>', window_number(4), 'Go to window 4' },
  {
    'n',
    '<C-w>m',
    function()
      require('config.zoom').toggle()
    end,
    'Zoom window (toggle)',
  },

  -- Goto mode: LSP jumps
  { 'n', 'gd', pick('definitions'), 'Goto definition' },
  { 'n', 'gy', pick('type_definitions'), 'Goto type definition' },
  { 'n', 'gi', pick('implementations'), 'Goto implementation' },
  { 'n', 'gr', pick('references'), 'Goto references' },

  -- Goto mode: incremental jump — type to narrow, labels appear live, press
  -- one to jump. Deliberately shadows Vim's gw format operator (gq remains).
  {
    { 'n', 'x' },
    'gw',
    function()
      require('flash').jump()
    end,
    'Jump (flash)',
  },

  -- Tree-sitter text objects
  { { 'x', 'o' }, 'if', textobject('@function.inner'), 'Function (inner)' },
  { { 'x', 'o' }, 'af', textobject('@function.outer'), 'Function (around)' },
  { { 'x', 'o' }, 'ic', textobject('@class.inner'), 'Type (inner)' },
  { { 'x', 'o' }, 'ac', textobject('@class.outer'), 'Type (around)' },
  { { 'x', 'o' }, 'ia', textobject('@parameter.inner'), 'Argument (inner)' },
  { { 'x', 'o' }, 'aa', textobject('@parameter.outer'), 'Argument (around)' },

  -- Pattern-based text objects for quotes and the nearest surrounding pair.
  { { 'x', 'o' }, 'iq', pair_textobject('i', 'q'), 'Quotes (inner)' },
  { { 'x', 'o' }, 'aq', pair_textobject('a', 'q'), 'Quotes (around)' },
  { { 'x', 'o' }, 'im', pair_textobject('i', 'm'), 'Surrounding pair (inner)' },
  { { 'x', 'o' }, 'am', pair_textobject('a', 'm'), 'Surrounding pair (around)' },

  -- The menu opens with nothing selected. Only Tab opts into the first match.
  {
    'i',
    '<Tab>',
    function()
      if vim.fn.pumvisible() == 1 then
        return vim.fn.complete_info({ 'selected' }).selected == -1 and '<C-n><C-y>' or '<C-y>'
      end
      if vim.snippet.active({ direction = 1 }) then
        return '<Cmd>lua vim.snippet.jump(1)<CR>'
      end
      return '<Tab>'
    end,
    'Accept completion, jump to next snippet field, or indent',
    expr = true,
  },
  {
    'i',
    '<CR>',
    function()
      if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ 'selected' }).selected >= 0 then
        return vim.keycode('<C-y>')
      end
      return require('mini.pairs').cr()
    end,
    'Accept highlighted completion or start a new line',
    expr = true,
    replace_keycodes = false, -- mini.pairs returns encoded keys
  },

  -- Cmdline autocompletion pops a menu while typing. Ctrl-Z is wildcharm:
  -- unlike Tab, it triggers completion from a mapping. Ctrl-N needs it to
  -- select the first item; native Ctrl-P already navigates backward.
  {
    'c',
    '<C-n>',
    function()
      return vim.fn.wildmenumode() == 1 and '<C-z>' or '<C-n>'
    end,
    'Next cmdline completion, else newer history',
    expr = true,
  },
  -- Arrows always recall history, even when the typed prefix matches no past
  -- command. Ctrl-E first dismisses the popup without changing the input.
  {
    'c',
    '<Up>',
    function()
      return vim.fn.wildmenumode() == 1 and '<C-e><S-Up>' or '<S-Up>'
    end,
    'Older cmdline history',
    expr = true,
  },
  {
    'c',
    '<Down>',
    function()
      return vim.fn.wildmenumode() == 1 and '<C-e><S-Down>' or '<S-Down>'
    end,
    'Newer cmdline history',
    expr = true,
  },
  {
    'c',
    '<C-k>',
    function()
      vim.fn.setcmdline(vim.fn.getcmdline():sub(1, vim.fn.getcmdpos() - 1))
      return ''
    end,
    'Delete cmdline from cursor to end',
    expr = true,
  },
  -- Readline-style cursor jumps; <C-a> shadows the native insert-all-matches
  {
    'c',
    '<C-a>',
    function()
      return vim.fn.wildmenumode() == 1 and '<C-e><Home>' or '<Home>'
    end,
    'Cursor to start of cmdline',
    expr = true,
  },
  {
    'c',
    '<C-e>',
    function()
      return vim.fn.wildmenumode() == 1 and '<C-e><End>' or '<End>'
    end,
    'Cursor to end of cmdline',
    expr = true,
  },

  -- Unimpaired-style moves between text objects
  { { 'n', 'x', 'o' }, ']f', move('next_start', '@function.outer'), 'Next function' },
  { { 'n', 'x', 'o' }, '[f', move('previous_start', '@function.outer'), 'Previous function' },
  { { 'n', 'x', 'o' }, ']t', move('next_start', '@class.outer'), 'Next type' },
  { { 'n', 'x', 'o' }, '[t', move('previous_start', '@class.outer'), 'Previous type' },
  { { 'n', 'x', 'o' }, ']a', move('next_start', '@parameter.inner'), 'Next argument' },
  { { 'n', 'x', 'o' }, '[a', move('previous_start', '@parameter.inner'), 'Previous argument' },
}

-- Remove the default gr* mappings by prefix so the references mapping
-- on gr can run immediately.
function M.remove_default_gr_family()
  for _, mode in ipairs({ 'n', 'x' }) do
    for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
      if vim.startswith(map.lhs, 'gr') and #map.lhs > 2 then
        pcall(vim.keymap.del, mode, map.lhs)
      end
    end
  end
end

function M.setup()
  M.remove_default_gr_family()
  for _, spec in ipairs(M.specs) do
    vim.keymap.set(spec[1], spec[2], spec[3], {
      desc = spec[4],
      remap = spec.remap,
      expr = spec.expr,
      replace_keycodes = spec.replace_keycodes,
      silent = true,
    })
  end
end

return M
