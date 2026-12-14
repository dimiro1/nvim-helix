local sl = require('config.statusline')

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set()

local eq = MiniTest.expect.equality

T['build'] = MiniTest.new_set()

T['build']['Neovim displays percent signs in names literally without moving the center'] = function()
  local file = 'rate%l%#Test#.lua'
  local line = sl.build({
    mode_label = 'NOR', color = true, branch = 'topic-%c', worktree = 'copy%f',
    file = file, dependency = 'dep%p', line = 2, col = 4, width = 120,
  })
  local result = vim.api.nvim_eval_statusline(line, { maxwidth = 120 })
  local center = file .. ' (dep%p)'
  eq(result.str:find('topic-%c (copy%f)', 1, true) ~= nil, true)
  eq(result.str:find(center, 1, true), math.floor((120 - #center) / 2) + 1)
  eq(result.width, 120)
end

T['build']['renders the segment layout'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'main.go', line = 12, col = 4,
      encoding = 'utf-8', line_ending = 'LF', filetype = 'go',
    }),
    ' NOR %=main.go%=12:4  utf-8  LF  go '
  )
end

T['build']['shows the git branch next to the mode'] = function()
  eq(
    sl.build({ mode_label = 'NOR', branch = 'main', file = 'x', line = 1, col = 1 }),
    ' NOR  main %=x%=1:1 '
  )
end

T['build']['shows the worktree alongside the branch'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', branch = 'main', worktree = 'kelowna',
      file = 'x', line = 1, col = 1,
    }),
    ' NOR  main (kelowna) %=x%=1:1 '
  )
  -- worktree without a branch renders nothing vcs-ish
  eq(
    sl.build({ mode_label = 'NOR', worktree = 'kelowna', file = 'x', line = 1, col = 1 }),
    ' NOR %=x%=1:1 '
  )
end

T['build']['paints the mode and position badges when active'] = function()
  eq(
    sl.build({ mode_label = 'INS', color = true, file = 'x', line = 1, col = 1 }),
    ' %#StatuslineModeInsert# INS %#StatusLine# %=x%=%#StatuslineModeInsert# 1:1 %#StatusLine# '
  )
end

T['build']['leaves the position uncolored without an active mode'] = function()
  -- color set but no mode label (no badge to borrow the hue from)
  eq(
    sl.build({ color = true, file = 'x', line = 4, col = 9 }),
    '       %=x%=4:9 '
  )
end

T['build']['appends the breadcrumb trail to the center segment'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'a.go', crumbs = 'Type › method',
      line = 1, col = 1,
    }),
    ' NOR %=a.go › Type › method%=1:1 '
  )
  -- empty trail adds nothing
  eq(
    sl.build({ mode_label = 'NOR', file = 'a.go', crumbs = '', line = 1, col = 1 }),
    ' NOR %=a.go%=1:1 '
  )
end

T['build']['joins file and trail with the breadcrumbs separator'] = function()
  local crumbs = require('config.breadcrumbs')
  local saved = crumbs.separator
  crumbs.separator = ' / '
  local ok, out = pcall(sl.build, { mode_label = 'NOR', file = 'a.go', crumbs = 'T', line = 1, col = 1 })
  crumbs.separator = saved
  eq(ok, true)
  eq(out, ' NOR %=a.go / T%=1:1 ')
end

T['build']['hints the dependency a class file comes from'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'DotenvBuilder.class', dependency = 'dotenv-java-3.2.0',
      readonly = true, line = 1, col = 1,
    }),
    ' NOR %=DotenvBuilder.class (dotenv-java-3.2.0) [RO]%=1:1 '
  )
end

T['build']['compresses interior path directories when the window is tight'] = function()
  -- a deep path in a 30-col window: interior dirs collapse, file name stays
  local out = sl.build({
    mode_label = 'NOR', file = 'aaa/bbb/ccc/longfilename.txt', line = 1, col = 1, width = 30,
  })
  eq(out:find('aaa/bbb', 1, true), nil)
  eq(out:find('longfilename.txt', 1, true) ~= nil, true)
end

T['build']['leaves the path whole when the window is wide enough'] = function()
  local out = sl.build({
    mode_label = 'NOR', file = 'aaa/bbb/ccc.txt', line = 1, col = 1, width = 120,
  })
  eq(out:find('aaa/bbb/ccc.txt', 1, true) ~= nil, true)
end

T['build']['caps a long path even when the window has room to spare'] = function()
  -- a path longer than path_max_width compresses regardless of free space
  local long = 'src/main/java/com/getsaldo/pattaya/tool/reference/ReferenceTools.java'
  local out = sl.build({ mode_label = 'NOR', file = long, line = 1, col = 1, width = 240 })
  eq(out:find(long, 1, true), nil)
  eq(out:find('ReferenceTools.java', 1, true) ~= nil, true)
end

T['build']['marks modified and read-only buffers'] = function()
  eq(
    sl.build({ mode_label = 'NOR', file = 'a', modified = true, readonly = true, line = 1, col = 1 }),
    ' NOR %=a [+] [RO]%=1:1 '
  )
end

T['build']['separates workspace and buffer diagnostics'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'a', line = 3, col = 7,
      ws_errors = 3, ws_warnings = 4, errors = 1, warnings = 2,
    }),
    ' NOR %=a%=[E:3 W:4]  E:1 W:2  3:7 '
  )
