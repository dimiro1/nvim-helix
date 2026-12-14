-- Generated from fnl/config/statusline/layout.fnl by make fennel. Edit the Fennel source.
local _local_1_ = require("config.statusline.style")
local mode_groups = _local_1_.mode_groups
local path_max_width = 40
local right_min_width = {}
local metadata = {}
local function field(name, min_width)
  assert(not right_min_width[name], ("Duplicate statusline field " .. name))
  table.insert(metadata, name)
  right_min_width[name] = min_width
  return nil
end
field("encoding", 80)
field("line_ending", 90)
field("filetype", 60)
local function escape(text)
  local escaped = text:gsub("%%", "%%%%")
  return escaped
end
local function display_width(segment)
  local literal = segment:gsub("%%%%", "_")
  local plain = literal:gsub("%%#[^#]*#", "")
  return vim.fn.strdisplaywidth(plain)
end
local function tint(text, group, colored)
  if colored then
    return ("%#" .. group .. "#" .. text .. "%#StatusLine#")
  else
    return text
  end
end
local function badge(text, group)
  if group then
    return tint((" " .. text .. " "), group, true)
  else
    return text
  end
end
local function zoom_badge(colored)
  return (" " .. badge("ZOOM", (colored and "StatuslineZoom")))
end
local diff_fields = {{"add", "+", "StatuslineDiffAdd"}, {"change", "~", "StatuslineDiffChange"}, {"delete", "-", "StatuslineDiffDelete"}}
local function diff_segment(summary, colored)
  if ("table" ~= type(summary)) then
    return ""
  else
    local _4_
    do
      local tbl_26_ = {}
      local i_27_ = 0
      for _, _5_ in ipairs(diff_fields) do
        local field0 = _5_[1]
        local prefix = _5_[2]
        local group = _5_[3]
        local val_28_
        do
          local n = (summary[field0] or 0)
          if (n > 0) then
            val_28_ = tint((prefix .. n), group, colored)
          else
            val_28_ = nil
          end
        end
        if (nil ~= val_28_) then
          i_27_ = (i_27_ + 1)
          tbl_26_[i_27_] = val_28_
        else
        end
      end
      _4_ = tbl_26_
    end
    return table.concat(_4_, " ")
  end
end
local function diag_segment(errors, warnings, colored)
  local parts = {}
  if ((errors or 0) > 0) then
    table.insert(parts, tint(("E:" .. errors), "StatuslineError", colored))
  else
  end
  if ((warnings or 0) > 0) then
    table.insert(parts, tint(("W:" .. warnings), "StatuslineWarn", colored))
  else
  end
  return table.concat(parts, " ")
