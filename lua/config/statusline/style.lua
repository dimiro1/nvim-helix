-- Generated from fnl/config/statusline/style.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local modes = {{"NOR", "StatuslineModeNormal", "Function", {"n", "no", "nov", "noV", "no\22", "niI", "niR", "niV", "nt", "ntT"}}, {"INS", "StatuslineModeInsert", "PreProc", {"i", "ic", "ix"}}, {"VIS", "StatuslineModeVisual", "Statement", {"v", "vs", "V", "Vs", "\22", "\22s", "s", "S", "\19"}}, {"REP", "StatuslineModeReplace", "DiagnosticError", {"R", "Rc", "Rx", "Rv", "Rvc", "Rvx"}}, {"CMD", "StatuslineModeCommand", "Constant", {"c", "cv"}}, {"PMT", "StatuslineModePrompt", "DiagnosticInfo", {"r", "rm", "r?"}}, {"SHL", "StatuslineModeShell", "Operator", {"!"}}, {"TRM", "StatuslineModeTerm", "Type", {"t"}}}
local labels = {}
local groups = {}
local sources = {}
for _, _1_ in ipairs(modes) do
  local label = _1_[1]
  local group = _1_[2]
  local source = _1_[3]
  local codes = _1_[4]
  groups[label] = group
  sources[group] = source
  for _0, code in ipairs(codes) do
    labels[code] = label
  end
end
local badges = {StatuslineZoom = "DiagnosticHint"}
local accents = {StatuslineError = "DiagnosticError", StatuslineWarn = "DiagnosticWarn", StatuslineModified = "DiagnosticWarn", StatuslineDiffAdd = "Added", StatuslineDiffChange = "Changed", StatuslineDiffDelete = "Removed"}
local function ink(fill)
  local r = (math.floor((fill / 65536)) % 256)
  local g = (math.floor((fill / 256)) % 256)
  local b = (fill % 256)
  if (((r * 299) + (g * 587) + (b * 114)) >= 128000) then
    return 0
  else
    return 16777215
  end
end
local function resolve(name)
  return api.nvim_get_hl(0, {name = name, link = false})
end
local function paint()
  local bar = resolve("StatusLine").bg
  for group, source in pairs(vim.tbl_extend("error", sources, badges)) do
    local fill = resolve(source).fg
    local function _3_()
      if fill then
        return {fg = ink(fill), bg = fill, bold = true}
      else
        return {link = "StatusLine"}
      end
    end
    api.nvim_set_hl(0, group, _3_())
  end
  for group, source in pairs(accents) do
    local fg = resolve(source).fg
    local function _4_()
      if fg then
        return {fg = fg, bg = bar}
      else
        return {link = "StatusLine"}
      end
    end
    api.nvim_set_hl(0, group, _4_())
  end
  return nil
end
return {mode_labels = labels, mode_groups = groups, mode_sources = sources, badge_sources = badges, accent_sources = accents, ink = ink, paint = paint}