end

T['build']['colors diagnostic counts on the active window'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'a', line = 1, col = 1,
      ws_errors = 3, errors = 1, warnings = 2,
    }),
    ' NOR %=a%=[E:3]  E:1 W:2  1:1 '
  )
  local out = sl.build({
    mode_label = 'NOR', color = true, file = 'a', line = 1, col = 1,
    ws_errors = 3, errors = 1, warnings = 2,
  })
  eq(out:find('[%#StatuslineError#E:3%#StatusLine#]', 1, true) ~= nil, true)
  eq(
    out:find('%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#', 1, true)
      ~= nil,
    true
  )
end

T['build']['colors the modified flag on the active window'] = function()
  local out = sl.build({
    mode_label = 'NOR', color = true, file = 'a', modified = true, line = 1, col = 1,
  })
  eq(out:find('a %#StatuslineModified#[+]%#StatusLine#', 1, true) ~= nil, true)
end

T['build']['shows the diff summary after the branch'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', branch = 'main', worktree = 'kelowna',
      diff = { add = 3, change = 1, delete = 0 }, file = 'x', line = 1, col = 1,
    }),
    ' NOR  main (kelowna) +3 ~1 %=x%=1:1 '
  )
  -- a clean buffer adds nothing
  eq(
    sl.build({
      mode_label = 'NOR', branch = 'main', diff = { add = 0, change = 0, delete = 0 },
      file = 'x', line = 1, col = 1,
    }),
    ' NOR  main %=x%=1:1 '
  )
  -- outside a repo there is no branch to hang it on
  eq(
    sl.build({ mode_label = 'NOR', diff = { add = 2 }, file = 'x', line = 1, col = 1 }),
    ' NOR %=x%=1:1 '
  )
end

T['build']['leads the right side with LSP progress'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', file = 'x', line = 1, col = 1,
      progress = 'jdtls 45%%', search = '[1/3]',
    }),
    ' NOR %=x%=jdtls 45%%  [1/3]  1:1 '
  )
end

T['build']['blanks the mode for inactive windows'] = function()
  eq(sl.build({ file = 'x', line = 1, col = 1 }), '       %=x%=1:1 ')
end

T['build']['centers the file on the window midpoint when width is known'] = function()
  -- left ' NOR' (4), center 'mid' (3), right '1:1 ' (4) in a width of 40:
  -- center starts at floor((40-3)/2)=18, so 14 spaces left, 15 right
  eq(
    sl.build({ mode_label = 'NOR', file = 'mid', line = 1, col = 1, width = 40 }),
    ' NOR' .. string.rep(' ', 14) .. 'mid' .. string.rep(' ', 15) .. '1:1 '
  )
end

T['build']['keeps the center fixed when the left segment grows'] = function()
  -- a wider left (mode + branch) must not push the center off the midpoint
  eq(
    sl.build({ mode_label = 'NOR', branch = 'main', file = 'X', line = 1, col = 1, width = 40 }),
    ' NOR  main' .. string.rep(' ', 9) .. 'X' .. string.rep(' ', 16) .. '1:1 '
  )
end

T['build']['falls back to %= balancing when too narrow to center'] = function()
  local out = sl.build({
    mode_label = 'NOR', branch = 'averylongbranchname',
    file = 'filename', line = 1, col = 1, width = 20,
  })
  eq(out:find('%=', 1, true) ~= nil, true)
end

T['build']['sheds the metadata tail as the window narrows'] = function()
  local th = sl.right_min_width
  local function at(width)
    return sl.build({
      mode_label = 'NOR', file = 'x', line = 12, col = 3,
      encoding = 'latin1', line_ending = 'LF', filetype = 'lua', width = width,
    })
  end
  local function has(out, part)
    return out:find(part, 1, true) ~= nil
  end

  -- wide: the whole tail is present
  local wide = at(200)
  eq(has(wide, 'latin1'), true)
  eq(has(wide, 'LF'), true)
  eq(has(wide, 'lua'), true)

  -- below the line-ending threshold: LF goes first, the rest stays
  local narrow = at(th.line_ending - 1)
  eq(has(narrow, 'LF'), false)
  eq(has(narrow, 'latin1'), true)
  eq(has(narrow, 'lua'), true)

  -- below the encoding threshold: encoding goes too, file type stays
  local narrower = at(th.encoding - 1)
  eq(has(narrower, 'LF'), false)
  eq(has(narrower, 'latin1'), false)
  eq(has(narrower, 'lua'), true)

  -- below the file-type threshold: the tail is gone, position survives
  local tiny = at(th.filetype - 1)
  eq(has(tiny, 'lua'), false)
  eq(has(tiny, '12:3'), true)
end

T['build']['renders a compact layout for special windows'] = function()
  eq(
    sl.build({
      mode_label = 'NOR', special = 'help › options', branch = 'main',
      file = 'ignored', errors = 1, line = 9, col = 9, filetype = 'help',
    }),
    ' NOR %=help › options%= '
  )
end

T['build']['centers the compact label on the window'] = function()
  -- left ' NOR' (4), center 'git' (3), right ' ' (1) in a width of 21:
  -- center starts at floor((21-3)/2)=9, so 5 spaces left, 8 right
  eq(
    sl.build({ mode_label = 'NOR', special = 'git', width = 21 }),
    ' NOR' .. string.rep(' ', 5) .. 'git' .. string.rep(' ', 8) .. ' '
  )
