-- Generated from fnl/config/worktrunk.fnl by make fennel. Edit the Fennel source.
local _local_1_ = require("config.git")
local checkouts = _local_1_.checkouts
local async = require("config.async")
local missing = "Worktrunk (wt) is required; install worktrunk and add wt to PATH"
local invalid_json = "invalid Worktrunk JSON response; check the installed wt version"
local completion_ms = 150
local function available_3f()
  return (1 == vim.fn.executable("wt"))
end
local function argv(args)
  return vim.list_extend({"wt"}, args)
end
local wt = {available = available_3f, missing = missing, argv = argv}
local function launch_error(err)
  return nil, ("cannot start Worktrunk: " .. tostring(err))
end
local function run(root, args, opts, timeout)
  if not wt.available() then
    return nil, missing
  else
    local case_2_, case_3_ = pcall(vim.system, argv(args), vim.tbl_extend("force", {cwd = root, text = true}, opts))
    if ((case_2_ == true) and (nil ~= case_3_)) then
      local process = case_3_
      return process:wait(timeout)
    elseif ((case_2_ == false) and (nil ~= case_3_)) then
      local err = case_3_
      return launch_error(err)
    else
      return nil
    end
  end
end
local function await(root, args)
  if not wt.available() then
    return nil, missing
  else
    local case_6_, case_7_ = async.system(argv(args), {cwd = root, text = true})
    if ((case_6_ == nil) and (nil ~= case_7_)) then
      local err = case_7_
      return launch_error(err)
    elseif (nil ~= case_6_) then
      local out = case_6_
      return out
    else
      return nil
    end
  end
end
local function failure(out)
  local signal = (out.signal or 0)
  if ((0 ~= out.code) or (0 ~= signal)) then
    local err = vim.trim((out.stderr or ""))
    local _10_
    if ("" ~= err) then
      _10_ = err
    elseif (0 ~= signal) then
      _10_ = ("signal " .. signal)
    else
      _10_ = ("exit status " .. out.code)
    end
    return ("Worktrunk failed: " .. _10_)
  else
    return nil
  end
end
local function checked(out, err)
  local problem
  if out then
    problem = failure(out)
  else
    problem = err
  end
  if problem then
    return nil, problem
  else
    return (out.stdout or "")
  end
end
local function decode(raw)
  local case_15_, case_16_ = pcall(vim.json.decode, raw, {luanil = {object = true}})
  local and_17_ = ((case_15_ == true) and (nil ~= case_16_))
  if and_17_ then
    local value = case_16_
    and_17_ = (("table" == type(value)) and not vim.islist(value))
  end
  if and_17_ then
    local value = case_16_
    return value
  else
    return nil
  end
end
local function check(root)
  local case_20_, case_21_ = checked(await(root, {"--help"}))
  if ((case_20_ == nil) and (nil ~= case_21_)) then
    local err = case_21_
    return nil, err
  elseif (nil ~= case_20_) then
    local help = case_20_
    if help:find("worktrunk.dev", 1, true) then
      return true
    else
      return nil, "the installed wt is not Worktrunk"
    end
  else
    return nil
  end
end
local function entry(item, default)
  local tree = item.worktree
  local diff
  local _25_
  do
    local t_24_ = tree
    if (nil ~= t_24_) then
      t_24_ = t_24_.changes
    else
    end
    if (nil ~= t_24_) then
      t_24_ = t_24_.diff
    else
    end
    _25_ = t_24_
  end
  diff = (_25_ or {})
  local base = (item.default_branch or {})
  local _29_
  do
    local t_28_ = item
    if (nil ~= t_28_) then
      t_28_ = t_28_.head
    else
    end
    if (nil ~= t_28_) then
      t_28_ = t_28_.short_sha
    else
    end
    _29_ = t_28_
  end
  return {path = tree.path, branch = item.branch, head = _29_, detached = (tree.detached or nil), main = (tree.main or nil), added = diff.added, deleted = diff.deleted, ahead = base.ahead, behind = base.behind, base = (item.default_branch and default)}
end
local function parse_list(raw)
  local data = decode(raw)
  if (data and ("table" == type(data.items)) and vim.islist(data.items)) then
    local default
    do
      local t_32_ = data
      if (nil ~= t_32_) then
        t_32_ = t_32_.repo
      else
      end
      if (nil ~= t_32_) then
        t_32_ = t_32_.default_branch
      else
      end
      default = t_32_
    end
    local entries = {}
    local valid = true
    for _, item in ipairs(data.items) do
      if not valid then break end
      local and_35_ = ((_G.type(item) == "table") and ((_G.type(item.worktree) == "table") and (nil ~= item.worktree.path)))
      if and_35_ then
        local path = item.worktree.path
        and_35_ = (("string" == type(path)) and ("" ~= path))
      end
      if and_35_ then
        local path = item.worktree.path
        table.insert(entries, entry(item, default))
      elseif ((_G.type(item) == "table") and (item.worktree == nil)) then
      else
        local _0 = item
        valid = false
      end
    end
    if valid then
      return entries
    else
      return nil
    end
  else
    return nil
  end
