-- Generated from fnl/config/permalink.fnl by make fennel. Edit the Fennel source.
local levels = vim.log.levels
local hosts = {{name = "GitHub", match = "github%.com", path_format = "%s/blob/%s/%s", range_format = "#L%d-L%d"}, {name = "GitLab", match = "gitlab%.com", path_format = "%s/-/blob/%s/%s", range_format = "#L%d-%d"}, {name = "Codeberg", match = "codeberg%.org", path_format = "%s/src/commit/%s/%s", range_format = "#L%d-L%d"}}
local function find_host(host)
  local function _1_(_241)
    return host:find(_241.match)
  end
  return vim.iter(hosts):find(_1_)
end
local function parse_remote(url)
  local remote = string.gsub(vim.trim(url), "%.git$", "")
  local case_2_, case_3_ = remote:match("^[^@/]+@([^:/]+):(.+)$")
  if ((nil ~= case_2_) and (nil ~= case_3_)) then
    local host = case_2_
    local path = case_3_
    return {host = host, path = path}
  else
    local _ = case_2_
    local case_4_, case_5_ = remote:match("^%w+://([^/]+)/(.+)$")
    if ((nil ~= case_4_) and (nil ~= case_5_)) then
      local authority = case_4_
      local path = case_5_
      return {host = string.gsub(string.gsub(authority, "^.*@", ""), ":%d+$", ""), path = path}
    else
      return nil
    end
  end
end
local function encode_path(path)
  local encoded
  local function _8_(_241)
    return string.format("%%%02X", string.byte(_241))
  end
  encoded = path:gsub("[^%w%-_./]", _8_)
  return encoded
end
local function anchor(spec, range)
  if not range then
    return ""
  else
    local a = range[1]
    local b = range[2]
    if (a == b) then
      return string.format("#L%d", a)
    else
      return string.format(spec.range_format, math.min(a, b), math.max(a, b))
    end
  end
end
local function build(url, opts)
  local _local_11_ = (opts or {})
  local path = _local_11_.path
  local commit = _local_11_.commit
  local range = _local_11_.range
  local remote = parse_remote(url)
  local spec = (remote and find_host(remote.host))
  if not remote then
    return nil, ("cannot parse git remote: " .. url)
  elseif not spec then
    return nil, ("unsupported git host: " .. remote.host)
  else
    local base = ("https://" .. remote.host .. "/" .. remote.path)
    if not path then
      return base
    elseif not commit then
      return nil, "no commit to pin the link to"
    else
      return (string.format(spec.path_format, base, commit, encode_path(path)) .. anchor(spec, range))
    end
  end
end
local function remote_url(root)
  local git = require("config.git")
  local url = git.origin(root)
  if (url ~= "") then
    return url
  else
    return nil
  end
end
local function head_commit(root)
  local git = require("config.git")
  local sha = git.head(root)
  if (sha ~= "") then
    return sha
  else
    return nil
  end
end
local function dirty_3f(root, path)
  local git = require("config.git")
  return git.dirty(root, path)
end
local function current_range(leave_visual_3f)
  local mode = vim.fn.mode()
  local cursor = vim.fn.line(".")
  if ((mode == "v") or (mode == "V") or (mode == vim.keycode("<C-v>"))) then
    local start = vim.fn.line("v")
    if leave_visual_3f then
      vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
    else
    end
    return {start, cursor}
  else
    return {cursor, cursor}
  end
end
local function get(range)
  local file = vim.api.nvim_buf_get_name(0)
  local root = ((file ~= "") and vim.fs.root(file, ".git"))
  local remote = (root and remote_url(root))
  if (file == "") then
    return nil, "buffer has no file"
  elseif not root then
    return nil, "not in a git repository"
  elseif not remote then
    return nil, "no 'origin' remote"
  else
    local path = vim.fs.relpath(root, file)
    local case_18_, case_19_ = build(remote, {path = path, commit = head_commit(root), range = range})
    if ((case_18_ == nil) and (nil ~= case_19_)) then
      local err = case_19_
      return nil, err
    elseif (nil ~= case_18_) then
      local url = case_18_
      return {url = url, dirty = ((path ~= nil) and dirty_3f(root, path))}
    else
      return nil
    end
  end
end
local function share(range, verb, action)
  local link, err = get((range or current_range(true)))
  if not link then
    return vim.notify((err or "no permalink"), levels.ERROR)
  else
    local _, failure = action(link.url)
    if failure then
      return vim.notify(failure, levels.ERROR)
    elseif link.dirty then
      return vim.notify((verb .. " permalink to the last commit \226\128\148 file has uncommitted changes: " .. link.url), levels.WARN)
    else
      return vim.notify((verb .. " permalink: " .. link.url))
    end
  end
end
local function copy(range)
  local function _24_(_241)
    return vim.fn.setreg("+", _241)
  end
  return share(range, "copied", _24_)
end
local function open(range)
  return share(range, "opening", vim.ui.open)
end
local function setup()
  local function _26_(_25_)
    local args = _25_.args
    local line1 = _25_.line1
    local line2 = _25_.line2
    local _27_
    if (args == "open") then
      _27_ = open
    else
      _27_ = copy
    end
    return _27_({line1, line2})
  end
  local function _29_()
    return {"copy", "open"}
  end
  return vim.api.nvim_create_user_command("Permalink", _26_, {range = true, nargs = "?", complete = _29_, desc = "Copy (or open) a commit-pinned link to the current file lines"})
end
return {hosts = hosts, find_host = find_host, parse_remote = parse_remote, anchor = anchor, build = build, remote_url = remote_url, head_commit = head_commit, dirty = dirty_3f, current_range = current_range, get = get, copy = copy, open = open, setup = setup}
