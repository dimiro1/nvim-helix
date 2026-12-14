-- Generated from fnl/tests/test_plugins.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local eventually = _local_1_.eventually
local function _2_()
  local active
  local function _3_()
    local names = {}
    local sources = {}
    for _, p in ipairs(vim.pack.get(nil, {info = false})) do
      if p.active then
        table.insert(names, p.spec.name)
        table.insert(sources, p.spec.src)
      else
      end
    end
    table.sort(names)
    table.sort(sources)
    return {names = names, sources = sources}
  end
  active = child.lua_func(_3_)
  local declared
  local function _5_(spec)
    return spec.src
  end
  declared = vim.tbl_map(_5_, require("config.plugins").specs)
  table.sort(declared)
  eq(active.sources, declared)
  eq(active.names, {"Oshen.nvim", "claudecode.nvim", "flash.nvim", "fzf-lua", "melange-nvim", "mini.nvim", "nvim-treesitter", "nvim-treesitter-context", "nvim-treesitter-textobjects", "rose-pine", "vim-fugitive", "vim-repeat", "vim-surround", "which-key.nvim"})
  return nil
end
T["exactly the configured plugins are active"] = _2_
local function _6_()
  local commands
  local function _7_()
    local out = {}
    for name in pairs(vim.api.nvim_get_commands({})) do
      if vim.startswith(name, "TSContext") then
        table.insert(out, name)
      else
      end
    end
    return out
  end
  commands = child.lua_func(_7_)
  eq((#commands > 0), true)
  return nil
end
T["treesitter-context is set up"] = _6_
local function _9_()
  local versions
  local function _10_()
    local out = {}
    for _, p in ipairs(vim.pack.get()) do
      out[p.spec.name] = p.spec.version
    end
    return {ts = out["nvim-treesitter"], txo = out["nvim-treesitter-textobjects"]}
  end
  versions = child.lua_func(_10_)
  eq(versions, {ts = "main", txo = "main"})
  return nil
end
T["treesitter branches are pinned to main"] = _9_
local function _11_()
  local function _12_()
    return (vim.treesitter.language.add("go") == true)
  end
  eq(child.lua_func(_12_), true)
  return nil
end
T["installed parsers are discoverable in a clean child"] = _11_
local function _13_()
  local count
  local function _14_()
    return #vim.api.nvim_get_autocmds({group = "config.treesitter", event = "FileType"})
  end
  count = child.lua_func(_14_)
  eq(count, 1)
  return nil
end
T["the treesitter FileType hook is registered"] = _13_
local function _15_()
  local got
  local function _16_()
    local p = require("config.plugins")
    local out = {}
    for _, ft in ipairs({"go", "gomod", "java", "javascript", "javascriptreact", "typescript", "typescriptreact", "python", "lua", "fennel"}) do
      out[ft] = (p.treesitter_lang(ft) or false)
    end
    return out
  end
  got = child.lua_func(_16_)
  eq(got, {go = "go", gomod = "gomod", java = "java", javascript = "javascript", javascriptreact = "javascript", typescript = "typescript", typescriptreact = "tsx", python = "python", lua = "lua", fennel = "fennel"})
  return nil
end
T["every installed parser highlights its filetypes"] = _15_
local function _17_()
  local function _18_()
    return (require("config.plugins").treesitter_lang("markdown") == nil)
  end
  eq(child.lua_func(_18_), true)
  local function _19_()
    return (require("config.plugins").treesitter_lang("text") == nil)
  end
  eq(child.lua_func(_19_), true)
  return nil
end
T["filetypes without an installed parser are left to legacy syntax"] = _17_
local function _20_()
  local lang
  local function _21_()
    local path = (vim.fn.tempname() .. ".tsx")
    vim.fn.writefile({"export const A = () => <div />"}, path)
    vim.cmd.edit(path)
    local hl = vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()]
    return ((hl and hl.tree:lang()) or false)
  end
  lang = child.lua_func(_21_)
  eq(lang, "tsx")
  return nil
end
T["opening a typescriptreact file starts the tsx highlighter"] = _20_
local function _22_()
  for _, file in ipairs({"keymap_specs.fnl", "macros.fnlm"}) do
    child.cmd(("edit fnl/config/" .. file))
    eq(child.bo.filetype, "fennel")
    eq(child.bo.lisp, true)
    local function _23_()
      return vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()].tree:lang()
    end
    eq(child.lua_func(_23_), "fennel")
  end
  return nil
