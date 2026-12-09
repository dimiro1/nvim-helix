local function helper()
  return 1
end

local M = {}

function M.first()
  return helper()
end

function M.second()
  return helper() + 1
end

return M
