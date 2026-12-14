;; Start fennel-ls at the project config or Git root.
{:name :fennel_ls
 :server {:cmd [:fennel-ls]
          :filetypes [:fennel]
          :root_markers ["flsproject.fnl" ".git"]}}
