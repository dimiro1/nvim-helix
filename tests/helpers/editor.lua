-- Generated from fnl/tests/helpers/editor.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local child = test.new_child_neovim()
local function restart()
  return child.restart({"-u", "init.lua"})
end
local suite = test.new_set({hooks = {pre_case = restart, post_once = child.stop}})
return suite, child
