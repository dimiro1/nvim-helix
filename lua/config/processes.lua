-- Generated from fnl/config/processes.fnl by make fennel. Edit the Fennel source.
local function parse_pids(lines)
  local seen = {}
  local tbl_26_ = {}
  local i_27_ = 0
  for _, line in ipairs(lines) do
    local val_28_
    do
      local pid = tonumber(line:match("^%s*(%d+)%s*$"))
      if (pid and not seen[pid]) then
        seen[pid] = true
        val_28_ = pid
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
  return tbl_26_
end
local function format(proc)
  return string.format("%s (PID %d)", proc.name, proc.pid)
end
local function processes_on_port(port)
  return require("config.workflows").listeners(port, parse_pids)
end
local function confirm(label)
  return (1 == vim.fn.confirm(("Kill " .. label .. "?"), "&Yes\n&No", 2))
end
local function confirm_and_kill(proc, port)
  local label = format(proc)
  if confirm(label) then
    if vim.uv.kill(proc.pid, "sigkill") then
      return vim.notify(string.format("killed %s on port %d", label, port))
    else
      return vim.notify(("failed to kill " .. label), vim.log.levels.ERROR)
    end
  else
    return nil
  end
end
local function choose_listener(port, procs)
  local case_5_ = #procs
  if (case_5_ == 0) then
    return vim.notify(string.format("no process listening on port %d", port), vim.log.levels.WARN)
  elseif (case_5_ == 1) then
    return confirm_and_kill(procs[1], port)
  else
    local _ = case_5_
    local function _6_(choice)
      if choice then
        return confirm_and_kill(choice, port)
      else
        return nil
      end
    end
    return vim.ui.select(procs, {prompt = string.format("port %d> ", port), format_item = format}, _6_)
  end
end
local function parse_port(raw)
  local n = tonumber(raw)
  if (n and (0 == (n % 1)) and ((1 <= n) and (n <= 65535))) then
    return n
  else
    return nil, ("invalid port: " .. tostring(raw))
  end
end
local KillPort
do
  local run_11_
  local function _13_(raw_10_)
    local port, err_18_auto = parse_port(raw_10_)
    if (err_18_auto or (nil == port)) then
      return vim.notify((err_18_auto or "Invalid port"), vim.log.levels.ERROR)
    else
      local lookup = processes_on_port(port)
      local function _14_(err, procs)
        if err then
          return vim.notify(tostring(err), vim.log.levels.ERROR)
        else
          return choose_listener(port, procs)
        end
      end
      lookup:on_complete(_14_)
      return lookup
    end
  end
  run_11_ = _13_
  local function _17_()
    local function _18_(cmd_12_)
      if (cmd_12_.args == "") then
        local function _19_(input_20_auto)
          if (input_20_auto and ("" ~= input_20_auto)) then
            return run_11_(input_20_auto)
          else
            return nil
          end
        end
        vim.ui.input({prompt = "Kill port: "}, _19_)
      else
        run_11_(cmd_12_.args)
      end
      return nil
    end
    return vim.api.nvim_create_user_command("KillPort", _18_, {desc = "Kill the process listening on a TCP port", nargs = "?"})
  end
  KillPort = {run = run_11_, setup = _17_}
end
return {setup = KillPort.setup, kill = KillPort.run, parse_pids = parse_pids, format = format, processes_on_port = processes_on_port, confirm = confirm}