end

T['build']['marks a zoomed window beside the mode'] = function()
  eq(
    sl.build({ mode_label = 'NOR', zoomed = true, branch = 'main', file = 'x', line = 1, col = 1 }),
    ' NOR ZOOM  main %=x%=1:1 '
  )
end

T['build']['paints the zoom badge when active'] = function()
  eq(
    sl.build({ mode_label = 'NOR', color = true, zoomed = true, file = 'x', line = 1, col = 1 }),
    ' %#StatuslineModeNormal# NOR %#StatusLine# %#StatuslineZoom# ZOOM %#StatusLine# %=x%='
      .. '%#StatuslineModeNormal# 1:1 %#StatusLine# '
  )
end

T['build']['keeps the zoom mark on inactive windows'] = function()
  eq(sl.build({ zoomed = true, file = 'x', line = 1, col = 1 }), '       ZOOM %=x%=1:1 ')
end

T['build']['marks a zoomed special window'] = function()
  eq(
    sl.build({ mode_label = 'TRM', zoomed = true, special = 'terminal › zsh' }),
    ' TRM ZOOM %=terminal › zsh%= '
  )
end

T['build']['leaves the zoom mark off by default'] = function()
  eq(sl.build({ mode_label = 'NOR', file = 'x', line = 1, col = 1 }):find('ZOOM', 1, true), nil)
end

T['special_label'] = MiniTest.new_set()

T['special_label']['is nil for a plain file buffer'] = function()
  eq(sl.special_label({ buftype = '', filetype = 'lua', name = '/x/a.lua' }), nil)
end

T['special_label']['names the help topic'] = function()
  eq(
    sl.special_label({ buftype = 'help', filetype = 'help', name = '/rt/doc/options.txt' }),
    'help › options'
  )
end

T['special_label']['titles a quickfix list with the cursor entry'] = function()
  eq(
    sl.special_label({
      buftype = 'quickfix', filetype = 'qf', name = '',
      list = { loc = false, title = ' :grep foo ', idx = 3, size = 12 },
    }),
    'quickfix › :grep foo [3/12]'
  )
end

T['special_label']['distinguishes location lists and empty lists'] = function()
  eq(
    sl.special_label({
      buftype = 'quickfix', filetype = 'qf', name = '',
      list = { loc = true, title = '', idx = 0, size = 0 },
    }),
    'location'
  )
end

T['special_label']['names the terminal program'] = function()
  eq(
    sl.special_label({
      buftype = 'terminal', filetype = '', name = 'term://~/x//4242:/bin/zsh',
    }),
    'terminal › zsh'
  )
  -- a title set by the program wins over the term:// name
  eq(
    sl.special_label({
      buftype = 'terminal', filetype = '', name = 'term://~//1:/bin/zsh', title = 'claude',
    }),
    'terminal › claude'
  )
end

T['special_label']['lets a filetype override beat the buftype rule'] = function()
  eq(
    sl.special_label({
      buftype = 'nowrite', filetype = 'directory', name = '/home/u/proj',
    }),
    'directory › proj'
  )
  eq(sl.special_label({ buftype = 'nowrite', filetype = 'fugitive', name = 'f' }), 'git')
end

T['special_label']['falls back to the filetype for unlisted non-file buffers'] = function()
  eq(sl.special_label({ buftype = 'nofile', filetype = 'someplugin', name = 'x' }), 'someplugin')
  -- no filetype either: the buffer's own name
  eq(sl.special_label({ buftype = 'nofile', filetype = '', name = '' }), '[scratch]')
end

T['special_label']['escapes percent signs'] = function()
  eq(
    sl.special_label({
      buftype = 'quickfix', filetype = 'qf', name = '',
      list = { title = ':grep 100%', idx = 1, size = 1 },
    }),
    'quickfix › :grep 100%% [1/1]'
  )
end

T['terminal_title'] = MiniTest.new_set()

T['terminal_title']['reduces a term:// name to the command basename'] = function()
  eq(sl.terminal_title(nil, 'term://~/proj//99:/opt/bin/lazygit --flag'), 'lazygit')
  eq(sl.terminal_title('', 'term://~//1:zsh'), 'zsh')
end

T['terminal_title']['keeps a program-set title'] = function()
  eq(sl.terminal_title('~/proj', 'term://~//1:/bin/zsh'), '~/proj')
end

T['special kinds'] = MiniTest.new_set()

T['special kinds']['cover the windows this config opens'] = function()
  for _, ft in ipairs({ 'directory', 'fugitive', 'fugitiveblame', 'checkhealth' }) do
    eq({ ft, type(sl.filetype_kinds[ft]) }, { ft, 'function' })
  end
  for _, bt in ipairs({ 'help', 'quickfix', 'terminal' }) do
    eq({ bt, type(sl.buftype_kinds[bt]) }, { bt, 'function' })
  end
end

T['file_label'] = MiniTest.new_set()

T['file_label']['labels a nameless buffer as scratch'] = function()
  eq(sl.file_label(''), '[scratch]')
end

