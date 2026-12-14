-- Generated from fnl/config/options.fnl by make fennel. Edit the Fennel source.
do
  vim.o["number"] = true
  vim.o["relativenumber"] = true
  vim.o["signcolumn"] = "yes"
  vim.o["updatetime"] = 250
  vim.o["ignorecase"] = true
  vim.o["smartcase"] = true
  vim.o["splitright"] = true
  vim.o["splitbelow"] = true
  vim.o["showmode"] = false
  vim.o["showtabline"] = 0
  vim.o["winborder"] = "single"
  vim.o["tabstop"] = 4
  vim.o["shiftwidth"] = 4
  vim.o["wrap"] = true
  vim.o["linebreak"] = true
  vim.o["breakindent"] = true
  vim.o["sessionoptions"] = {"blank", "buffers", "curdir", "folds", "help", "tabpages", "winsize"}
  vim.o["autocomplete"] = true
  vim.o["complete"] = {"o^10", ".^5", "w^5", "b^5"}
  vim.o["completeopt"] = {"menuone", "noselect", "fuzzy", "popup"}
  vim.o["wildmode"] = {"noselect:lastused", "full"}
  vim.o["wildcharm"] = 26
  vim.opt.shortmess:append("cS")
  vim.opt.wildoptions:append("fuzzy")
end
for _, side in ipairs({"top", "bottom", "left", "right"}) do
  vim.g[("neovide_padding_" .. side)] = 15
end
vim.g.neovide_input_macos_option_key_is_meta = "both"
do
  local group_1_ = vim.api.nvim_create_augroup("config.cmdlinecomplete", {clear = true})
  local function _2_()
    vim.fn.wildtrigger()
    return nil
  end
  vim.api.nvim_create_autocmd("CmdlineChanged", {pattern = {":", "/", "\\?"}, callback = _2_, group = group_1_})
end
vim.diagnostic.config({severity_sort = true, signs = true, virtual_text = {current_line = false}, virtual_lines = {current_line = true}})
local function enable_ui2()
  return require("vim._core.ui2").enable()
end
enable_ui2()
return {enable_ui2 = enable_ui2}
