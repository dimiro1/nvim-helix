;; Teach LuaLS about Neovim's LuaJIT runtime, APIs and MiniTest globals.
{:name :lua_ls
 :server
 {:cmd [:lua-language-server]
  :filetypes [:lua]
  :root_markers [".luarc.json" ".luarc.jsonc" ".git"]
  :settings {:Lua {:runtime {:version :LuaJIT}
                   :workspace {:checkThirdParty false
                               :library [vim.env.VIMRUNTIME "${3rd}/luv/library"]}
                   :diagnostics {:globals [:MiniTest]}}}}}