T['file_label']['passes plain paths through fnamemodify'] = function()
  -- a path under neither cwd nor home is left absolute by ':~:.'
  eq(sl.file_label('/nonexistent/dir/main.go'), '/nonexistent/dir/main.go')
end

T['file_label']['reduces a jdtls class-file uri to the class name'] = function()
  -- jdt:// names carry a ?=… query and url-encoded path; fnamemodify would
  -- mangle them, so only the final class segment should show
  eq(
    sl.file_label('jdt://contents/java.base/java.lang/String.class?=demo/\\/modules'),
    'String.class'
  )
  eq(
    sl.file_label(
      'jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class?=x=/maven.scope=/compile'
    ),
    'DotenvBuilder.class'
  )
end

T['file_label']['shortens nameless and uri buffers to their last segment'] = function()
  for name, label in pairs({
    [''] = '[scratch]',
    ['jdt://contents/a.jar/p/Q.class?=x'] = 'Q.class',
    ['fugitive://repo/.git//0/f.lua'] = 'f.lua',
  }) do
    eq(sl.file_label(name), label, name)
  end
end

T['short_name'] = MiniTest.new_set()

T['short_name']['takes the basename of a plain path'] = function()
  eq(sl.short_name('/home/u/proj/two.txt'), 'two.txt')
  eq(sl.short_name('C:\\proj\\two.txt'), 'two.txt')
end

T['short_name']['labels a nameless buffer as scratch'] = function()
  eq(sl.short_name(''), '[scratch]')
end

T['short_name']['drops a uri query before taking the last segment'] = function()
  -- the ?=… query itself contains slashes; taking the basename first
  -- would return a fragment of the query
  eq(sl.short_name('jdt://contents/java.base/java.lang/String.class?=demo/\\/modules'), 'String.class')
  eq(
    sl.short_name('jdt://contents/jackson-databind.jar/com.fasterxml.jackson.databind/ObjectMapper.class?=x'),
    'ObjectMapper.class'
  )
end

T['initial'] = MiniTest.new_set()

T['initial']['takes the first letter of a component'] = function()
  eq(sl.initial('src'), 's')
  eq(sl.initial('reference'), 'r')
end

T['initial']['keeps a leading dot for dotfiles'] = function()
  eq(sl.initial('.config'), '.c')
  eq(sl.initial('.git'), '.g')
end

T['fit_path'] = MiniTest.new_set()

T['fit_path']['abbreviates wide directory names by display cells'] = function()
  eq(sl.fit_path('日本/alpha/界.go', 14), '日/alpha/界.go')
  eq(sl.fit_path('日本/alpha/界.go', 13), '日/a/界.go')
end

T['fit_path']['leaves a path that fits whole'] = function()
  eq(sl.fit_path('src/main/Foo.java', 100), 'src/main/Foo.java')
end

T['fit_path']['shortens interior dirs leftmost first until it fits'] = function()
  -- 'src/main/java/Foo.java' is 22 cols; budget 20 forces one initial
  eq(sl.fit_path('src/main/java/Foo.java', 20), 's/main/java/Foo.java')
  -- budget 14 forces three
  eq(sl.fit_path('src/main/java/Foo.java', 14), 's/m/j/Foo.java')
end

T['fit_path']['never abbreviates the file name'] = function()
  -- even with an unfittable budget, the trailing component stays whole
  eq(sl.fit_path('a/b/VeryLongName.java', 1), 'a/b/VeryLongName.java')
end

T['fit_path']['returns the path unchanged for an unusable budget'] = function()
  eq(sl.fit_path('a/b/c', 0), 'a/b/c')
end

T['dependency_hint'] = MiniTest.new_set()

T['dependency_hint']['is nil for ordinary files'] = function()
  eq(sl.dependency_hint('/home/u/proj/Main.java'), nil)
  eq(sl.dependency_hint(''), nil)
end

T['dependency_hint']['reads the maven coordinates as a jar-style name'] = function()
  -- jdtls puts the artifact + version in the URI query
  eq(
    sl.dependency_hint(
      'jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class'
        .. '?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile'
    ),
    'dotenv-java-3.2.0'
  )
  -- artifact without a version drops the trailing dash
  eq(
    sl.dependency_hint('jdt://contents/x/p/C.class?=demo/=maven.artifactId=/dotenv-java=/maven.scope=/compile'),
    'dotenv-java'
  )
end

T['dependency_hint']['falls back to the container segment'] = function()
  -- JDK classes carry no maven attributes; the module name is the hint
  eq(
    sl.dependency_hint('jdt://contents/java.base/java.lang/String.class?=demo/\\/modules'),
    'java.base'
  )
end

T['display_width'] = MiniTest.new_set()

T['display_width']['ignores highlight-group escapes'] = function()
  eq(sl.display_width('%#StatuslineModeInsert# INS %#StatusLine#'), 5)
  eq(sl.display_width(' NOR  main'), 10)
end

T['display_width']['counts an escaped percent as one cell'] = function()
  eq(sl.display_width('jdtls 45%%'), 9)
end

T['display_width']['counts multibyte glyphs by display cells'] = function()
  eq(sl.display_width('a › b'), 5)
end

T['diag_segment'] = MiniTest.new_set()

