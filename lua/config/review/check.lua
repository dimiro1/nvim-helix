-- Generated from fnl/config/review/check.fnl by make fennel. Edit the Fennel source.
local function check(ok, message)
  if not ok then
    error(message, 0)
  else
  end
  return ok
end
return check
