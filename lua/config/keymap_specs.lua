-- Generated from fnl/config/keymap_specs.fnl by make fennel. Edit the Fennel source.
local actions = require("config.keymap_actions")
local function pick(name)
  local function _1_()
    return require("config.pickers")[name]()
  end
  return _1_
end
local function _2_()
  return require("mini.bufremove").delete()
end
local function _3_()
  return require("config.explorer").browse_workspace()
end
local function _4_()
  return require("mini.diff").toggle_overlay(0)
end
local function _5_()
  return require("config.permalink").copy()
end
local function _6_()
  return require("config.permalink").open()
end
local function _7_()
  return require("config.lsp").hover()
end
local function _8_()
  return require("flash").jump()
end
local function _9_()
  return require("which-key").show({keys = "<C-w>"})
end
local function _10_()
  return require("config.zoom").toggle()
end
local function _11_()
  return require("config.terminal").toggle()
end
local function _12_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@function.inner", "textobjects")
end
local function _13_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@function.outer", "textobjects")
end
local function _14_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@class.inner", "textobjects")
end
local function _15_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@class.outer", "textobjects")
end
local function _16_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@parameter.inner", "textobjects")
end
local function _17_()
  return require("nvim-treesitter-textobjects.select").select_textobject("@parameter.outer", "textobjects")
end
local function _18_()
  return require("nvim-treesitter-textobjects.move").goto_next_start("@function.outer", "textobjects")
end
local function _19_()
  return require("nvim-treesitter-textobjects.move").goto_previous_start("@function.outer", "textobjects")
end
local function _20_()
  return require("nvim-treesitter-textobjects.move").goto_next_start("@class.outer", "textobjects")
end
local function _21_()
  return require("nvim-treesitter-textobjects.move").goto_previous_start("@class.outer", "textobjects")
end
local function _22_()
  return require("nvim-treesitter-textobjects.move").goto_next_start("@parameter.inner", "textobjects")
end
local function _23_()
  return require("nvim-treesitter-textobjects.move").goto_previous_start("@parameter.inner", "textobjects")