end
T["Fennel source and macro files get highlighting and Lisp indentation"] = _22_
local function _24_()
  child.type_keys("i(")
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), {"()"})
  child.type_keys(")<Esc>")
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), {"()"})
  return nil
end
T["mini.pairs inserts a closing bracket and skips over it when typed"] = _24_
local function _25_()
  local function _26_()
    return require("claudecode").state.initialized
  end
  eq(child.lua_func(_26_), true)
  local function _27_()
    return require("claudecode.terminal").defaults.provider
  end
  eq(child.lua_func(_27_), "native")
  return nil
end
T["claudecode runs Claude in the native terminal, never snacks"] = _25_
local function _28_()
  local commands
  local function _29_()
    return vim.tbl_keys(vim.api.nvim_get_commands({}))
  end
  commands = child.lua_func(_29_)
  for _, name in ipairs({"ClaudeCode", "ClaudeCodeFocus", "ClaudeCodeSend", "ClaudeCodeAdd", "ClaudeCodeTreeAdd", "ClaudeCodeDiffAccept", "ClaudeCodeDiffDeny", "ClaudeCodeStatus"}) do
    eq(vim.tbl_contains(commands, name), true, name)
  end
  return nil
end
T["claudecode commands are defined"] = _28_
local function _30_()
  local hits
  local function _31_()
    local out = {}
    for _, mode in ipairs({"n", "x", "o", "i", "t"}) do
      for _0, m in ipairs(vim.api.nvim_get_keymap(mode)) do
        if (string.find((m.rhs or ""), "ClaudeCode") or string.find((m.desc or ""), "Claude")) then
          table.insert(out, (mode .. " " .. m.lhs))
        else
        end
      end
    end
    return out
  end
  hits = child.lua_func(_31_)
  eq(hits, {})
  return nil
end
T["claudecode is reached by commands only, no mappings"] = _30_
local function _33_()
  local lock
  local function _34_()
    local cc = require("claudecode")
    local dir = require("claudecode.lockfile").lock_dir
    local path = (dir .. "/" .. cc.state.port .. ".lock")
    local data = vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
    return {dir = dir, ide = data.ideName, pid = (data.pid == vim.fn.getpid())}
  end
  lock = child.lua_func(_34_)
  eq(lock.ide, "Neovim")
  eq(lock.pid, true)
  eq(vim.startswith(lock.dir, (vim.fn.getcwd() .. "/.testenv/")), true, lock.dir)
  return nil
end
T["claudecode server starts at boot and advertises this Neovim to the CLI"] = _33_
local function _35_()
  eq(child.o.number, true)
  local function _36_()
    return require("mini.diff").config.view.style
  end
  eq(child.lua_func(_36_), "sign")
  local function _37_()
    return require("mini.diff").config.view.signs
  end
  eq(child.lua_func(_37_), {add = "\226\150\141", change = "\226\150\141", delete = "\226\150\148"})
  return nil
