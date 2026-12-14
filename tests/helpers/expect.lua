-- Generated from fnl/tests/helpers/expect.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local function context(actual, expected)
  return ("Expected: " .. vim.inspect(expected) .. "\nActual:   " .. vim.inspect(actual))
end
local contains
local function _1_(text, literal)
  return ((type(text) == "string") and text:find(literal, 1, true))
end
contains = test.new_expectation("literal substring", _1_, context)
local matches
local function _2_(text, pattern)
  return ((type(text) == "string") and text:find(pattern))
end
matches = test.new_expectation("Lua pattern", _2_, context)
return {eq = test.expect.equality, neq = test.expect.no_equality, contains = contains, matches = matches}