end
return {{"n", "<Leader>f", pick("files"), "Open file picker (workspace root)"}, {"n", "<Leader>F", pick("files_cwd"), "Open file picker (current dir)"}, {"n", "<Leader>b", pick("buffers"), "Open buffer picker"}, {"n", "<Leader>q", _2_, "Close buffer (keep splits)"}, {"n", "<Leader>j", pick("jumps"), "Open jumplist picker"}, {"n", "<Leader>s", pick("document_symbols"), "Open symbol picker"}, {"n", "<Leader>S", pick("workspace_symbols"), "Open workspace symbol picker"}, {"n", "<Leader>d", pick("diagnostics_buffer"), "Open diagnostic picker (buffer)"}, {"n", "<Leader>D", pick("diagnostics_workspace"), "Open diagnostic picker (workspace)"}, {"n", "<Leader>/", pick("global_search"), "Global search in workspace"}, {"n", "<Leader>?", pick("command_palette"), "Open command palette"}, {"n", "<Leader>'", pick("resume"), "Open last picker"}, {"n", "<Leader>e", pick("directories"), "Search directories in workspace"}, {"n", "<Leader>E", _3_, "Browse workspace directory"}, {"n", "<Leader>z", pick("zoxide"), "Open recent directory picker (zoxide)"}, {"n", "<Leader>W", pick("worktrees"), "Open worktree picker (switch workspace)"}, {"n", "<Leader>.", pick("explorer_buffer_dir"), "Open file explorer (buffer's directory)"}, {"n", "<Leader>g", pick("changed_files"), "Open changed file picker"}, {"n", "<Leader>G", _4_, "Toggle git diff overlay"}, {{"n", "x"}, "<Leader>l", _5_, "Copy git permalink"}, {{"n", "x"}, "<Leader>L", _6_, "Open git permalink in browser"}, {"n", "gd", pick("definitions"), "Goto definition"}, {"n", "gy", pick("type_definitions"), "Goto type definition"}, {"n", "gi", pick("implementations"), "Goto implementation"}, {"n", "gr", pick("references"), "Goto references"}, {"n", "<Leader>k", _7_, "Show docs under cursor"}, {"n", "<Leader>r", vim.lsp.buf.rename, "Rename symbol"}, {{"n", "x"}, "<Leader>a", vim.lsp.buf.code_action, "Apply code action"}, {{"n", "x"}, "<Leader>y", "\"+y", "Yank to clipboard"}, {"n", "<Leader>Y", "\"+yy", "Yank line to clipboard"}, {{"n", "x"}, "<Leader>p", "\"+p", "Paste clipboard after"}, {"n", "<Leader>P", "\"+P", "Paste clipboard before"}, {"x", "<Leader>R", "\"+p", "Replace selection with clipboard"}, {"n", "<Leader>c", "gcc", "Toggle comment", remap = true}, {"x", "<Leader>c", "gc", "Toggle comment", remap = true}, {{"n", "x"}, "<Leader>omh", actions.move_text("left"), "Move text left"}, {{"n", "x"}, "<Leader>omj", actions.move_text("down"), "Move text down"}, {{"n", "x"}, "<Leader>omk", actions.move_text("up"), "Move text up"}, {{"n", "x"}, "<Leader>oml", actions.move_text("right"), "Move text right"}, {"n", "<Esc><Esc>", "<Cmd>nohlsearch<CR>", "Clear search highlights"}, {{"n", "x"}, "gw", _8_, "Jump (flash)"}, {{"x", "o"}, "iq", actions.pair_textobject("i", "q"), "Quotes (inner)"}, {{"x", "o"}, "aq", actions.pair_textobject("a", "q"), "Quotes (around)"}, {{"x", "o"}, "im", actions.pair_textobject("i", "m"), "Surrounding pair (inner)"}, {{"x", "o"}, "am", actions.pair_textobject("a", "m"), "Surrounding pair (around)"}, {"n", "<Leader>w", _9_, "Window mode"}, {"n", "<C-w><", actions.resize_width("<"), "Move vertical separator left"}, {"n", "<C-w>>", actions.resize_width(">"), "Move vertical separator right"}, {"n", "<C-w>1", actions.window_number(1), "Go to window 1"}, {"n", "<C-w>2", actions.window_number(2), "Go to window 2"}, {"n", "<C-w>3", actions.window_number(3), "Go to window 3"}, {"n", "<C-w>4", actions.window_number(4), "Go to window 4"}, {{"n", "i", "t"}, "<C-1>", actions.window_number(1), "Go to window 1"}, {{"n", "i", "t"}, "<C-2>", actions.window_number(2), "Go to window 2"}, {{"n", "i", "t"}, "<C-3>", actions.window_number(3), "Go to window 3"}, {{"n", "i", "t"}, "<C-4>", actions.window_number(4), "Go to window 4"}, {"n", "<C-w>m", _10_, "Zoom window (toggle)"}, {{"n", "t"}, "<C-\\>", _11_, "Toggle floating terminal"}, {"t", "<Esc><Esc>", "<C-\\><C-n>", "Leave terminal mode"}, {"i", "<Tab>", actions.tab, "Accept completion, jump to next snippet field, or indent", expr = true}, {"i", "<CR>", actions.enter, "Accept highlighted completion or start a new line", expr = true, replace_keycodes = false}, {"c", "<C-n>", actions.cmdline_keys("<C-z>", "<C-n>"), "Next cmdline completion, else newer history", expr = true}, {"c", "<Up>", actions.cmdline_keys("<C-e><S-Up>", "<S-Up>"), "Older cmdline history", expr = true}, {"c", "<Down>", actions.cmdline_keys("<C-e><S-Down>", "<S-Down>"), "Newer cmdline history", expr = true}, {"c", "<C-k>", actions.delete_to_end, "Delete cmdline from cursor to end", expr = true}, {"c", "<C-a>", actions.cmdline_keys("<C-e><Home>", "<Home>"), "Cursor to start of cmdline", expr = true}, {"c", "<C-e>", actions.cmdline_keys("<C-e><End>", "<End>"), "Cursor to end of cmdline", expr = true}, {{"x", "o"}, "if", _12_, "Function (inner)"}, {{"x", "o"}, "af", _13_, "Function (around)"}, {{"x", "o"}, "ic", _14_, "Type (inner)"}, {{"x", "o"}, "ac", _15_, "Type (around)"}, {{"x", "o"}, "ia", _16_, "Argument (inner)"}, {{"x", "o"}, "aa", _17_, "Argument (around)"}, {{"n", "x", "o"}, "]f", _18_, "Next function"}, {{"n", "x", "o"}, "[f", _19_, "Previous function"}, {{"n", "x", "o"}, "]t", _20_, "Next type"}, {{"n", "x", "o"}, "[t", _21_, "Previous type"}, {{"n", "x", "o"}, "]a", _22_, "Next argument"}, {{"n", "x", "o"}, "[a", _23_, "Previous argument"}}
