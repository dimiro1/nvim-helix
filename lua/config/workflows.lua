-- Generated from fnl/config/workflows.fnl by make fennel. Edit the Fennel source.
local function _1_(root)
  return require("config.explorer").directory_entries(root)
end
local function _2_(port, parser)
  return require("config.processes").processes_on_port(port, parser)
end
return {directory_entries = _1_, listeners = _2_}