end
T["mini.diff draws gutter signs"] = _35_
local function _38_()
  local function _39_()
    local buf = vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, {"one", "TWO", "three", "five", "six"})
    local diff = require("mini.diff")
    vim.b[buf]["minidiff_config"] = {source = diff.gen_source.none()}
    diff.enable(buf)
    diff.set_ref_text(buf, {"one", "two", "three", "four", "five"})
    local function _40_()
      return (#(diff.get_buf_data(buf) or {}).hunks > 0)
    end
    vim.wait(2000, _40_)
    return nil
  end
  child.lua_func(_39_)
  local signs
  local function _41_()
    local out = {}
    local ns = vim.api.nvim_get_namespaces().MiniDiffViz
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {details = true})) do
      table.insert(out, {(m[2] + 1), m[4].sign_text, m[4].sign_hl_group})
    end
    local function _42_(a, b)
      return (a[1] < b[1])
    end
    table.sort(out, _42_)
    return out
  end
  signs = child.lua_func(_41_)
  eq(signs, {{2, "\226\150\141 ", "MiniDiffSignChange"}, {3, "\226\150\148 ", "MiniDiffSignDelete"}, {5, "\226\150\141 ", "MiniDiffSignAdd"}})
  return nil
end
T["mini.diff places a gutter sign for each hunk type"] = _38_
local function _43_()
  local function _44_()
    return type(require("flash").jump)
  end
  eq(child.lua_func(_44_), "function")
  local function _45_()
    return require("flash.config").labels
  end
  eq(child.lua_func(_45_), "arstneiodhgm")
  local function _46_()
    return require("flash.config").label.uppercase
  end
  eq(child.lua_func(_46_), false)
  local function _47_()
    return require("flash.config").modes.char.enabled
  end
  eq(child.lua_func(_47_), false)
  local function _48_()
    return require("flash.config").modes.search.enabled
  end
  eq(child.lua_func(_48_), false)
  return nil
end
T["flash.nvim is set up with the colemak labels and grammar modes off"] = _43_
local function _49_()
  local function _50_()
    return require("mini.indentscope").config.symbol
  end
  eq(child.lua_func(_50_), "\226\148\138")
  local function _51_()
    return type(require("mini.indentscope").config.draw.animation)
  end
  eq(child.lua_func(_51_), "function")
  local function _52_()
    return require("mini.indentscope").config.draw.animation(1, 10)
  end
  eq(child.lua_func(_52_), 0)
  return nil
end
T["the indent scope guide is the dotted vertical, drawn without animation"] = _49_
local function _53_()
  local shadowed
  local function _54_()
    local out = {}
    for _, lhs in ipairs({"[i", "]i"}) do
      if (vim.fn.maparg(lhs, "n") ~= "") then
        table.insert(out, ("n " .. lhs))
      else
      end
    end
    for _, mode in ipairs({"x", "o"}) do
      for _0, lhs in ipairs({"ii", "ai"}) do
        if (vim.fn.maparg(lhs, mode) ~= "") then
          table.insert(out, (mode .. " " .. lhs))
        else
        end
      end
    end
    return out
  end
  shadowed = child.lua_func(_54_)
  eq(shadowed, {})
  return nil
end
T["mini.indentscope is visualization only: no scope mappings"] = _53_
local function _57_()
  local shadowed
  local function _58_()
    local out = {}
    for _, mode in ipairs({"x", "o"}) do
      for _0, lhs in ipairs({"i", "a", "il", "al"}) do
        if (vim.fn.maparg(lhs, mode) ~= "") then
          table.insert(out, (mode .. " " .. lhs))
        else
        end
      end
    end
    for _, lhs in ipairs({"g[", "g]"}) do
      if (vim.fn.maparg(lhs, "n") ~= "") then
        table.insert(out, ("n " .. lhs))
      else
      end
    end
    return out
  end
  shadowed = child.lua_func(_58_)
  eq(shadowed, {})
  return nil
end
T["mini.ai leaves the i/a grammar unshadowed"] = _57_
local function _61_()
  for _, mode in ipairs({"x", "o"}) do
    local function _62_(mode0)
      return vim.fn.maparg("in", mode0, false, true).desc
    end
    eq(child.lua_func(_62_, mode), "Select child (inner) node")
    local function _63_(mode0)
      return vim.fn.maparg("an", mode0, false, true).desc
    end
    eq(child.lua_func(_63_, mode), "Select parent (outer) node")
  end
  return nil