end
local function list(root)
  local case_40_, case_41_ = checked(run(root, {"list", "--format=json"}, {}))
  if ((case_40_ == nil) and (nil ~= case_41_)) then
    local err = case_41_
    return nil, err
  elseif (nil ~= case_40_) then
    local raw = case_40_
    local entries = parse_list(raw)
    if entries then
      return entries
    else
      return nil, invalid_json
    end
  else
    return nil
  end
end
local function switch_args(args)
  return vim.list_extend({"switch", "--no-cd", "--format=json"}, args)
end
local function switch_result(out, err)
  if not out then
    return nil, err
  else
    local result = decode((out.stdout or ""))
    local problem = failure(out)
    if (result and ("string" == type(result.path)) and ("" ~= result.path)) then
      return result, problem
    else
      return nil, (problem or invalid_json)
    end
  end
end
local function create(root, _46_)
  local branch = _46_.branch
  local base = _46_.base
  local hooks = _46_.hooks
  local args = {"--create", branch}
  if base then
    vim.list_extend(args, {"--base", base})
  else
  end
  if (false == hooks) then
    table.insert(args, "--no-hooks")
  else
  end
  return switch_result(await(root, switch_args(args)))
end
local function relocate(root, branch)
  local case_49_, case_50_ = checked(await(root, {"step", "relocate", branch, "--yes", "--format=json"}))
  if ((case_49_ == nil) and (nil ~= case_50_)) then
    local err = case_50_
    return nil, err
  elseif (nil ~= case_49_) then
    local raw = case_49_
    local report = decode(raw)
    if report then
      return report
    else
      return nil, invalid_json
    end
  else
    return nil
  end
end
local function remove(root, args)
  local case_53_, case_54_ = checked(await(root, vim.list_extend({"remove", "--foreground"}, args)))
  if ((case_53_ == nil) and (nil ~= case_54_)) then
    local err = case_54_
    return nil, err
  else
    local _ = case_53_
    return true
  end
end
local function checkout_targets(root)
  local entries = (checkouts(root, completion_ms) or {})
  local counts = {}
  for _, _56_ in ipairs(entries) do
    local branch = _56_.branch
    if branch then
      counts[branch] = (1 + (counts[branch] or 0))
    else
    end
  end
  local tbl_26_ = {}
  local i_27_ = 0
  for _, _58_ in ipairs(entries) do
    local branch = _58_.branch
    local path = _58_.path
    local val_28_
    if (branch and (1 == counts[branch])) then
      val_28_ = branch
    else
      val_28_ = path
    end
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
local flags = {"--cd", "--clobber", "--no-cd", "--no-hooks", "--no-verify", "--verbose", "--yes", "-y"}
local value_flags = {"--base", "--config", "--config-set", "--execute", "--format", "--path", "-b", "-C", "-x"}
local function relative_to(root, value)
  local path = vim.fs.normalize(value)
  if (vim.startswith(path, "/") or path:match("^%a:/")) then
    return path
  else
    return vim.fs.joinpath(root, path)
  end
end
local function switch_target_root(root, args)
  local last = #args
  if ((last > 1) and not vim.startswith(args[last], "-")) then
    local cwd = root
    local switch = false
    local pending = nil
    for i = 1, (last - 1) do
      if not cwd then break end
      local arg = args[i]
      local flag, value = arg:match("^([^=]+)=(.*)$")
      local option = (flag or arg)
      if pending then
        if (pending == "-C") then
          cwd = relative_to(cwd, arg)
        else
        end
        pending = nil
      elseif ((arg == "switch") and not switch) then
        switch = true
      elseif vim.tbl_contains(value_flags, option) then
        if not value then
          pending = option
        elseif (option == "-C") then
          cwd = relative_to(cwd, value)
        else
        end
      elseif not (vim.tbl_contains(flags, arg) or arg:match("^-v+$")) then
        cwd = nil
      else
      end
    end
    if (switch and not pending) then
      return cwd
    else
      return nil
    end
  else
    return nil
  end
end
local function complete(root, args)
  local target = switch_target_root(root, args)
  if target then
    if (wt.available() and (1 == vim.fn.isdirectory(target))) then
      return checkout_targets(target)
    else
      return {}
    end
  else
    local words = vim.list_extend({"--", "wt"}, args)
    local raw = checked(run(root, words, {env = {COMPLETE = "fish"}}, completion_ms))
    local tbl_26_ = {}
    local i_27_ = 0
    for line in vim.gsplit((raw or ""), "\n", {plain = true, trimempty = true}) do
      local val_28_ = line:match("^[^\t]+")
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
end
wt["check"] = check
wt["parse_list"] = parse_list
wt["list"] = list
wt["switch_args"] = switch_args
wt["switch_result"] = switch_result
wt["create"] = create
wt["relocate"] = relocate
wt["remove"] = remove
wt["checkouts"] = checkouts
wt["complete"] = complete
return wt
