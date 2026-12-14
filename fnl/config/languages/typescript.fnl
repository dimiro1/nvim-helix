;; Use one language server for JavaScript, TypeScript and their React files.
{:server {:cmd [:typescript-language-server "--stdio"]
          :filetypes [:javascript :javascriptreact :typescript :typescriptreact]
          :root_markers ["tsconfig.json" "jsconfig.json" "package.json" ".git"]}}
