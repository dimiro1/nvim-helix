-- Generated from fnl/tests/test_modus_palettes.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local gen = dofile("scripts/modus_palettes.lua")
local T = test.new_set()
local eq = test.expect.equality
T.reader = test.new_set()
local function _1_()
  eq(gen.read_all("(a \"b \\\"c\\\"\" '(d e)) `f"), {{{sym = "a"}, {str = "b \"c\""}, {{sym = "quote"}, {{sym = "d"}, {sym = "e"}}}}, {{sym = "quote"}, {sym = "f"}}})
  return nil
end
T.reader["reads lists, symbols, strings, and quotes"] = _1_
local function _2_()
  eq(gen.read_all("(a ?\\( ?) ; (not a form\n b) ;; tail"), {{{sym = "a"}, {sym = "?char"}, {sym = "?char"}, {sym = "b"}}})
  return nil
end
T.reader["skips comments and character literals without derailing"] = _2_
local function _3_()
  eq(gen.read_all("(,@names \"a; (b) \\\\ c\" foo\\ bar) ; tail"), {{{{sym = "quote"}, {sym = "names"}}, {str = "a; (b) \\ c"}, {sym = "foo\\ bar"}}})
  return nil
end
T.reader["keeps splices as data and preserves punctuation inside strings"] = _3_
local function _4_()
  for _, text in ipairs({"(a) (b", "(a))", "(a) \"unfinished", "'"}) do
    local ok, err = pcall(gen.read_all, text)
    eq(ok, false, text)
    eq((string.find(tostring(err), "invalid or incomplete Elisp form", 1, true) ~= nil), true, text)
  end
  return nil
end
T.reader["rejects incomplete or unmatched forms instead of returning partial palettes"] = _4_
local function _5_()
  local consts = gen.defconsts("\n        (defun f () (mapc #'disable-theme [a b]) ,@x)\n        (defconst p '((bg-main \"#ffffff\") (fg-main bg-main)) \"Doc.\")\n        (defvar q 1)")
  eq(vim.tbl_keys(consts), {"p"})
  eq(gen.evaluate(consts.p, {}), {{"bg-main", {hex = "#ffffff"}}, {"fg-main", {ref = "bg-main"}}})
  return nil
end
T.reader["finds defconst values among code it cannot evaluate"] = _5_
local color = test.new_set()
T["color math"] = color
local function _6_()
  local examples = {{"#ff6f60", -5, "#ff5f4e"}, {"#44cc44", 10, "#57d157"}, {"#000000", 5, "#0c0c0c"}, {"#242424", 20, "#505050"}, {"#242424", 5, "#2f2f2f"}, {"#ededed", -8, "#dadada"}, {"#eedd82", -60, "#827011"}, {"#8ac6f2", 40, "#b9ddf8"}}
  for _, _7_ in ipairs(examples) do
    local hex = _7_[1]
    local amount = _7_[2]
    local expected = _7_[3]
    eq(gen.adjust(hex, amount), expected, (hex .. " " .. amount))
  end
  return nil
end
color["adjust matches Emacs color.el"] = _6_
local function _8_()
  eq(gen.blend(gen.adjust("#f6f3e8", -10), "#ff0000", 0.8), "#eeb49f")
  eq(gen.blend("#ffffff", "#000000", 0.5), "#7f7f7f")
  eq(gen.blend("#123456", "#abcdef", 1), "#123456")
  return nil
end
color["blend mixes linearly and truncates like upstream"] = _8_
local function _9_()
  eq({gen.dark("#000000"), gen.dark("#182440"), gen.dark("#ffffff"), gen.dark("#eeecd9")}, {true, true, false, false})
  eq({gen.warm("#eeecd9"), gen.warm("#182440"), gen.warm("#808080")}, {true, false, false})
  return nil
end
color["dark and warm follow upstream predicates"] = _9_
T.generate = test.new_set()
local function by_name(entries)
  local palette = {}
  for _, _10_ in ipairs(entries) do
    local name = _10_[1]
    local value = _10_[2]
    if (nil == palette[name]) then
      palette[name] = value
    else
    end
  end
  return palette
end
local core = {["modus-themes-vivendi-palette"] = {{"bg-main", {hex = "#000000"}}, {"only-in-core", {hex = "#010203"}}, {"keyword", {ref = "only-in-core"}}}, ["modus-themes-vivendi-tinted-palette"] = {{"tinted-core", {hex = "#0d0e1c"}}}}
local function _12_()
  local base = {{"bg-main", {hex = "#242424"}}, {"fg-main", {hex = "#f6f3e8"}}, {"bg-dim", {hex = "#111111"}}, {"green", {hex = "#95e454"}}}
  local palette = by_name(gen.generate(base, "warm", "modus-themes-vivendi-palette", {}, core))
  eq(palette["bg-dim"], {hex = "#111111"})
  eq(palette["fg-alt"], {hex = "#eeb49f"})
  eq(palette["bg-active"], {hex = gen.adjust("#242424", 10)})
  eq(palette["bg-green-subtle"], {hex = gen.adjust("#95e454", -60)})
  eq(palette["bg-red-subtle"], nil)
  eq(palette["bg-hl-line"], {ref = "bg-yellow-nuanced"})
  eq(palette["only-in-core"], {hex = "#010203"})
  eq(palette.keyword, {ref = "only-in-core"})
  return nil