end
T["Neovim node objects in and an keep their defaults"] = _61_
local function _64_()
  local function _65_()
    return require("mini.ai").config.custom_textobjects.m
  end
  eq(child.lua_func(_65_), {{"%b()", "%b[]", "%b{}", "%b\"\"", "%b''", "%b``"}, "^.().*().$"})
  return nil
end
T["the m textobject is the closest-surrounding-pair alternation"] = _64_
local function _66_()
  local function _67_()
    return require("fzf-lua.providers.ui_select").is_registered()
  end
  eq(child.lua_func(_67_), true)
  child.o.columns = 120
  child.o.lines = 35
  local function _68_()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    _G.browse_target = (dir .. "/desired.txt")
    local other = (dir .. "/other.txt")
    vim.fn.writefile({"first file"}, other)
    vim.fn.writefile({"second file"}, _G.browse_target)
    vim.cmd.cd(dir)
    vim.v.oldfiles = {"other.txt", "desired.txt"}
    vim.cmd("browse oldfiles")
    return nil
  end
  child.lua_func(_68_)
  local ready
  local function _69_()
    local function _70_()
      local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
      return ((vim.bo.filetype == "fzf") and (screen:find("desired.txt", 1, true) ~= nil))
    end
    return vim.wait(5000, _70_, 20)
  end
  ready = child.lua_func(_69_)
  local function _71_()
    local function _72_()
      return {filetype = vim.bo.filetype, lines = vim.api.nvim_buf_get_lines(0, 0, -1, false), messages = vim.fn.execute("messages")}
    end
    return vim.inspect(child.lua_func(_72_))
  end
  eq(ready, true, {fail_reason = _71_})
  child.type_keys("desired")
  local function _73_()
    local function _74_()
      local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
      return ((screen:find("desired", 1, true) ~= nil) and (screen:find("other.txt", 1, true) == nil))
    end
    return vim.wait(5000, _74_, 20)
  end
  eq(child.lua_func(_73_), true)
  child.type_keys("<CR>")
  local opened
  local function _75_()
    local function _76_()
      return (vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0)) == vim.uv.fs_realpath(_G.browse_target))
    end
    return vim.wait(5000, _76_, 20)
  end
  opened = child.lua_func(_75_)
  local function _77_()
    local function _78_()
      return {name = vim.api.nvim_buf_get_name(0), messages = vim.fn.execute("messages")}
    end
    return vim.inspect(child.lua_func(_78_))
  end
  eq(opened, true, {fail_reason = _77_})
  return nil
end
T["the built-in oldfiles menu uses the configured fuzzy provider"] = _66_
local function _79_()
  local resolved
  local function _80_()
    local config = require("fzf-lua.config")
    local files = config.normalize_opts({}, "files")
    return {files = files.formatter, files_fmt = (files._fmt and (type(files._fmt.to) == "function"))}
  end
  resolved = child.lua_func(_80_)
  eq(resolved, {files = "path.filename_first", files_fmt = true})
  return nil
end
T["fzf-lua pickers lead with the path tail (filename_first)"] = _79_
local function _81_()
  local km
  local function _82_()
    local km0 = require("fzf-lua.config").normalize_opts({}, "files").keymap
    return {b_down = km0.builtin["<c-d>"], b_up = km0.builtin["<c-u>"], f_down = km0.fzf["ctrl-d"], f_up = km0.fzf["ctrl-u"]}
  end
  km = child.lua_func(_82_)
  eq(km, {b_down = "preview-half-page-down", b_up = "preview-half-page-up", f_down = "preview-half-page-down", f_up = "preview-half-page-up"})
  return nil
end
T["ctrl-d/ctrl-u scroll the picker preview by half a page"] = _81_
local function _83_()
  local km
  local function _84_()
    local km0 = require("fzf-lua.config").normalize_opts({}, "files").keymap
    return {help = km0.builtin["<f1>"], page = km0.builtin["<s-down>"], abort = km0.fzf["ctrl-z"], first = km0.fzf["alt-g"], inherit_flag = ((km0.builtin[1] == nil) and (km0.fzf[1] == nil))}
  end
  km = child.lua_func(_84_)
  eq(km, {help = "toggle-help", page = "preview-page-down", abort = "abort", first = "first", inherit_flag = true})
  return nil
