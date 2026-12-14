-- Generated from fnl/config/languages/lua.fnl by make fennel. Edit the Fennel source.
return {server = {cmd = {"lua-language-server"}, filetypes = {"lua"}, root_markers = {".luarc.json", ".luarc.jsonc", ".git"}, settings = {Lua = {runtime = {version = "LuaJIT"}, workspace = {library = {vim.env.VIMRUNTIME, "${3rd}/luv/library"}, checkThirdParty = false}, diagnostics = {globals = {"MiniTest"}}}}}}