T['diag_segment']['omits zero counts'] = function()
  eq(sl.diag_segment(0, 0), '')
  eq(sl.diag_segment(nil, nil), '')
  eq(sl.diag_segment(2, 0), 'E:2')
  eq(sl.diag_segment(nil, 3), 'W:3')
  eq(sl.diag_segment(1, 2), 'E:1 W:2')
end

T['diag_segment']['wraps each count in its severity group when colored'] = function()
  eq(
    sl.diag_segment(1, 2, true),
    '%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#'
  )
  eq(sl.diag_segment(0, 0, true), '')
end

T['tint'] = MiniTest.new_set()

T['tint']['wraps text and returns to the bar base'] = function()
  eq(sl.tint('x', 'G', true), '%#G#x%#StatusLine#')
  eq(sl.tint('x', 'G', false), 'x')
end

T['diff_segment'] = MiniTest.new_set()

T['diff_segment']['formats non-zero counts in add/change/delete order'] = function()
  eq(sl.diff_segment({ add = 3, change = 1, delete = 2 }), '+3 ~1 -2')
  eq(sl.diff_segment({ add = 0, change = 0, delete = 4 }), '-4')
end

T['diff_segment']['is empty without a summary or changes'] = function()
  eq(sl.diff_segment(nil), '')
  -- before the reference text arrives mini.diff sets only source_name
  eq(sl.diff_segment({ source_name = 'git' }), '')
end

T['diff_segment']['colors each count like the gutter signs'] = function()
  eq(
    sl.diff_segment({ add = 1, change = 2, delete = 3 }, true),
    '%#StatuslineDiffAdd#+1%#StatusLine# %#StatuslineDiffChange#~2%#StatusLine#'
      .. ' %#StatuslineDiffDelete#-3%#StatusLine#'
  )
end

T['progress_segment'] = MiniTest.new_set()

T['progress_segment']['is empty when idle'] = function()
  eq(sl.progress_segment({}), '')
  eq(sl.progress_segment(nil), '')
end

T['progress_segment']['shows the client and an escaped percentage'] = function()
  eq(sl.progress_segment({ { name = 'jdtls', percentage = 45 } }), 'jdtls 45%%')
end

T['progress_segment']['shows an ellipsis before a percentage arrives'] = function()
  eq(sl.progress_segment({ { name = 'gopls' } }), 'gopls …')
end

T['progress_segment']['counts the other running tokens'] = function()
  eq(
    sl.progress_segment({
      { name = 'jdtls', percentage = 10 }, { name = 'jdtls' }, { name = 'gopls' },
    }),
    'jdtls 10%% +2'
  )
end

T['accent sources'] = MiniTest.new_set()

T['accent sources']['every tinted group has a fill source'] = function()
  for _, group in ipairs({
    'StatuslineError', 'StatuslineWarn', 'StatuslineModified',
    'StatuslineDiffAdd', 'StatuslineDiffChange', 'StatuslineDiffDelete',
  }) do
    eq(type(sl.accent_sources[group]), 'string')
  end
end

T['accent sources']['diff counts use the diff text colors, not the gutter signs'] = function()
  eq({
    sl.accent_sources.StatuslineDiffAdd,
    sl.accent_sources.StatuslineDiffChange,
    sl.accent_sources.StatuslineDiffDelete,
  }, { 'Added', 'Changed', 'Removed' })
end

T['encoding_label'] = MiniTest.new_set()

T['encoding_label']['hides the unremarkable utf-8'] = function()
  eq(sl.encoding_label('utf-8', 'utf-8'), nil)
  eq(sl.encoding_label('', 'utf-8'), nil)
end

T['encoding_label']['shows other encodings'] = function()
  eq(sl.encoding_label('latin1', 'utf-8'), 'latin1')
  -- empty file encoding falls back to the global one, still shown when not utf-8
  eq(sl.encoding_label('', 'latin1'), 'latin1')
end

T['search_segment'] = MiniTest.new_set()

T['search_segment']['formats the active match position'] = function()
  eq(sl.search_segment(3, 12), '[3/12]')
  eq(sl.search_segment(0, 5), '[0/5]')
end

T['search_segment']['is empty without matches'] = function()
  eq(sl.search_segment(0, 0), '')
  eq(sl.search_segment(nil, nil), '')
  eq(sl.search_segment(1, 0), '')
end

T['parse_head'] = MiniTest.new_set()

T['parse_head']['extracts branch names'] = function()
  eq(sl.parse_head('ref: refs/heads/main'), 'main')
  eq(sl.parse_head('ref: refs/heads/feature/picker-polish'), 'feature/picker-polish')
end

T['parse_head']['short-hashes detached heads'] = function()
  eq(sl.parse_head('abc123def4567890abc123def4567890abc123de'), 'abc123d')
end

T['parse_head']['handles missing content'] = function()
  eq(sl.parse_head(nil), nil)
  eq(sl.parse_head(''), nil)
end

T['mode labels'] = MiniTest.new_set()

T['mode labels']['map vim modes to three-letter abbreviations'] = function()
  eq(sl.mode_labels.n, 'NOR')
  eq(sl.mode_labels.i, 'INS')
  eq(sl.mode_labels.v, 'VIS')
  eq(sl.mode_labels.V, 'VIS')
  eq(sl.mode_labels['\22'], 'VIS')
  eq(sl.mode_labels.R, 'REP')
  eq(sl.mode_labels.c, 'CMD')
  eq(sl.mode_labels.r, 'PMT')
  eq(sl.mode_labels['!'], 'SHL')
  eq(sl.mode_labels.t, 'TRM')
