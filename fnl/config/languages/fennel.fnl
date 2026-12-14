;; Start fennel-ls at the project config or Git root.
{:server {:cmd [:fennel-ls]
          :filetypes [:fennel]
          :root_markers ["flsproject.fnl" ".git"]}}
