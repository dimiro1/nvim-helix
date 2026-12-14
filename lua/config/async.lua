-- Generated from fnl/config/async.fnl by make fennel. Edit the Fennel source.
local function system(argv, opts)
  local result = nil
  local ok, err
  local function _1_(done)
    local function _2_(out)
      result = out
      return vim.schedule(done)
    end
    return vim.system(argv, opts, _2_)
  end
  ok, err = vim.async.pawait(_1_)
  if ok then
    return result
  else
    return nil, tostring(err)
  end
end
local function checked(argv, opts, empty_status)
  local out, launch_err = system(argv, opts)
  if not out then
    error(launch_err, 0)
  else
  end
  if ((out.signal ~= 0) or ((out.code ~= 0) and (out.code ~= empty_status))) then
    local err = vim.trim((out.stderr or ""))
    local detail
    if (err ~= "") then
      detail = err
    elseif (out.signal ~= 0) then
      detail = ("signal " .. out.signal)
    else
      detail = ("exit status " .. out.code)
    end
    error((argv[1] .. ": " .. detail), 0)
  else
  end
  return out
end
local function command(argv, cwd)
  local out = checked(argv, {cwd = cwd, text = true})
  return vim.trim((out.stdout or ""))
end
return {system = system, checked = checked, command = command}
