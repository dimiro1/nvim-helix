-- Generated from fnl/config/options.fnl by make fennel. Edit the Fennel source.
local defaults = {number = true, relativenumber = true, signcolumn = "yes", updatetime = 250, ignorecase = true, smartcase = true, splitright = true, splitbelow = true, showtabline = 0, winborder = "single", tabstop = 4, shiftwidth = 4, wrap = true, linebreak = true, breakindent = true, sessionoptions = {"blank", "buffers", "curdir", "folds", "help", "tabpages", "winsize"}, autocomplete = true, complete = {"o^10", ".^5", "w^5", "b^5"}, completeopt = {"menuone", "noselect", "fuzzy", "popup"}, wildmode = {"noselect:lastused", "full"}, wildcharm = 26, showmode = false}
for name, value in vim.spairs(defaults) do
  vim.o[name] = value
end
vim.opt.shortmess:append("cS")
vim.opt.wildoptions:append("fuzzy")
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
