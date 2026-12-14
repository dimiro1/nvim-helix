-- Generated from fnl/config/languages/typescript.fnl by make fennel. Edit the Fennel source.
return {name = "ts_ls", server = {cmd = {"typescript-language-server", "--stdio"}, filetypes = {"javascript", "javascriptreact", "typescript", "typescriptreact"}, root_markers = {"tsconfig.json", "jsconfig.json", "package.json", ".git"}}}