end
local function progress_segment(entries)
  local first = (entries and entries[1])
  if first then
    local _11_
    if first.percentage then
      _11_ = (first.percentage .. "%%")
    else
      _11_ = "\226\128\166"
    end
    local _13_
    if (#entries > 1) then
      _13_ = (" +" .. (#entries - 1))
    else
      _13_ = ""
    end
    return (escape(first.name) .. " " .. _11_ .. _13_)
  else
    return ""
  end
end
local function search_segment(current, total)
  if ((total or 0) > 0) then
    return string.format("[%d/%d]", (current or 0), total)
  else
    return ""
  end
end
local function encoding_label(encoding, fallback)
  local enc
  if (encoding and (encoding ~= "")) then
    enc = encoding
  else
    enc = fallback
  end
  if (enc ~= "utf-8") then
    return enc
  else
    return nil
  end
end
local function short_name(name)
  local path = name:gsub("%?.*$", "")
  if (name == "") then
    return "[scratch]"
  else
    return (path:match("[^/\\]+$") or path)
  end
end
local function file_label(name)
  if ((name == "") or name:match("^%a[%w+.-]*://")) then
    return short_name(name)
  else
    return vim.fn.fnamemodify(name, ":~:.")
  end
end
local function dependency_hint(name)
  if name:match("^jdt://") then
    local query = (name:match("%?(.*)$") or "")
    local artifact = query:match("maven%.artifactId=/([^=/]+)")
    if artifact then
      local version = query:match("maven%.version=/([^=/]+)")
      if version then
        return (artifact .. "-" .. version)
      else
        return artifact
      end
    else
      return name:match("^jdt://contents/([^/]+)")
    end
  else
    return nil
  end
end
local function initial(part)
  local dot
  if (part:sub(1, 1) == ".") then
    dot = "."
  else
    dot = ""
  end
  return (dot .. vim.fn.strcharpart(part, #dot, 1))
end
local function fit_path(path, budget)
  if (budget < 1) then
    return path
  else
    local width = vim.fn.strdisplaywidth(path)
    if (width <= budget) then
      return path
    else
      local parts = vim.split(path, "/", {plain = true})
      local excess = (width - budget)
      for i = 1, (#parts - 1) do
        if (excess <= 0) then break end
        local part = parts[i]
        if (part ~= "") then
          local short = initial(part)
          parts[i] = short
          excess = ((excess - vim.fn.strdisplaywidth(part)) + vim.fn.strdisplaywidth(short))
        else
        end
      end
      return table.concat(parts, "/")
    end
  end
end
local function terminal_title(title, name)
  local text
  if (title and (title ~= "")) then
    text = title
  else
    text = (name or "")
  end
  if text:match("^term://") then
    return vim.fs.basename((text:match(":([^: ]*)[^:]*$") or ""))
  else
    return text
  end
end
local function list_label(info)
  local list = (info.list or {})
  local title = vim.trim((list.title or ""))
  local pos = search_segment(list.idx, list.size)
  local _30_
  if list.loc then
    _30_ = "location"
  else
    _30_ = "quickfix"
  end
  return _30_, vim.trim((title .. " " .. pos))
end
local filetype_kinds
local function _32_(info)
  return "directory", vim.fs.basename(vim.fs.normalize(info.name, {plain = true}))
end
local function _33_()
  return "git"
end
local function _34_()
  return "blame"
end
local function _35_()
  return "health"
end
filetype_kinds = {directory = _32_, fugitive = _33_, fugitiveblame = _34_, checkhealth = _35_}
local buftype_kinds
local function _36_(info)
  return "help", vim.fn.fnamemodify(info.name, ":t:r")
end
local function _37_(info)
  return "terminal", terminal_title(info.title, info.name)
end
buftype_kinds = {help = _36_, quickfix = list_label, terminal = _37_}
local function special_label(info)
  local rule = (filetype_kinds[info.filetype] or buftype_kinds[info.buftype])
  if rule then
    local kind, detail = rule(info)
    local function _38_()
      if (detail and (detail ~= "")) then
        return (kind .. " \226\128\186 " .. detail)
      else
        return kind
      end
    end
    return escape(_38_())
  elseif (info.buftype ~= "") then
    local function _39_()
      if (info.filetype == "") then
        return file_label(info.name)
      else
        return info.filetype
      end
    end
    return escape(_39_())
  else
    return nil
  end
end
local function compose(left, center, right, width, lw, rw)
  local free = (width and (width - display_width(center)))
  local gap = (free and math.floor((free / 2)))
  local before = (gap and (gap - (lw or display_width(left))))
  local after = (gap and (free - gap - (rw or display_width(right))))
  if (before and (before >= 1) and (after >= 1)) then
    return (left .. string.rep(" ", before) .. center .. string.rep(" ", after) .. right)
  else
    return (left .. " %=" .. center .. "%=" .. right)
  end
end
local function vcs(s)
  if s.branch then
    local diff = diff_segment(s.diff, s.color)
    local _42_
    if s.worktree then
      _42_ = (" (" .. escape(s.worktree) .. ")")
    else
      _42_ = ""
    end
    local _44_
    if ("" == diff) then
      _44_ = ""
    else
      _44_ = (" " .. diff)
    end
    return ("  " .. escape(s.branch) .. _42_ .. _44_)
  else
    return ""
  end
end
local function extras(s, separator)
  local _47_
  if s.dependency then
    _47_ = (" (" .. escape(s.dependency) .. ")")
  else
    _47_ = ""
  end
  local _49_
  if s.modified then
    _49_ = (" " .. tint("[+]", "StatuslineModified", s.color))
  else
    _49_ = ""
  end
  local _51_
  if s.readonly then
    _51_ = " [RO]"
  else
    _51_ = ""
  end
  local _53_
  if (s.crumbs and ("" ~= s.crumbs)) then
    _53_ = (escape(separator) .. s.crumbs)
  else
    _53_ = ""
  end
  return (_47_ .. _49_ .. _51_ .. _53_)
end
local function right_side(s, group)
  local parts = {}
  local function add(text)
    if (text and (text ~= "")) then
      return table.insert(parts, text)
    else
      return nil
    end
  end
  add(s.progress)
  add(s.search)
  local workspace = diag_segment(s.ws_errors, s.ws_warnings, s.color)
  if (workspace ~= "") then
    add(("[" .. workspace .. "]"))
  else
  end
  add(diag_segment(s.errors, s.warnings, s.color))
  add(badge(string.format("%d:%d", s.line, s.col), group))
  for _, key in ipairs(metadata) do
    if (s[key] and (not s.width or (s.width >= right_min_width[key]))) then
      add(escape(s[key]))
    else
    end
  end
  return (table.concat(parts, "  ") .. " ")
end
local function build(s, separator, cap)
  local group = (s.color and mode_groups[s.mode_label])
  local mode
  local _58_
  if s.zoomed then
    _58_ = zoom_badge(s.color)
  else
    _58_ = ""
  end
  mode = (" " .. badge((s.mode_label or "     "), group) .. _58_)
  if s.special then
    return compose(mode, s.special, " ", s.width)
  else
    local left = (mode .. vcs(s))
    local tail = extras(s, (separator or " \226\128\186 "))
    local right = right_side(s, group)
    local lw = (s.width and display_width(left))
    local rw = (s.width and display_width(right))
    local budget = (s.width and (s.width - lw - rw - display_width(tail) - 2))
    local file
    if budget then
      file = fit_path(s.file, math.min((cap or path_max_width), budget))
    else
      file = s.file
    end
    return compose(left, (escape(file) .. tail), right, s.width, lw, rw)
  end
end
return {build = build, path_max_width = path_max_width, compose = compose, tint = tint, initial = initial, zoom_badge = zoom_badge, diag_segment = diag_segment, diff_segment = diff_segment, progress_segment = progress_segment, search_segment = search_segment, encoding_label = encoding_label, display_width = display_width, fit_path = fit_path, file_label = file_label, short_name = short_name, dependency_hint = dependency_hint, terminal_title = terminal_title, special_label = special_label, filetype_kinds = filetype_kinds, buftype_kinds = buftype_kinds, right_min_width = right_min_width}
