-- Generated from fnl/tests/test_statusline.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local sl = require("config.statusline")
local live, child = dofile("tests/helpers/editor.lua")
local T = test.new_set()
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
T.build = test.new_set()
local function _2_()
  local file = "rate%l%#Test#.lua"
  local line = sl.build({mode_label = "NOR", color = true, branch = "topic-%c", worktree = "copy%f", file = file, dependency = "dep%p", line = 2, col = 4, width = 120})
  local result = vim.api.nvim_eval_statusline(line, {maxwidth = 120})
  local center = (file .. " (dep%p)")
  contains(result.str, "topic-%c (copy%f)")
  eq(result.str:find(center, 1, true), (math.floor(((120 - #center) / 2)) + 1))
  eq(result.width, 120)
  return nil
end
T.build["Neovim displays percent signs in names literally without moving the center"] = _2_
local function _3_()
  eq(sl.build({mode_label = "NOR", file = "main.go", line = 12, col = 4, encoding = "utf-8", line_ending = "LF", filetype = "go"}), " NOR %=main.go%=12:4  utf-8  LF  go ")
  return nil
end
T.build["renders the segment layout"] = _3_
local function _4_()
  eq(sl.build({mode_label = "NOR", branch = "main", file = "x", line = 1, col = 1}), " NOR  main %=x%=1:1 ")
  return nil
end
T.build["shows the git branch next to the mode"] = _4_
local function _5_()
  eq(sl.build({mode_label = "NOR", branch = "main", worktree = "kelowna", file = "x", line = 1, col = 1}), " NOR  main (kelowna) %=x%=1:1 ")
  eq(sl.build({mode_label = "NOR", worktree = "kelowna", file = "x", line = 1, col = 1}), " NOR %=x%=1:1 ")
  return nil
end
T.build["shows the worktree alongside the branch"] = _5_
local function _6_()
  eq(sl.build({mode_label = "INS", color = true, file = "x", line = 1, col = 1}), " %#StatuslineModeInsert# INS %#StatusLine# %=x%=%#StatuslineModeInsert# 1:1 %#StatusLine# ")
  return nil
end
T.build["paints the mode and position badges when active"] = _6_
local function _7_()
  eq(sl.build({color = true, file = "x", line = 4, col = 9}), "       %=x%=4:9 ")
  return nil
end
T.build["leaves the position uncolored without an active mode"] = _7_
local function _8_()
  eq(sl.build({mode_label = "NOR", file = "a.go", crumbs = "Type \226\128\186 method", line = 1, col = 1}), " NOR %=a.go \226\128\186 Type \226\128\186 method%=1:1 ")
  eq(sl.build({mode_label = "NOR", file = "a.go", crumbs = "", line = 1, col = 1}), " NOR %=a.go%=1:1 ")
  return nil
end
T.build["appends the breadcrumb trail to the center segment"] = _8_
local function _9_()
  local crumbs = require("config.breadcrumbs")
  local saved = crumbs.separator
  crumbs.separator = " / "
  local ok, out = pcall(sl.build, {mode_label = "NOR", file = "a.go", crumbs = "T", line = 1, col = 1})
  crumbs.separator = saved
  eq(ok, true)
  eq(out, " NOR %=a.go / T%=1:1 ")
  return nil
end
T.build["joins file and trail with the breadcrumbs separator"] = _9_
local function _10_()
  eq(sl.build({mode_label = "NOR", file = "DotenvBuilder.class", dependency = "dotenv-java-3.2.0", readonly = true, line = 1, col = 1}), " NOR %=DotenvBuilder.class (dotenv-java-3.2.0) [RO]%=1:1 ")
  return nil
end
T.build["hints the dependency a class file comes from"] = _10_
local function _11_()
  local out = sl.build({mode_label = "NOR", file = "aaa/bbb/ccc/longfilename.txt", line = 1, col = 1, width = 30})
  eq(out:find("aaa/bbb", 1, true), nil)
  contains(out, "longfilename.txt")
  return nil
end
T.build["compresses interior path directories when the window is tight"] = _11_
local function _12_()
  local out = sl.build({mode_label = "NOR", file = "aaa/bbb/ccc.txt", line = 1, col = 1, width = 120})
  contains(out, "aaa/bbb/ccc.txt")
  return nil
end
T.build["leaves the path whole when the window is wide enough"] = _12_
local function _13_()
  local long = "src/main/java/com/getsaldo/pattaya/tool/reference/ReferenceTools.java"
  local out = sl.build({mode_label = "NOR", file = long, line = 1, col = 1, width = 240})
  eq(out:find(long, 1, true), nil)
  contains(out, "ReferenceTools.java")
  return nil
end
T.build["caps a long path even when the window has room to spare"] = _13_
local function _14_()
  eq(sl.build({mode_label = "NOR", file = "a", modified = true, readonly = true, line = 1, col = 1}), " NOR %=a [+] [RO]%=1:1 ")
  return nil
end
T.build["marks modified and read-only buffers"] = _14_
local function _15_()
  eq(sl.build({mode_label = "NOR", file = "a", line = 3, col = 7, ws_errors = 3, ws_warnings = 4, errors = 1, warnings = 2}), " NOR %=a%=[E:3 W:4]  E:1 W:2  3:7 ")
  return nil
end
T.build["separates workspace and buffer diagnostics"] = _15_
local function _16_()
  eq(sl.build({mode_label = "NOR", file = "a", line = 1, col = 1, ws_errors = 3, errors = 1, warnings = 2}), " NOR %=a%=[E:3]  E:1 W:2  1:1 ")
  local out = sl.build({mode_label = "NOR", color = true, file = "a", line = 1, col = 1, ws_errors = 3, errors = 1, warnings = 2})
  contains(out, "[%#StatuslineError#E:3%#StatusLine#]")
  eq((out:find("%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#", 1, true) ~= nil), true)
  return nil
end
T.build["colors diagnostic counts on the active window"] = _16_
local function _17_()
  local out = sl.build({mode_label = "NOR", color = true, file = "a", modified = true, line = 1, col = 1})
  contains(out, "a %#StatuslineModified#[+]%#StatusLine#")
  return nil
end
T.build["colors the modified flag on the active window"] = _17_
local function _18_()
  eq(sl.build({mode_label = "NOR", branch = "main", worktree = "kelowna", diff = {add = 3, change = 1, delete = 0}, file = "x", line = 1, col = 1}), " NOR  main (kelowna) +3 ~1 %=x%=1:1 ")
  eq(sl.build({mode_label = "NOR", branch = "main", diff = {add = 0, change = 0, delete = 0}, file = "x", line = 1, col = 1}), " NOR  main %=x%=1:1 ")
  eq(sl.build({mode_label = "NOR", diff = {add = 2}, file = "x", line = 1, col = 1}), " NOR %=x%=1:1 ")
  return nil
end
T.build["shows the diff summary after the branch"] = _18_
local function _19_()
  eq(sl.build({mode_label = "NOR", file = "x", line = 1, col = 1, progress = "jdtls 45%%", search = "[1/3]"}), " NOR %=x%=jdtls 45%%  [1/3]  1:1 ")
  return nil
end
T.build["leads the right side with LSP progress"] = _19_
local function _20_()
  eq(sl.build({file = "x", line = 1, col = 1}), "       %=x%=1:1 ")
  return nil
end
T.build["blanks the mode for inactive windows"] = _20_
local function _21_()
  eq(sl.build({mode_label = "NOR", file = "mid", line = 1, col = 1, width = 40}), (" NOR" .. string.rep(" ", 14) .. "mid" .. string.rep(" ", 15) .. "1:1 "))
  return nil
end
T.build["centers the file on the window midpoint when width is known"] = _21_
local function _22_()
  eq(sl.build({mode_label = "NOR", branch = "main", file = "X", line = 1, col = 1, width = 40}), (" NOR  main" .. string.rep(" ", 9) .. "X" .. string.rep(" ", 16) .. "1:1 "))
  return nil
end
T.build["keeps the center fixed when the left segment grows"] = _22_
local function _23_()
  local out = sl.build({mode_label = "NOR", branch = "averylongbranchname", file = "filename", line = 1, col = 1, width = 20})
  contains(out, "%=")
  return nil
end
T.build["falls back to %= balancing when too narrow to center"] = _23_
local function _24_()
  local th = sl.right_min_width
  local function at(width)
    return sl.build({mode_label = "NOR", file = "x", line = 12, col = 3, encoding = "latin1", line_ending = "LF", filetype = "lua", width = width})
  end
  local function has(out, part)
    return (out:find(part, 1, true) ~= nil)
  end
  local wide = at(200)
  eq(has(wide, "latin1"), true)
  eq(has(wide, "LF"), true)
  eq(has(wide, "lua"), true)
  local narrow = at((th.line_ending - 1))
  eq(has(narrow, "LF"), false)
  eq(has(narrow, "latin1"), true)
  eq(has(narrow, "lua"), true)
  local narrower = at((th.encoding - 1))
  eq(has(narrower, "LF"), false)
  eq(has(narrower, "latin1"), false)
  eq(has(narrower, "lua"), true)
  local tiny = at((th.filetype - 1))
  eq(has(tiny, "lua"), false)
  eq(has(tiny, "12:3"), true)
  return nil
end
T.build["sheds the metadata tail as the window narrows"] = _24_
local function _25_()
  eq(sl.build({mode_label = "NOR", special = "help \226\128\186 options", branch = "main", file = "ignored", errors = 1, line = 9, col = 9, filetype = "help"}), " NOR %=help \226\128\186 options%= ")
  return nil
end
T.build["renders a compact layout for special windows"] = _25_
local function _26_()
  eq(sl.build({mode_label = "NOR", special = "git", width = 21}), (" NOR" .. string.rep(" ", 5) .. "git" .. string.rep(" ", 8) .. " "))
  return nil
end
T.build["centers the compact label on the window"] = _26_
local function _27_()
  eq(sl.build({mode_label = "NOR", zoomed = true, branch = "main", file = "x", line = 1, col = 1}), " NOR ZOOM  main %=x%=1:1 ")
  return nil
end
T.build["marks a zoomed window beside the mode"] = _27_
local function _28_()
  eq(sl.build({mode_label = "NOR", color = true, zoomed = true, file = "x", line = 1, col = 1}), (" %#StatuslineModeNormal# NOR %#StatusLine# %#StatuslineZoom# ZOOM %#StatusLine# %=x%=" .. "%#StatuslineModeNormal# 1:1 %#StatusLine# "))
  return nil
end
T.build["paints the zoom badge when active"] = _28_
local function _29_()
  eq(sl.build({zoomed = true, file = "x", line = 1, col = 1}), "       ZOOM %=x%=1:1 ")
  return nil
end
T.build["keeps the zoom mark on inactive windows"] = _29_
local function _30_()
  eq(sl.build({mode_label = "TRM", zoomed = true, special = "terminal \226\128\186 zsh"}), " TRM ZOOM %=terminal \226\128\186 zsh%= ")
  return nil
end
T.build["marks a zoomed special window"] = _30_
local function _31_()
  eq(string.find(sl.build({mode_label = "NOR", file = "x", line = 1, col = 1}), "ZOOM", 1, true), nil)
  return nil
end
T.build["leaves the zoom mark off by default"] = _31_
T.special_label = test.new_set()
local function _32_()
  eq(sl.special_label({buftype = "", filetype = "lua", name = "/x/a.lua"}), nil)
  return nil
end
T.special_label["is nil for a plain file buffer"] = _32_
local function _33_()
  eq(sl.special_label({buftype = "help", filetype = "help", name = "/rt/doc/options.txt"}), "help \226\128\186 options")
  return nil
end
T.special_label["names the help topic"] = _33_
local function _34_()
  eq(sl.special_label({buftype = "quickfix", filetype = "qf", name = "", list = {title = " :grep foo ", idx = 3, size = 12, loc = false}}), "quickfix \226\128\186 :grep foo [3/12]")
  return nil
end
T.special_label["titles a quickfix list with the cursor entry"] = _34_
local function _35_()
  eq(sl.special_label({buftype = "quickfix", filetype = "qf", name = "", list = {loc = true, title = "", idx = 0, size = 0}}), "location")
  return nil
end
T.special_label["distinguishes location lists and empty lists"] = _35_
local function _36_()
  eq(sl.special_label({buftype = "terminal", filetype = "", name = "term://~/x//4242:/bin/zsh"}), "terminal \226\128\186 zsh")
  eq(sl.special_label({buftype = "terminal", filetype = "", name = "term://~//1:/bin/zsh", title = "claude"}), "terminal \226\128\186 claude")
  return nil
end
T.special_label["names the terminal program"] = _36_
local function _37_()
  eq(sl.special_label({buftype = "nowrite", filetype = "directory", name = "/home/u/proj"}), "directory \226\128\186 proj")
  eq(sl.special_label({buftype = "nowrite", filetype = "fugitive", name = "f"}), "git")
  return nil
end
T.special_label["lets a filetype override beat the buftype rule"] = _37_
local function _38_()
  eq(sl.special_label({buftype = "nofile", filetype = "someplugin", name = "x"}), "someplugin")
  eq(sl.special_label({buftype = "nofile", filetype = "", name = ""}), "[scratch]")
  return nil
end
T.special_label["falls back to the filetype for unlisted non-file buffers"] = _38_
local function _39_()
  eq(sl.special_label({buftype = "quickfix", filetype = "qf", name = "", list = {title = ":grep 100%", idx = 1, size = 1}}), "quickfix \226\128\186 :grep 100%% [1/1]")
  return nil
end
T.special_label["escapes percent signs"] = _39_
T.terminal_title = test.new_set()
local function _40_()
  eq(sl.terminal_title(nil, "term://~/proj//99:/opt/bin/lazygit --flag"), "lazygit")
  eq(sl.terminal_title("", "term://~//1:zsh"), "zsh")
  return nil
end
T.terminal_title["reduces a term:// name to the command basename"] = _40_
local function _41_()
  eq(sl.terminal_title("~/proj", "term://~//1:/bin/zsh"), "~/proj")
  return nil
end
T.terminal_title["keeps a program-set title"] = _41_
local special_kinds = test.new_set()
T["special kinds"] = special_kinds
local function _42_()
  for _, ft in ipairs({"directory", "fugitive", "fugitiveblame", "checkhealth"}) do
    eq({ft, type(sl.filetype_kinds[ft])}, {ft, "function"})
  end
  for _, bt in ipairs({"help", "quickfix", "terminal"}) do
    eq({bt, type(sl.buftype_kinds[bt])}, {bt, "function"})
  end
  return nil
end
special_kinds["cover the windows this config opens"] = _42_
T.file_label = test.new_set()
local function _43_()
  eq(sl.file_label(""), "[scratch]")
  return nil
end
T.file_label["labels a nameless buffer as scratch"] = _43_
local function _44_()
  eq(sl.file_label("/nonexistent/dir/main.go"), "/nonexistent/dir/main.go")
  return nil
end
T.file_label["passes plain paths through fnamemodify"] = _44_
local function _45_()
  eq(sl.file_label("jdt://contents/java.base/java.lang/String.class?=demo/\\/modules"), "String.class")
  eq(sl.file_label("jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class?=x=/maven.scope=/compile"), "DotenvBuilder.class")
  return nil
end
T.file_label["reduces a jdtls class-file uri to the class name"] = _45_
local function _46_()
  for name, label in pairs({[""] = "[scratch]", ["jdt://contents/a.jar/p/Q.class?=x"] = "Q.class", ["fugitive://repo/.git//0/f.lua"] = "f.lua"}) do
    eq(sl.file_label(name), label, name)
  end
  return nil
end
T.file_label["shortens nameless and uri buffers to their last segment"] = _46_
T.short_name = test.new_set()
local function _47_()
  eq(sl.short_name("/home/u/proj/two.txt"), "two.txt")
  eq(sl.short_name("C:\\proj\\two.txt"), "two.txt")
  return nil
end
T.short_name["takes the basename of a plain path"] = _47_
local function _48_()
  eq(sl.short_name(""), "[scratch]")
  return nil
end
T.short_name["labels a nameless buffer as scratch"] = _48_
local function _49_()
  eq(sl.short_name("jdt://contents/java.base/java.lang/String.class?=demo/\\/modules"), "String.class")
  eq(sl.short_name("jdt://contents/jackson-databind.jar/com.fasterxml.jackson.databind/ObjectMapper.class?=x"), "ObjectMapper.class")
  return nil
end
T.short_name["drops a uri query before taking the last segment"] = _49_
T.initial = test.new_set()
local function _50_()
  eq(sl.initial("src"), "s")
  eq(sl.initial("reference"), "r")
  return nil
end
T.initial["takes the first letter of a component"] = _50_
local function _51_()
  eq(sl.initial(".config"), ".c")
  eq(sl.initial(".git"), ".g")
  return nil
end
T.initial["keeps a leading dot for dotfiles"] = _51_
T.fit_path = test.new_set()
local function _52_()
  eq(sl.fit_path("\230\151\165\230\156\172/alpha/\231\149\140.go", 14), "\230\151\165/alpha/\231\149\140.go")
  eq(sl.fit_path("\230\151\165\230\156\172/alpha/\231\149\140.go", 13), "\230\151\165/a/\231\149\140.go")
  return nil
end
T.fit_path["abbreviates wide directory names by display cells"] = _52_
local function _53_()
  eq(sl.fit_path("src/main/Foo.java", 100), "src/main/Foo.java")
  return nil
end
T.fit_path["leaves a path that fits whole"] = _53_
local function _54_()
  eq(sl.fit_path("src/main/java/Foo.java", 20), "s/main/java/Foo.java")
  eq(sl.fit_path("src/main/java/Foo.java", 14), "s/m/j/Foo.java")
  return nil
end
T.fit_path["shortens interior dirs leftmost first until it fits"] = _54_
local function _55_()
  eq(sl.fit_path("a/b/VeryLongName.java", 1), "a/b/VeryLongName.java")
  return nil
end
T.fit_path["never abbreviates the file name"] = _55_
local function _56_()
  eq(sl.fit_path("a/b/c", 0), "a/b/c")
  return nil
end
T.fit_path["returns the path unchanged for an unusable budget"] = _56_
T.dependency_hint = test.new_set()
local function _57_()
  eq(sl.dependency_hint("/home/u/proj/Main.java"), nil)
  eq(sl.dependency_hint(""), nil)
  return nil
end
T.dependency_hint["is nil for ordinary files"] = _57_
local function _58_()
  eq(sl.dependency_hint(("jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class" .. "?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile")), "dotenv-java-3.2.0")
  eq(sl.dependency_hint("jdt://contents/x/p/C.class?=demo/=maven.artifactId=/dotenv-java=/maven.scope=/compile"), "dotenv-java")
  return nil
end
T.dependency_hint["reads the maven coordinates as a jar-style name"] = _58_
local function _59_()
  eq(sl.dependency_hint("jdt://contents/java.base/java.lang/String.class?=demo/\\/modules"), "java.base")
  return nil
end
T.dependency_hint["falls back to the container segment"] = _59_
T.display_width = test.new_set()
local function _60_()
  eq(sl.display_width("%#StatuslineModeInsert# INS %#StatusLine#"), 5)
  eq(sl.display_width(" NOR  main"), 10)
  return nil
end
T.display_width["ignores highlight-group escapes"] = _60_
local function _61_()
  eq(sl.display_width("jdtls 45%%"), 9)
  return nil
end
T.display_width["counts an escaped percent as one cell"] = _61_
local function _62_()
  eq(sl.display_width("a \226\128\186 b"), 5)
  return nil
end
T.display_width["counts multibyte glyphs by display cells"] = _62_
T.diag_segment = test.new_set()
local function _63_()
  eq(sl.diag_segment(0, 0), "")
  eq(sl.diag_segment(nil, nil), "")
  eq(sl.diag_segment(2, 0), "E:2")
  eq(sl.diag_segment(nil, 3), "W:3")
  eq(sl.diag_segment(1, 2), "E:1 W:2")
  return nil
end
T.diag_segment["omits zero counts"] = _63_
local function _64_()
  eq(sl.diag_segment(1, 2, true), "%#StatuslineError#E:1%#StatusLine# %#StatuslineWarn#W:2%#StatusLine#")
  eq(sl.diag_segment(0, 0, true), "")
  return nil
end
T.diag_segment["wraps each count in its severity group when colored"] = _64_
T.tint = test.new_set()
local function _65_()
  eq(sl.tint("x", "G", true), "%#G#x%#StatusLine#")
  eq(sl.tint("x", "G", false), "x")
  return nil
end
T.tint["wraps text and returns to the bar base"] = _65_
T.diff_segment = test.new_set()
local function _66_()
  eq(sl.diff_segment({add = 3, change = 1, delete = 2}), "+3 ~1 -2")
  eq(sl.diff_segment({add = 0, change = 0, delete = 4}), "-4")
  return nil
end
T.diff_segment["formats non-zero counts in add/change/delete order"] = _66_
local function _67_()
  eq(sl.diff_segment(nil), "")
  eq(sl.diff_segment({source_name = "git"}), "")
  return nil
end
T.diff_segment["is empty without a summary or changes"] = _67_
local function _68_()
  eq(sl.diff_segment({add = 1, change = 2, delete = 3}, true), ("%#StatuslineDiffAdd#+1%#StatusLine# %#StatuslineDiffChange#~2%#StatusLine#" .. " %#StatuslineDiffDelete#-3%#StatusLine#"))
  return nil
end
T.diff_segment["colors each count like the gutter signs"] = _68_
T.progress_segment = test.new_set()
local function _69_()
  eq(sl.progress_segment({}), "")
  eq(sl.progress_segment(nil), "")
  return nil
end
T.progress_segment["is empty when idle"] = _69_
local function _70_()
  eq(sl.progress_segment({{name = "jdtls", percentage = 45}}), "jdtls 45%%")
  return nil
end
T.progress_segment["shows the client and an escaped percentage"] = _70_
local function _71_()
  eq(sl.progress_segment({{name = "gopls"}}), "gopls \226\128\166")
  return nil
end
T.progress_segment["shows an ellipsis before a percentage arrives"] = _71_
local function _72_()
  eq(sl.progress_segment({{name = "jdtls", percentage = 10}, {name = "jdtls"}, {name = "gopls"}}), "jdtls 10%% +2")
  return nil
end
T.progress_segment["counts the other running tokens"] = _72_
local accent_sources = test.new_set()
T["accent sources"] = accent_sources
local function _73_()
  for _, group in ipairs({"StatuslineError", "StatuslineWarn", "StatuslineModified", "StatuslineDiffAdd", "StatuslineDiffChange", "StatuslineDiffDelete"}) do
    eq(type(sl.accent_sources[group]), "string")
  end
  return nil
end
accent_sources["every tinted group has a fill source"] = _73_
local function _74_()
  eq({sl.accent_sources.StatuslineDiffAdd, sl.accent_sources.StatuslineDiffChange, sl.accent_sources.StatuslineDiffDelete}, {"Added", "Changed", "Removed"})
  return nil
end
accent_sources["diff counts use the diff text colors, not the gutter signs"] = _74_
T.encoding_label = test.new_set()
local function _75_()
  eq(sl.encoding_label("utf-8", "utf-8"), nil)
  eq(sl.encoding_label("", "utf-8"), nil)
  return nil
end
T.encoding_label["hides the unremarkable utf-8"] = _75_
local function _76_()
  eq(sl.encoding_label("latin1", "utf-8"), "latin1")
  eq(sl.encoding_label("", "latin1"), "latin1")
  return nil
end
T.encoding_label["shows other encodings"] = _76_
T.search_segment = test.new_set()
local function _77_()
  eq(sl.search_segment(3, 12), "[3/12]")
  eq(sl.search_segment(0, 5), "[0/5]")
  return nil
end
T.search_segment["formats the active match position"] = _77_
local function _78_()
  eq(sl.search_segment(0, 0), "")
  eq(sl.search_segment(nil, nil), "")
  eq(sl.search_segment(1, 0), "")
  return nil
end
T.search_segment["is empty without matches"] = _78_
T.parse_head = test.new_set()
local function _79_()
  eq(sl.parse_head("ref: refs/heads/main"), "main")
  eq(sl.parse_head("ref: refs/heads/feature/picker-polish"), "feature/picker-polish")
  return nil
end
T.parse_head["extracts branch names"] = _79_
local function _80_()
  eq(sl.parse_head("abc123def4567890abc123def4567890abc123de"), "abc123d")
  return nil
end
T.parse_head["short-hashes detached heads"] = _80_
local function _81_()
  eq(sl.parse_head(nil), nil)
  eq(sl.parse_head(""), nil)
  return nil
end
T.parse_head["handles missing content"] = _81_
local mode_labels = test.new_set()
T["mode labels"] = mode_labels
local function _82_()
  eq(sl.mode_labels.n, "NOR")
  eq(sl.mode_labels.i, "INS")
  eq(sl.mode_labels.v, "VIS")
  eq(sl.mode_labels.V, "VIS")
  eq(sl.mode_labels["\22"], "VIS")
  eq(sl.mode_labels.R, "REP")
  eq(sl.mode_labels.c, "CMD")
  eq(sl.mode_labels.r, "PMT")
  eq(sl.mode_labels["!"], "SHL")
  eq(sl.mode_labels.t, "TRM")
  return nil
end
mode_labels["map vim modes to three-letter abbreviations"] = _82_
local function _83_()
  local seen = {}
  for _, label in pairs(sl.mode_labels) do
    seen[label] = true
  end
  for label in pairs(seen) do
    eq((sl.mode_groups[label] ~= nil), true, ("missing group for " .. label))
  end
  return nil
end
mode_labels["every label has a highlight group"] = _83_
local function _84_()
  for _, group in pairs(sl.mode_groups) do
    eq((sl.mode_sources[group] ~= nil), true, ("missing source for " .. group))
  end
  return nil
end
mode_labels["every group has a fill source"] = _84_
local function _85_()
  for group in pairs(sl.badge_sources) do
    eq(sl.mode_sources[group], nil)
  end
  return nil
end
mode_labels["badge groups never collide with mode groups"] = _85_
T.ink = test.new_set()
local function _86_()
  eq(sl.ink(16777215), 0)
  eq(sl.ink(0), 16777215)
  eq(sl.ink(65280), 0)
  eq(sl.ink(255), 16777215)
  return nil
end
T.ink["picks black on light fills, white on dark"] = _86_
local function standalone()
  child.restart({"-u", "NONE", "-n"})
  local function _87_()
    vim.opt.runtimepath:prepend(".")
    _G.sl = require("config.statusline")
    _G.sl.setup()
    return _G.sl.setup()
  end
  return child.lua_func(_87_)
end
T.standalone = test.new_set({hooks = {pre_case = standalone, post_once = child.stop}})
local function _88_()
  local function _89_()
    for _, name in ipairs({"first", "second"}) do
      local root = (vim.fn.tempname() .. "/" .. name)
      vim.fn.mkdir((root .. "/.git"), "p")
      vim.fn.writefile({("ref: refs/heads/" .. name .. "-topic")}, (root .. "/.git/HEAD"))
      vim.api.nvim_buf_set_name(0, (root .. "/example.txt"))
      assert((vim.b.config_branch == (name .. "-topic")))
      assert((vim.b.config_worktree == name))
    end
    assert(string.find(_G.sl.render(), "second-topic (second)", 1, true))
    assert((not package.loaded["config.worktrees"] and not package.loaded["config.zoom"]))
    return nil
  end
  child.lua_func(_89_)
  return nil
end
T.standalone["a renamed buffer follows its new repository without workspace plugins"] = _88_
local function _90_()
  local function _91_()
    vim.o.columns = 180
    vim.b.config_branch = "cached"
    vim.b.config_worktree = "checkout"
    _G.sl.track_progress({client_id = 88, params = {token = "build", value = {kind = "begin", percentage = 0}}})
    local function unexpected()
      return error("unexpected work during redraw")
    end
    local git = require("config.git")
    local layout = require("config.statusline.layout")
    local format = layout.progress_segment
    vim.fs.root = unexpected
    git.branch = unexpected
    rawset(vim, "system", unexpected)
    rawset(vim.fn, "readfile", unexpected)
    layout.progress_segment = unexpected
    for _ = 1, 3 do
      local line = _G.sl.render()
      assert(line:find("cached (checkout)", 1, true))
      assert(line:find("lsp 0%%", 1, true))
    end
    layout.progress_segment = format
    _G.sl.forget_client(88)
    assert(not string.find(_G.sl.render(), "lsp ", 1, true))
    return nil
  end
  child.lua_func(_91_)
  return nil
end
T.standalone["redraws use cached repository data and progress"] = _90_
local function _92_()
  local function _93_()
    local api = vim.api
    assert((#api.nvim_get_autocmds({group = "config.statusline.modes"}) == 1))
    assert((#api.nvim_get_autocmds({group = "config.statusline"}) == 4))
    assert((#api.nvim_get_autocmds({group = "config.statusline.redraw"}) == 4))
    vim.cmd.tabnew()
    local tab = api.nvim_get_current_tabpage()
    local function announce(zoomed)
      api.nvim_exec_autocmds("User", {pattern = "WindowZoom", data = {tab = tab, zoomed = zoomed}})
      return nil
    end
    announce(true)
    _G.sl.setup()
    assert(string.find(_G.sl.render(), "ZOOM", 1, true))
    vim.cmd.tabclose()
    announce(false)
    assert(not string.find(_G.sl.render(), "ZOOM", 1, true))
    return nil
  end
  child.lua_func(_93_)
  return nil
end
T.standalone["setup keeps one set of hooks and accepts a closed zoom tab"] = _92_
T["in a live instance"] = live
local function render()
  local function _94_()
    return require("config.statusline").render()
  end
  return child.lua_func(_94_)
end
local function _95_()
  eq(child.o.statusline, "%{%v:lua.require'config.statusline'.render()%}")
  return nil
end
live["the statusline option points at render"] = _95_
local function _96_()
  child.o.columns = 200
  local function _97_()
    vim.cmd.edit("demo.txt")
    return nil
  end
  child.lua_func(_97_)
  local rendered = render()
  contains(rendered, "NOR")
  contains(rendered, "demo.txt")
  contains(rendered, "1:1")
  contains(rendered, "LF")
  return nil
end
live["render produces the expected look"] = _96_
local function _98_()
  child.o.columns = 200
  local function _99_()
    local buf = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(buf, ("jdt://contents/dotenv-java/io.github.cdimascio.dotenv/DotenvBuilder.class" .. "?=demo/=maven.artifactId=/dotenv-java=/maven.version=/3.2.0=/maven.scope=/compile"))
    vim.api.nvim_set_current_buf(buf)
    return nil
  end
  child.lua_func(_99_)
  local rendered = render()
  contains(rendered, "DotenvBuilder.class")
  contains(rendered, "(dotenv-java-3.2.0)")
  eq(rendered:find("maven", 1, true), nil)
  return nil
end
live["renders a jdt:// class file as its class name"] = _98_
local function _100_()
  local function _101_()
    vim.o.columns = 60
    vim.cmd.edit("alpha/bravo/charlie/delta/echo/ReallyLongFileName.java")
    return nil
  end
  child.lua_func(_101_)
  local rendered = render()
  contains(rendered, "ReallyLongFileName.java")
  eq(rendered:find("alpha/bravo", 1, true), nil)
  return nil
end
live["compresses a long path when the window is narrow"] = _100_
local function _102_()
  local function _103_()
    vim.cmd.edit("demo.txt")
    return nil
  end
  child.lua_func(_103_)
  local branch
  local function _104_()
    return vim.b.config_branch
  end
  branch = child.lua_func(_104_)
  eq(type(branch), "string")
  eq((#branch > 0), true)
  return nil
end
live["the branch is cached for repo buffers"] = _102_
local function _105_()
  local function _106_()
    vim.cmd.edit("demo.txt")
    return nil
  end
  child.lua_func(_106_)
  local result
  local function _107_()
    local root = vim.fs.root(assert(vim.uv.cwd()), ".git")
    return {got = vim.b.config_worktree, want = vim.fs.basename(root)}
  end
  result = child.lua_func(_107_)
  eq(result.got, result.want)
  eq((#result.got > 0), true)
  return nil
end
live["the worktree name is cached alongside the branch"] = _105_
local function _108_()
  for _, group in pairs(sl.mode_groups) do
    local function _109_(group0)
      return vim.fn.hlexists(group0)
    end
    eq(child.lua_func(_109_, group), 1)
  end
  return nil
end
live["mode highlight groups are defined"] = _108_
local function _110_()
  child.o.columns = 200
  local function _111_()
    vim.cmd.edit("centerme.txt")
    return nil
  end
  child.lua_func(_111_)
  local m
  local function _112_()
    local line = require("config.statusline").render()
    local ev = vim.api.nvim_eval_statusline(line, {winid = 0, maxwidth = vim.o.columns})
    local s, e = ev.str:find("centerme.txt", 1, true)
    return {mid = ((s + e) / 2), half = (ev.width / 2), balanced = (line:find("%=", 1, true) ~= nil)}
  end
  m = child.lua_func(_112_)
  eq(m.balanced, false)
  eq((math.abs((m.mid - m.half)) <= 2), true)
  return nil
end
live["centers the file name on the window"] = _110_
local function _113_()
  local hl
  local function _114_()
    return vim.api.nvim_get_hl(0, {name = "StatuslineModeNormal", link = false})
  end
  hl = child.lua_func(_114_)
  eq(type(hl.bg), "number")
  eq(type(hl.fg), "number")
  return nil
end
live["mode badges carry a resolved fill"] = _113_
local function _115_()
  local hl
  local function _116_()
    return vim.api.nvim_get_hl(0, {name = "StatuslineZoom", link = false})
  end
  hl = child.lua_func(_116_)
  eq(type(hl.bg), "number")
  eq(type(hl.fg), "number")
  return nil
end
live["the zoom badge carries a resolved fill"] = _115_
local function _117_()
  local function _118_()
    vim.o.columns = 200
    vim.cmd("edit zoom.txt | vsplit")
    return nil
  end
  child.lua_func(_118_)
  eq(string.find(render(), "ZOOM", 1, true), nil)
  child.type_keys("<C-w>", "m")
  contains(render(), "%#StatuslineZoom# ZOOM ")
  child.type_keys("<C-w>", "m")
  eq(string.find(render(), "ZOOM", 1, true), nil)
  return nil
end
live["shows ZOOM only while the window is zoomed"] = _117_
local function _119_()
  local function _120_()
    vim.o.columns = 200
    vim.cmd.edit("zoom.txt")
    return nil
  end
  child.lua_func(_120_)
  local function announce(zoomed)
    local function _121_(enabled)
      vim.api.nvim_exec_autocmds("User", {pattern = "WindowZoom", data = {tab = vim.api.nvim_get_current_tabpage(), zoomed = enabled}})
      return nil
    end
    child.lua_func(_121_, zoomed)
    return nil
  end
  announce(true)
  contains(render(), "ZOOM")
  announce(false)
  eq(string.find(render(), "ZOOM", 1, true), nil)
  return nil
end
live["follows the WindowZoom autocmd, not the zoom module"] = _119_
local function _122_()
  local function _123_()
    vim.o.columns = 200
    vim.cmd("edit zoom.txt | vsplit")
    return nil
  end
  child.lua_func(_123_)
  child.type_keys("<C-w>", "m")
  child.cmd("tabnew")
  eq(string.find(render(), "ZOOM", 1, true), nil)
  return nil
end
live["marks only the zoomed tab page"] = _122_
local function _124_()
  child.o.columns = 200
  local function _125_()
    vim.cmd.edit("utf8.txt")
    return nil
  end
  child.lua_func(_125_)
  local utf = render()
  eq(utf:find("utf-8", 1, true), nil)
  child.bo.fileencoding = "latin1"
  local latin = render()
  contains(latin, "latin1")
  return nil
end
live["hides utf-8 but shows other encodings"] = _124_
local function _126_()
  local function _127_()
    vim.cmd.edit("tabs.txt")
    vim.bo.expandtab = false
    vim.bo.tabstop = 8
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"\tX"})
    vim.api.nvim_win_set_cursor(0, {1, 1})
    return nil
  end
  child.lua_func(_127_)
  local rendered = render()
  contains(rendered, "1:9")
  eq(rendered:find("1:2", 1, true), nil)
  return nil
end
live["reports the virtual column, not the byte column"] = _126_
local function _128_()
  local function _129_()
    vim.cmd.edit("search.txt")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"foo", "foo", "foo"})
    vim.api.nvim_win_set_cursor(0, {1, 0})
    vim.o.hlsearch = true
    vim.fn.setreg("/", "foo")
    vim.v.hlsearch = 1
    return nil
  end
  child.lua_func(_129_)
  local rendered = render()
  contains(rendered, "[1/3]")
  return nil
end
live["shows the search match count while searching"] = _128_
local function _130_()
  local r
  local function _131_()
    local function get(name)
      return vim.api.nvim_get_hl(0, {name = name, link = false})
    end
    local out = {}
    for group, source in pairs(require("config.statusline").accent_sources) do
      out[group] = {got = get(group), fg = get(source).fg, bar = get("StatusLine").bg}
    end
    return out
  end
  r = child.lua_func(_131_)
  for group, c in pairs(r) do
    eq({group, c.got.fg, c.got.bg}, {group, c.fg, c.bar})
  end
  return nil
end
live["accent groups take the source fg over the bar bg"] = _130_
local function _132_()
  local function _133_()
    vim.o.columns = 200
    vim.cmd.edit("p.txt")
    return nil
  end
  child.lua_func(_133_)
  local function fire(value)
    local function _134_(progress)
      vim.api.nvim_exec_autocmds("LspProgress", {data = {client_id = 999, params = {token = "t", value = progress}}})
      return nil
    end
    child.lua_func(_134_, value)
    return render()
  end
  local began = fire({kind = "begin", title = "Indexing"})
  contains(began, "lsp \226\128\166")
  local reported = fire({kind = "report", percentage = 40})
  contains(reported, "lsp 40%%")
  local kept = fire({kind = "report", message = "still going"})
  contains(kept, "lsp 40%%")
  local ended = fire({kind = "end"})
  eq(ended:find("lsp ", 1, true), nil)
  return nil
end
live["tracks LSP progress from begin to end"] = _132_
local function _135_()
  local function _136_()
    local sl0 = require("config.statusline")
    sl0.progress["7:a"] = {name = "x"}
    sl0.progress["7:b"] = {name = "x"}
    sl0.progress["8:a"] = {name = "y"}
    sl0.forget_client(7)
    return nil
  end
  child.lua_func(_136_)
  local function _137_()
    return vim.tbl_keys(require("config.statusline").progress)
  end
  eq(child.lua_func(_137_), {"8:a"})
  return nil
end
live["forgets the progress of a detached client"] = _135_
local function _138_()
  local function _139_()
    vim.o.columns = 200
    vim.cmd.edit("demo.txt")
    return nil
  end
  child.lua_func(_139_)
  local function _140_()
    vim.b.minidiff_summary = {add = 2, change = 0, delete = 1}
    return nil
  end
  child.lua_func(_140_)
  local rendered = render()
  contains(rendered, "%#StatuslineDiffAdd#+2%#StatusLine#")
  eq((rendered:find("%#StatuslineDiffDelete#-1%#StatusLine#", 1, true) ~= nil), true)
  return nil
end
live["shows the mini.diff summary next to the branch"] = _138_
local function _141_()
  local function _142_()
    vim.o.columns = 200
    vim.cmd.help("statusline")
    return nil
  end
  child.lua_func(_142_)
  local rendered = render()
  contains(rendered, "help \226\128\186 options")
  local function _143_()
    return vim.b.config_branch
  end
  eq(child.lua_func(_143_), vim.NIL)
  eq(rendered:find("[RO]", 1, true), nil)
  return nil
end
live["help windows render compact, without a branch"] = _141_
local function _144_()
  local function _145_()
    vim.o.columns = 200
    vim.fn.setqflist({}, " ", {title = "demo list", items = {{filename = "a.txt", lnum = 1, text = "x"}, {filename = "b.txt", lnum = 1, text = "y"}}})
    vim.cmd.copen()
    return nil
  end
  child.lua_func(_145_)
  eq(child.g.qf_disable_statusline, 1)
  local function _146_()
    return vim.api.nvim_get_option_value("statusline", {scope = "local"})
  end
  eq(child.lua_func(_146_), "")
  local rendered = render()
  contains(rendered, "quickfix \226\128\186 demo list [1/2]")
  return nil
end
live["quickfix uses this statusline, not the ftplugin one"] = _144_
local function _147_()
  local function _148_()
    vim.o.columns = 200
    local dir = (vim.fn.tempname() .. "/project folder")
    vim.fn.mkdir(dir, "p")
    vim.cmd.edit(vim.fn.fnameescape(dir))
    return nil
  end
  child.lua_func(_148_)
  local r
  local function _149_()
    return {ft = vim.bo.filetype, line = require("config.statusline").render()}
  end
  r = child.lua_func(_149_)
  eq(r.ft, "directory")
  contains(r.line, "directory \226\128\186 project folder")
  return nil
end
live["the directory browser shows its folder"] = _147_
return T
