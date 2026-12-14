-- Generated from fnl/config/languages/go.fnl by make fennel. Edit the Fennel source.
local function buffer_action(key)
  local function _1_(...)
    return require("config.go")[key](...)
  end
  return _1_
end
local format = buffer_action("format")
return {name = "gopls", server = {cmd = {"gopls"}, filetypes = {"go", "gomod", "gowork", "gotmpl"}, root_markers = {"go.work", "go.mod", ".git"}}, legacy = {go_format = format}, format = format, setup_format = buffer_action("setup_format"), toggle_format = buffer_action("toggle_format"), alternate_path = buffer_action("alternate_path"), alternate = buffer_action("alternate"), attach = buffer_action("attach"), undo = buffer_action("undo")}