end

T['mode labels']['every label has a highlight group'] = function()
  local seen = {}
  for _, label in pairs(sl.mode_labels) do
    seen[label] = true
  end
  for label in pairs(seen) do
    eq(sl.mode_groups[label] ~= nil, true, 'missing group for ' .. label)
  end
end

T['mode labels']['every group has a fill source'] = function()
  for _, group in pairs(sl.mode_groups) do
    eq(sl.mode_sources[group] ~= nil, true, 'missing source for ' .. group)
  end
end

T['mode labels']['badge groups never collide with mode groups'] = function()
  for group in pairs(sl.badge_sources) do
    eq(sl.mode_sources[group], nil)
  end
end

T['ink'] = MiniTest.new_set()

T['ink']['picks black on light fills, white on dark'] = function()
  eq(sl.ink(0xffffff), 0x000000)
  eq(sl.ink(0x000000), 0xffffff)
  -- a bright green fill is light enough for black ink
  eq(sl.ink(0x00ff00), 0x000000)
  -- a deep blue fill is dark enough for white ink
  eq(sl.ink(0x0000ff), 0xffffff)
end

T['standalone'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'NONE', '-n' })
      child.lua([[
        vim.opt.runtimepath:prepend('.')
        sl = require('config.statusline')
        sl.setup()
        sl.setup()
      ]])
    end,
    post_once = child.stop,
  },
})

T['standalone']['a renamed buffer follows its new repository without workspace plugins'] = function()
  child.lua([[
    for _, name in ipairs({ 'first', 'second' }) do
      local root = vim.fn.tempname() .. '/' .. name
      vim.fn.mkdir(root .. '/.git', 'p')
      vim.fn.writefile({ 'ref: refs/heads/' .. name .. '-topic' }, root .. '/.git/HEAD')
      vim.api.nvim_buf_set_name(0, root .. '/example.txt')
      assert(vim.b.config_branch == name .. '-topic')
      assert(vim.b.config_worktree == name)
    end
    assert(sl.render():find('second-topic (second)', 1, true))
    assert(not package.loaded['config.worktrees'] and not package.loaded['config.zoom'])
  ]])
end

T['standalone']['redraws use cached repository data and progress'] = function()
  child.lua([[
    vim.o.columns = 180
    vim.b.config_branch, vim.b.config_worktree = 'cached', 'checkout'
    sl.track_progress({ client_id = 88, params = { token = 'build', value = { kind = 'begin', percentage = 0 } } })
    local function unexpected() error('unexpected work during redraw') end
    local git = require('config.git')
    local layout = require('config.statusline.layout')
    local format = layout.progress_segment
    vim.fs.root, git.branch, vim.system, vim.fn.readfile, layout.progress_segment =
      unexpected, unexpected, unexpected, unexpected, unexpected
    for _ = 1, 3 do
      local line = sl.render()
      assert(line:find('cached (checkout)', 1, true))
      assert(line:find('lsp 0%%', 1, true))
    end
    layout.progress_segment = format
    sl.forget_client(88)
    assert(not sl.render():find('lsp ', 1, true))
  ]])
end