end
T.generate["keeps given values and derives the rest"] = _12_
local function _13_()
  local base = {{"bg-main", {hex = "#000000"}}, {"fg-main", {hex = "#ffffff"}}}
  local mappings = {{"bg-hl-line", {ref = "fg-main"}}}
  local entries = gen.generate(base, "cool", "modus-themes-vivendi-palette", mappings, core)
  eq(by_name(entries)["bg-hl-line"], {ref = "fg-main"})
  local seen_ref = false
  for _, _14_ in ipairs(entries) do
    local name = _14_[1]
    local value = _14_[2]
    if value.ref then
      seen_ref = true
    else
      eq(seen_ref, false, (name .. " after a mapping"))
    end
  end
  return nil
end
T.generate["explicit mappings win and colors precede mappings"] = _13_
local function _16_()
  local function tinted_core(background)
    local base = {{"bg-main", {hex = background}}, {"fg-main", {hex = "#ffffff"}}}
    return by_name(gen.generate(base, nil, nil, {}, core))["tinted-core"]
  end
  eq(tinted_core("#182440"), nil)
  eq(tinted_core("#402418"), {hex = "#0d0e1c"})
  return nil
end
T.generate["infers the core from darkness and warmth"] = _16_
T.evaluate = test.new_set()
local function _17_()
  local env = {common = {{"common", {hex = "#AABBCC"}}}, ["modus-themes-vivendi-palette"] = {}}
  local _local_18_ = gen.read_all("\n        (modus-themes-generate-palette\n         '((bg-main \"#000000\") (fg-main \"#ffffff\"))\n         'cool\n         nil\n         (append '((keyword common)) common))")
  local form = _local_18_[1]
  local palette = by_name(gen.evaluate(form, env))
  eq(palette.keyword, {ref = "common"})
  eq(palette.common, {hex = "#AABBCC"})
  eq(palette["bg-hl-line"], {ref = "bg-cyan-nuanced"})
  return nil
end
T.evaluate["handles quote, append, palette references, and generate calls"] = _17_
T.resolve = test.new_set()
local function _19_()
  eq(gen.resolve({{"a", {hex = "#ABCDEF"}}, {"b", {ref = "a"}}, {"c", {ref = "b"}}, {"a", {hex = "#000000"}}, {"none", {ref = "unspecified"}}, {"missing", {ref = "nowhere"}}, {"loop", {ref = "loop"}}}), {a = "#abcdef", b = "#abcdef", c = "#abcdef", loop = false, missing = false, none = false})
  return nil
end
T.resolve["follows references to lowercase hex; dead ends are false"] = _19_
T.render = test.new_set()
local function full_palette(background)
  local tbl_21_ = {}
  for _, key in ipairs(gen.keys) do
    local k_22_, v_23_
    local function _20_()
      if (key == "bg-main") then
        return background
      else
        return "#123456"
      end
    end
    k_22_, v_23_ = key, _20_()
    if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
      tbl_21_[k_22_] = v_23_
    else
    end
  end
  return tbl_21_
end
local function _22_()
  local light = full_palette("#ffffff")
  light["fg-region"] = false
  local source = gen.render({{"x-light", light}, {"x-dark", full_palette("#000000")}}, "aaa", "bbb")
  eq((source:match("^%-%- Generated by scripts/modus_palettes%.lua from modus%-themes aaa") ~= nil), true)
  local loaded = assert(_G.loadstring(source))()
  eq(loaded["x-light"].background, "light")
  eq(loaded["x-dark"].background, "dark")
  eq(loaded["x-light"].bg_main, "#ffffff")
  eq(loaded["x-light"].fg_region, "NONE")
  eq(loaded["x-light"].fg_term_white_bright, "#123456")
  eq(vim.tbl_count(loaded["x-light"]), (#gen.keys + 1))
  return nil
end
T.render["emits a loadable table keyed in snake_case"] = _22_
local function _23_()
  local palette = full_palette("#000000")
  palette.keyword = nil
  local ok, err = pcall(gen.render, {{"x", palette}}, "a", "b")
  eq(ok, false)
  eq((string.match(tostring(err), "x: no palette entry keyword") ~= nil), true)
  return nil
end
T.render["refuses a palette missing a key"] = _23_
local function _24_()
  local modus = require("config.modus")
  local read = {}
  local proxy
  local function _25_(_, key)
    read[key] = true
    return "#000000"
  end
  proxy = setmetatable({}, {__index = _25_})
  modus.highlights(proxy)
  modus.terminal(proxy)
  local expected
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, key in ipairs(gen.keys) do
      local val_28_ = key:gsub("-", "_")
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    expected = tbl_26_
  end
  local got = vim.tbl_keys(read)
  table.sort(expected)
  table.sort(got)
  eq(got, expected)
  return nil
end
T.render["emits exactly the entries the highlight builder reads"] = _24_
T.main = test.new_set()
local function _27_()
  local output = vim.fn.tempname()
  vim.fn.writefile({"previous"}, output)
  local ok = pcall(gen.main, {"/nonexistent/modus", "/nonexistent/standard", output})
  eq(ok, false)
  eq(vim.fn.readfile(output), {"previous"})
  return nil
end
T.main["leaves the output untouched when generation fails"] = _27_
local function _28_()
  local ok, err = pcall(gen.main, {"a", "b"})
  eq(ok, false)
  eq((string.match(tostring(err), "usage:") ~= nil), true)
  return nil
end
T.main["requires an output path"] = _28_
return T
