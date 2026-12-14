-- Await a process on Neovim's main loop. Returning the process handle lets
-- vim.async close it if the owning task is cancelled.
local M = {}

---Keep stdout even on failure. Worktrunk can report a created path and an error.
---@async
---@param argv string[]
---@param opts? vim.SystemOpts
---@return vim.SystemCompleted? result
---@return string? launch_error
function M.system(argv, opts)
  local ok, out = vim.async.pawait(function(done)
    local process = vim.system(argv, opts, vim.schedule_wrap(done))
    return process --[[@as vim.async.Closable]]
  end)
  if not ok then return nil, tostring(out) end
  return out --[[@as vim.SystemCompleted]]
end

---Stop a workflow at the first failed command. Some lookup tools use exit
---status 1 for an empty result, which callers can opt into explicitly.
---@async
---@param argv string[]
---@param opts? vim.SystemOpts
---@param empty_status? integer
---@return vim.SystemCompleted
function M.checked(argv, opts, empty_status)
  local out, err = M.system(argv, opts)
  if not out then error(err, 0) end
  if out.signal ~= 0 or (out.code ~= 0 and out.code ~= empty_status) then
    local detail = vim.trim(out.stderr or '')
    if detail == '' then
      detail = out.signal ~= 0 and 'signal ' .. out.signal or 'exit status ' .. out.code
    end
    error(argv[1] .. ': ' .. detail, 0)
  end
  return out
end

---Run a checked text command inside a task and return trimmed stdout.
---@async
---@param argv string[]
---@param cwd? string
---@return string
function M.command(argv, cwd)
  local out = M.checked(argv, { cwd = cwd, text = true })
  return vim.trim(out.stdout or '')
end

return M