end
T["the preview scroll binds keep the fzf-lua defaults"] = _83_
local function _85_()
  local rendered
  local function _86_()
    local config = require("fzf-lua.config")
    local files = config.normalize_opts({}, "files")
    local out = files._fmt.to("/Users/me/DevPersonal/Saldo/competition", files, {path = require("fzf-lua.path"), utils = require("fzf-lua.utils")})
    return out:gsub("\27%[[0-9;]*m", "")
  end
  rendered = child.lua_func(_86_)
  eq(rendered, "competition\t/Users/me/DevPersonal/Saldo")
  return nil
end
T["the path tail is rendered ahead of its parent"] = _85_
local function _87_()
  local function _88_()
    return require("which-key.config").options.preset
  end
  eq(child.lua_func(_88_), "classic")
  local function _89_()
    return require("which-key.config").options.delay
  end
  eq(child.lua_func(_89_), 250)
  return nil
end
T["the infobox uses the standard wide layout and a short delay"] = _87_
local function _90_()
  local function _91_()
    local function _92_()
      local text = {}
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        local buf = vim.api.nvim_win_get_buf(win)
        if (vim.bo[buf].filetype == "wk") then
          vim.list_extend(text, vim.api.nvim_buf_get_lines(buf, 0, -1, false))
        else
        end
      end
      _G.infobox_text = table.concat(text, "\n")
      vim.api.nvim_input("<Esc>")
      return nil
    end
    vim.defer_fn(_92_, 600)
    return nil
  end
  child.lua_func(_91_)
  child.type_keys("<Space>o")
  local function _94_()
    local and_95_ = not child.is_blocked()
    if and_95_ then
      local function _96_()
        return (_G.infobox_text ~= nil)
      end
      and_95_ = child.lua_func(_96_)
    end
    return and_95_
  end
  eventually(_94_, true, 2000)
  local text
  local function _97_()
    return _G.infobox_text
  end
  text = child.lua_func(_97_)
  contains(text, "Align")
  contains(text, "Exchange")
  contains(text, "Multiply")
  contains(text, "Replace")
  contains(text, "Sort")
  contains(text, "Evaluate")
  return nil
end
T["which-key shows the text operations after Space o"] = _90_
local function _98_()
  local function _99_()
    return (vim.fn.maparg("]g", "n") ~= "")
  end
  eq(child.lua_func(_99_), true)
  local function _100_()
    return (vim.fn.maparg("[g", "n") ~= "")
  end
  eq(child.lua_func(_100_), true)
  return nil
end
T["hunk navigation uses bracket keys"] = _98_
local function _101_()
  eq(child.g.colors_name, "redshift-midnight")
  eq(child.o.background, "dark")
  return nil
end
T["the colorscheme is redshift-midnight (dark)"] = _101_
local function _102_()
  for _, name in ipairs({"redshift", "redshift-midnight", "anysphere", "modus-vivendi-deuteranopia", "rose-pine", "melange", "oshen-night", "oshen-day"}) do
    local function _103_(name0)
      return pcall(vim.cmd.colorscheme, name0)
    end
    eq(child.lua_func(_103_, name), true)
  end
  return nil
end
T["local and plugin themes provide loadable colorschemes"] = _102_
local function _104_()
  local function _105_()
    return (vim.fn.maparg("ys", "n") ~= "")
  end
  eq(child.lua_func(_105_), true)
  local function _106_()
    return (vim.fn.maparg("cs", "n") ~= "")
  end
  eq(child.lua_func(_106_), true)
  local function _107_()
    return (vim.fn.maparg("ds", "n") ~= "")
  end
  eq(child.lua_func(_107_), true)
  return nil
end
T["surround is the tpope flavor"] = _104_
return T
