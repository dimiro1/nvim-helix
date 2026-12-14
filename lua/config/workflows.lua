-- Generated from fnl/config/workflows.fnl by make fennel. Edit the Fennel source.
local await_system = require("config.async").checked
local function directory_entries(root)
  local function _1_()
    local files = await_system({"rg", "--files", "--hidden", "-g", "!.git", "-0"}, {cwd = root}, 1)
    local dirs = {}
    for path in vim.gsplit(files.stdout, "\0", {plain = true, trimempty = true}) do
      dirs[vim.fs.dirname(path)] = true
    end
    local tmp_9_ = vim.tbl_keys(dirs)
    table.sort(tmp_9_)
    return tmp_9_
  end
  return vim.async.run("directory-entries", _1_)
end
local function listeners(port, parse_pids)
  local function _2_()
    local sockets = await_system({"lsof", "-nP", ("-iTCP:" .. port), "-sTCP:LISTEN", "-t"}, {}, 1)
    local pids = parse_pids(vim.split(sockets.stdout, "\n"))
    local tbl_26_ = {}
    local i_27_ = 0
    for _, pid in ipairs(pids) do
      local val_28_
      do
        local proc = await_system({"ps", "-p", tostring(pid), "-o", "comm="}, {}, 1)
        local name = proc.stdout:gsub("%s+$", "")
        local _3_
        if (name == "") then
          _3_ = "?"
        else
          _3_ = vim.fs.basename(name)
        end
        val_28_ = {pid = pid, name = _3_}
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
  return vim.async.run("listeners", _2_)
end
return {directory_entries = directory_entries, listeners = listeners}
