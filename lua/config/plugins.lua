-- Generated from fnl/config/plugins.fnl by make fennel. Edit the Fennel source.
local specs = {{src = "https://github.com/ibhagwan/fzf-lua"}, {version = "main", src = "https://github.com/nvim-treesitter/nvim-treesitter"}, {version = "main", src = "https://github.com/nvim-treesitter/nvim-treesitter-textobjects"}, {src = "https://github.com/nvim-treesitter/nvim-treesitter-context"}, {src = "https://github.com/tpope/vim-surround"}, {src = "https://github.com/tpope/vim-repeat"}, {src = "https://github.com/tpope/vim-fugitive"}, {src = "https://github.com/coder/claudecode.nvim"}, {src = "https://github.com/folke/which-key.nvim"}, {src = "https://github.com/nvim-mini/mini.nvim"}, {src = "https://github.com/folke/flash.nvim"}, {name = "rose-pine", src = "https://github.com/rose-pine/neovim"}, {src = "https://github.com/savq/melange-nvim"}, {src = "https://github.com/54L1M/Oshen.nvim"}}
local parsers = {"go", "gomod", "java", "javascript", "typescript", "tsx", "python", "lua", "fennel"}
local function configure(module, ...)
  return require(module).setup(...)
end
local function treesitter_lang(filetype)
  local lang = vim.treesitter.language.get_lang(filetype)
  if (lang and vim.tbl_contains(parsers, lang)) then
    return lang
  else
    return nil
  end
end
local function setup_treesitter()
  require("nvim-treesitter").install(parsers)
  do
    local group_2_ = vim.api.nvim_create_augroup("config.treesitter", {clear = true})
    local function _3_(ev)
      local lang = treesitter_lang(ev.match)
      if lang then
        pcall(vim.treesitter.start, ev.buf, lang)
      else
      end
      return nil
    end
    vim.api.nvim_create_autocmd("FileType", {callback = _3_, group = group_2_})
  end
  configure("nvim-treesitter-textobjects", {select = {lookahead = true}, move = {set_jumps = true}})
  return configure("treesitter-context", {max_lines = 3})
end
local function setup_fzf()
  local function _6_(_5_)
    local kind = _5_.kind
    if (kind == "zoxide") then
      return {fzf_opts = {["--no-sort"] = true}}
    else
      return {}
    end
  end
  return configure("fzf-lua", {defaults = {formatter = "path.filename_first"}, ui_select = _6_, keymap = {builtin = {true, ["<C-d>"] = "preview-half-page-down", ["<C-u>"] = "preview-half-page-up"}, fzf = {true, ["ctrl-d"] = "preview-half-page-down", ["ctrl-u"] = "preview-half-page-up"}}})
end
local function setup_hipatterns()
  local hipatterns = require("mini.hipatterns")
  local highlighters
  do
    local tbl_21_ = {}
    for _, name in ipairs({"Fixme", "Hack", "Todo", "Note"}) do
      local k_22_, v_23_ = name:lower(), {pattern = ("%f[%w]()" .. name:upper() .. "()%f[%W]"), group = ("MiniHipatterns" .. name)}
      if ((k_22_ ~= nil) and (v_23_ ~= nil)) then
        tbl_21_[k_22_] = v_23_
      else
      end
    end
    highlighters = tbl_21_
  end
  highlighters.hex_color = hipatterns.gen_highlighter.hex_color({style = "inline"})
  return hipatterns.setup({highlighters = highlighters})
end
local function setup_indentscope()
  local scope = require("mini.indentscope")
  return scope.setup({symbol = "\226\148\138", draw = {animation = scope.gen_animation.none()}, mappings = {object_scope = "", object_scope_with_border = "", goto_top = "", goto_bottom = ""}})
end
local function setup_editing()
  configure("mini.pairs")
  configure("mini.splitjoin")
  configure("mini.bufremove")
  configure("mini.move")
  configure("mini.align", {mappings = {start = "", start_with_preview = "<Leader>oa"}})
  configure("mini.operators", {evaluate = {prefix = "<Leader>o="}, exchange = {prefix = "<Leader>ox"}, multiply = {prefix = "<Leader>od"}, replace = {prefix = "<Leader>or"}, sort = {prefix = "<Leader>os"}})
  setup_hipatterns()
  setup_indentscope()
  configure("mini.ai", {custom_textobjects = {m = {{"%b()", "%b[]", "%b{}", "%b\"\"", "%b''", "%b``"}, "^.().*().$"}}, mappings = {around = "", inside = "", around_next = "", inside_next = "", around_last = "", inside_last = "", goto_left = "", goto_right = ""}})
  configure("flash", {labels = "arstneiodhgm", label = {uppercase = false}, modes = {char = {enabled = false}, search = {enabled = false}}})
  return configure("mini.diff", {view = {style = "sign", signs = {add = "\226\150\141", change = "\226\150\141", delete = "\226\150\148"}}, mappings = {goto_first = "[G", goto_prev = "[g", goto_next = "]g", goto_last = "]G"}})
end
local function setup_which_key()
  return configure("which-key", {preset = "classic", delay = 250, icons = {mappings = false}, plugins = {spelling = {enabled = false}, marks = false}, triggers = {{"<Leader>", mode = {"n", "x"}}, {"<C-w>", mode = "n"}, {"g", mode = {"n", "x"}}, {"z", mode = {"n", "x"}}, {"]", mode = "n"}, {"[", mode = "n"}, {"\"", mode = "n"}, {"<C-r>", mode = "i"}}, spec = {{"<Leader>w", group = "window", proxy = "<C-w>"}, {"<Leader>o", group = "text operations", mode = {"n", "x"}}, {"<Leader>om", group = "move text", mode = {"n", "x"}}}})
end
local function setup()
  vim.pack.add(specs)
  setup_treesitter()
  setup_fzf()
  setup_editing()
  configure("claudecode", {terminal = {provider = "native"}})
  setup_which_key()
  configure("oshen")
  return vim.cmd.colorscheme("redshift-midnight")
end
return {specs = specs, parsers = parsers, treesitter_lang = treesitter_lang, setup = setup}