T['standalone']['setup keeps one set of hooks and accepts a closed zoom tab'] = function()
  child.lua([[
    local api = vim.api
    assert(#api.nvim_get_autocmds({ group = 'config.statusline.modes' }) == 1)
    assert(#api.nvim_get_autocmds({ group = 'config.statusline' }) == 4)
    assert(#api.nvim_get_autocmds({ group = 'config.statusline.redraw' }) == 4)
    vim.cmd.tabnew()
    local tab = api.nvim_get_current_tabpage()
    local function announce(zoomed)
      api.nvim_exec_autocmds('User', { pattern = 'WindowZoom', data = { tab = tab, zoomed = zoomed } })
    end
    announce(true)
    sl.setup()
    assert(sl.render():find('ZOOM', 1, true))
    vim.cmd.tabclose()
    announce(false)
    assert(not sl.render():find('ZOOM', 1, true))
  ]])
end

T['in a live instance'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

T['in a live instance']['the statusline option points at render'] = function()
  eq(child.lua_get([[vim.o.statusline]]), "%{%v:lua.require'config.statusline'.render()%}")
end

T['in a live instance']['render produces the expected look'] = function()
  -- wide enough that the metadata tail (incl. the line ending) is not shed
  child.lua([[vim.o.columns = 200]])
  child.lua([[vim.cmd.edit('demo.txt')]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('NOR', 1, true) ~= nil, true)
  eq(rendered:find('demo.txt', 1, true) ~= nil, true)
  eq(rendered:find('1:1', 1, true) ~= nil, true)
  eq(rendered:find('LF', 1, true) ~= nil, true)
end

T['in a live instance']['renders a jdt:// class file as its class name'] = function()
  -- a goto into a Maven/JDK class opens a jdt:// buffer; the center segment
  -- must show the class name, not the url-encoded path fnamemodify mangles
  child.lua([[vim.o.columns = 200]])
  child.lua([[
    local buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(
      buf,
      'jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class'
        .. '?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile'
    )
    vim.api.nvim_set_current_buf(buf)
  ]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('DotenvBuilder.class', 1, true) ~= nil, true)
  -- the dependency hint names the jar, and the raw query never leaks through
  eq(rendered:find('(dotenv-java-3.2.0)', 1, true) ~= nil, true)
  eq(rendered:find('maven', 1, true), nil)
end

T['in a live instance']['compresses a long path when the window is narrow'] = function()
  child.lua([[
    vim.o.columns = 60
    vim.cmd.edit('alpha/bravo/charlie/delta/echo/ReallyLongFileName.java')
  ]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  -- the file name survives whole; the leading directories are abbreviated
  eq(rendered:find('ReallyLongFileName.java', 1, true) ~= nil, true)
  eq(rendered:find('alpha/bravo', 1, true), nil)
end

T['in a live instance']['the branch is cached for repo buffers'] = function()
  child.lua([[vim.cmd.edit('demo.txt')]])
  local branch = child.lua_get([[vim.b.config_branch]])
  -- this repo is a git checkout, so some branch (or short hash) must appear
  eq(type(branch), 'string')
  eq(#branch > 0, true)
end

T['in a live instance']['the worktree name is cached alongside the branch'] = function()
  child.lua([[vim.cmd.edit('demo.txt')]])
  local result = child.lua_get([[(function()
    local root = vim.fs.root(assert(vim.uv.cwd()), '.git')
    return { got = vim.b.config_worktree, want = vim.fs.basename(root) }
  end)()]])
  eq(result.got, result.want)
  eq(#result.got > 0, true)
end

T['in a live instance']['mode highlight groups are defined'] = function()
  for _, group in pairs(sl.mode_groups) do
    eq(
      child.lua_get(([[vim.fn.hlexists('%s')]]):format(group)),
      1
    )
  end
end

T['in a live instance']['centers the file name on the window'] = function()
  -- wide enough that left + center + right leave room to truly center
  child.lua([[vim.o.columns = 200]])
  child.lua([[vim.cmd.edit('centerme.txt')]])
  local m = child.lua_get([[(function()
    local line = require('config.statusline').render()
    local ev = vim.api.nvim_eval_statusline(line, { winid = 0, maxwidth = vim.o.columns })
    local s, e = ev.str:find('centerme.txt', 1, true)
    return { mid = (s + e) / 2, half = ev.width / 2, balanced = line:find('%=', 1, true) ~= nil }
  end)()]])
  -- the centered branch ran (no %= fallback) ...
  eq(m.balanced, false)
  -- ... and the file name's midpoint sits within a column or two of center
  eq(math.abs(m.mid - m.half) <= 2, true)
end

T['in a live instance']['mode badges carry a resolved fill'] = function()
  -- the active theme styles Function, so the normal badge must paint a
  -- concrete fg/bg pair rather than fall back to a plain link
  local hl = child.lua_get(
    [[vim.api.nvim_get_hl(0, { name = 'StatuslineModeNormal', link = false })]]
  )
  eq(type(hl.bg), 'number')
  eq(type(hl.fg), 'number')
end

T['in a live instance']['the zoom badge carries a resolved fill'] = function()
  local hl = child.lua_get([[vim.api.nvim_get_hl(0, { name = 'StatuslineZoom', link = false })]])
  eq(type(hl.bg), 'number')
  eq(type(hl.fg), 'number')
end

T['in a live instance']['shows ZOOM only while the window is zoomed'] = function()
  child.lua([[
    vim.o.columns = 200
    vim.cmd('edit zoom.txt | vsplit')
  ]])
  local render = [[require('config.statusline').render()]]
  eq(child.lua_get(render):find('ZOOM', 1, true), nil)
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get(render):find('%#StatuslineZoom# ZOOM ', 1, true) ~= nil, true)
  child.type_keys('<C-w>', 'm')
  eq(child.lua_get(render):find('ZOOM', 1, true), nil)
end

T['in a live instance']['follows the WindowZoom autocmd, not the zoom module'] = function()
  child.lua([[vim.o.columns = 200; vim.cmd.edit('zoom.txt')]])
  local render = [[require('config.statusline').render()]]
  local announce = [[vim.api.nvim_exec_autocmds('User', {
    pattern = 'WindowZoom', data = { tab = vim.api.nvim_get_current_tabpage(), zoomed = %s } })]]
  child.lua(announce:format('true'))
  eq(child.lua_get(render):find('ZOOM', 1, true) ~= nil, true)
  child.lua(announce:format('false'))
  eq(child.lua_get(render):find('ZOOM', 1, true), nil)
end

T['in a live instance']['marks only the zoomed tab page'] = function()
  child.lua([[
    vim.o.columns = 200
    vim.cmd('edit zoom.txt | vsplit')
  ]])
  child.type_keys('<C-w>', 'm')
  child.lua([[vim.cmd('tabnew')]])
  eq(child.lua_get([[require('config.statusline').render()]]):find('ZOOM', 1, true), nil)
end

T['in a live instance']['hides utf-8 but shows other encodings'] = function()
  child.lua([[vim.o.columns = 200]])
  child.lua([[vim.cmd.edit('utf8.txt')]])
  local utf = child.lua_get([[require('config.statusline').render()]])
  eq(utf:find('utf-8', 1, true), nil)
  child.lua([[vim.bo.fileencoding = 'latin1']])
  local latin = child.lua_get([[require('config.statusline').render()]])
  eq(latin:find('latin1', 1, true) ~= nil, true)
end

T['in a live instance']['reports the virtual column, not the byte column'] = function()
  child.lua([[
    vim.cmd.edit('tabs.txt')
    vim.bo.expandtab = false
    vim.bo.tabstop = 8
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { '\tX' })
    vim.api.nvim_win_set_cursor(0, { 1, 1 })
  ]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  -- 'X' sits at virtual column 9 (past an 8-cell tab); its byte column is 2
  eq(rendered:find('1:9', 1, true) ~= nil, true)
  eq(rendered:find('1:2', 1, true), nil)
end

T['in a live instance']['shows the search match count while searching'] = function()
  child.lua([[
    vim.cmd.edit('search.txt')
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'foo', 'foo', 'foo' })
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    vim.o.hlsearch = true
    vim.fn.setreg('/', 'foo')
    vim.v.hlsearch = 1
  ]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('[1/3]', 1, true) ~= nil, true)
end

T['in a live instance']['accent groups take the source fg over the bar bg'] = function()
  local r = child.lua_get([[(function()
    local function get(name) return vim.api.nvim_get_hl(0, { name = name, link = false }) end
    local out = {}
    for group, source in pairs(require('config.statusline').accent_sources) do
      out[group] = { got = get(group), fg = get(source).fg, bar = get('StatusLine').bg }
    end
    return out
  end)()]])
  for group, c in pairs(r) do
    eq({ group, c.got.fg, c.got.bg }, { group, c.fg, c.bar })
  end
end

T['in a live instance']['tracks LSP progress from begin to end'] = function()
  child.lua([[vim.o.columns = 200 vim.cmd.edit('p.txt')]])
  local function fire(value)
    child.lua(([[vim.api.nvim_exec_autocmds('LspProgress', {
      data = { client_id = 999, params = { token = 't', value = %s } },
    })]]):format(value))
    return child.lua_get([[require('config.statusline').render()]])
  end
  local began = fire([[{ kind = 'begin', title = 'Indexing' }]])
  eq(began:find('lsp …', 1, true) ~= nil, true)
  local reported = fire([[{ kind = 'report', percentage = 40 }]])
  eq(reported:find('lsp 40%%', 1, true) ~= nil, true)
  -- a report without a percentage keeps the last one
  local kept = fire([[{ kind = 'report', message = 'still going' }]])
  eq(kept:find('lsp 40%%', 1, true) ~= nil, true)
  local ended = fire([[{ kind = 'end' }]])
  eq(ended:find('lsp ', 1, true), nil)
end

T['in a live instance']['forgets the progress of a detached client'] = function()
  child.lua([[
    local sl = require('config.statusline')
    sl.progress['7:a'] = { name = 'x' }
    sl.progress['7:b'] = { name = 'x' }
    sl.progress['8:a'] = { name = 'y' }
    sl.forget_client(7)
  ]])
  eq(child.lua_get([[vim.tbl_keys(require('config.statusline').progress)]]), { '8:a' })
end

T['in a live instance']['shows the mini.diff summary next to the branch'] = function()
  child.lua([[vim.o.columns = 200 vim.cmd.edit('demo.txt')]])
  child.lua([[vim.b.minidiff_summary = { add = 2, change = 0, delete = 1 }]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('%#StatuslineDiffAdd#+2%#StatusLine#', 1, true) ~= nil, true)
  eq(rendered:find('%#StatuslineDiffDelete#-1%#StatusLine#', 1, true) ~= nil, true)
end

T['in a live instance']['help windows render compact, without a branch'] = function()
  child.lua([[vim.o.columns = 200 vim.cmd.help('statusline')]])
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('help › options', 1, true) ~= nil, true)
  -- Neovim's help lives in some other checkout; its branch must not leak in
  eq(child.lua_get([[vim.b.config_branch]]), vim.NIL)
  eq(rendered:find('[RO]', 1, true), nil)
end

T['in a live instance']['quickfix uses this statusline, not the ftplugin one'] = function()
  child.lua([[
    vim.o.columns = 200
    vim.fn.setqflist({}, ' ', {
      title = 'demo list',
      items = { { filename = 'a.txt', lnum = 1, text = 'x' }, { filename = 'b.txt', lnum = 1, text = 'y' } },
    })
    vim.cmd.copen()
  ]])
  eq(child.lua_get([[vim.g.qf_disable_statusline]]), 1)
  eq(child.lua_get([[vim.api.nvim_get_option_value('statusline', { scope = 'local' })]]), '')
  local rendered = child.lua_get([[require('config.statusline').render()]])
  eq(rendered:find('quickfix › demo list [1/2]', 1, true) ~= nil, true)
end

T['in a live instance']['the directory browser shows its folder'] = function()
  child.lua([[
    vim.o.columns = 200
    local dir = vim.fn.tempname() .. '/project folder'
    vim.fn.mkdir(dir, 'p')
    vim.cmd.edit(vim.fn.fnameescape(dir))
  ]])
  local r = child.lua_get([[{
    ft = vim.bo.filetype,
    line = require('config.statusline').render(),
  }]])
  eq(r.ft, 'directory')
  eq(r.line:find('directory › project folder', 1, true) ~= nil, true)
end

return T
