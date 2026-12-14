-- Generated from fnl/tests/test_explorer.fnl by make fennel. Edit the Fennel source.
local T, child = dofile("tests/helpers/editor.lua")
local eq = require("mini.test").expect.equality
local explorer = require("config.explorer")
local function tree(dirs, files, ignore)
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  for _, dir in ipairs(dirs) do
    vim.fn.mkdir(vim.fs.joinpath(root, dir), "p")
  end
  for _, file in ipairs(files) do
    vim.fn.writefile({}, vim.fs.joinpath(root, file))
  end
  if ignore then
    vim.fn.writefile({ignore}, (root .. "/.gitignore"))
    eq(vim.system({"git", "-C", root, "init", "-q"}):wait().code, 0)
  else
  end
  return assert(vim.uv.fs_realpath(root))
end
local function current_path()
  return vim.fs.normalize(child.api.nvim_buf_get_name(0), {plain = true})
end
local function _2_()
  for _, name in ipairs({"dir_entries", "explorer", "directories", "explorer_buffer_dir", "browse_workspace"}) do
    eq(type(explorer[name]), "function", name)
  end
  return nil
end
T["the explorer is wired"] = _2_
local function _3_()
  local base = tree({"elsewhere", "project #1 | notes/src"}, {})
  local root = (base .. "/project #1 | notes")
  local file = (root .. "/src/main.txt")
  local cwd = (base .. "/elsewhere")
  eq(vim.system({"git", "-C", root, "init", "-q"}):wait().code, 0)
  child.fn.writefile({"file"}, file)
  child.fn.chdir(cwd)
  child.cmd(("edit " .. child.fn.fnameescape(file)))
  child.type_keys("<Space>E")
  eq(child.bo.filetype, "directory")
  eq(child.bo.modifiable, false)
  eq(current_path(), root)
  eq(child.fn.getcwd(), root)
  eq(child.fn.getcwd(0), cwd)
  assert((child.fn.search("^src/$", "cw") > 0))
  child.type_keys("<CR>")
  eq(current_path(), (root .. "/src"))
  eq(child.api.nvim_buf_get_lines(0, 0, -1, false), {"main.txt"})
  child.type_keys("-")
  eq(current_path(), root)
  eq(child.api.nvim_get_current_line(), "src/")
  child.type_keys("<C-^>")
  return eq(child.api.nvim_buf_get_name(0), file)
end
T["Space E opens the project root in the built-in directory browser"] = _3_
local function _4_()
  local root = tree({"zeta", "alpha"}, {"b.txt", "a.txt"})
  return eq(explorer.dir_entries(root), {"../", "alpha/", "zeta/", "a.txt", "b.txt"})
end
T["dir_entries lists parent, then dirs, then files, sorted"] = _4_
local function _5_()
  return eq(explorer.dir_entries(tree({}, {})), {"../"})
end
T["dir_entries of an empty directory offers only the parent"] = _5_
local function _6_()
  local root = tree({"node_modules", "src"}, {}, "node_modules")
  return eq(explorer.dir_entries(root), {"../", "src/", ".gitignore"})
end
T["dir_entries hides .git and gitignored entries"] = _6_
local function _7_()
  local root = tree({"a", "b/c", "vendor"}, {"z.txt", "a/x.txt", "b/c/y.txt", "vendor/v.txt"}, "vendor")
  return eq(explorer.directory_entries(root):wait(5000), {".", "a", "b/c"})
end
T["directory_entries finds directories recursively, minus .git and ignored"] = _7_
local function defer_scan()
  local browser = require("config.explorer")
  vim.g.menus = 0
  local function _8_()
    vim.g.menus = (vim.g.menus + 1)
    return nil
  end
  vim.ui.select = _8_
  local function _9_()
    local function _10_()
      vim.async.await(vim.schedule)
      return {"src"}
    end
    return vim.async.run(_10_)
  end
  browser.directory_entries = _9_
  return nil
end
local function _11_()
  child.lua_func(defer_scan)
  local function _12_()
    local browser = require("config.explorer")
    local first = browser.directories()
    local second = browser.directories()
    assert((vim.g.menus == 0))
    local ok, err = first:pwait(5000)
    assert((not ok and (err == "closed")))
    second:wait(5000)
    return nil
  end
  child.lua_func(_12_)
  return eq(child.g.menus, 1)
end
T["a new directory scan supersedes the pending picker"] = _11_
local function _13_()
  child.lua_func(defer_scan)
  local function _14_()
    local project = require("config.project")
    local root = "original"
    local function _15_()
      return root
    end
    project.root = _15_
    local task = require("config.explorer").directories()
    root = "elsewhere"
    task:wait(5000)
    return nil
  end
  child.lua_func(_14_)
  return eq(child.g.menus, 0)
end
T["a scan from another project cannot open a picker"] = _13_
local function _16_()
  child.lua_func(defer_scan)
  local function _17_()
    local browser = require("config.explorer")
    local task = browser.directories()
    vim.cmd.vsplit()
    local win = vim.api.nvim_get_current_win()
    task:wait(5000)
    assert(((vim.g.menus == 0) and (win == vim.api.nvim_get_current_win())))
    browser.directories():wait(5000)
    return nil
  end
  child.lua_func(_17_)
  return eq(child.g.menus, 1)
end
T["a scan from another window cannot take focus even in the same project"] = _16_
local function _18_()
  local function retry()
    local browser = require("config.explorer")
    local logs = {}
    local attempt = 0
    local function _19_(msg, level)
      return table.insert(logs, {msg, level})
    end
    vim.notify = _19_
    local function _20_()
      return error("unexpected picker")
    end
    vim.ui.select = _20_
    local function _21_()
      attempt = (attempt + 1)
      local function _22_()
        if (attempt == 1) then
          error("scan failed", 0)
        else
        end
        return {}
      end
      return vim.async.run(_22_)
    end
    browser.directory_entries = _21_
    assert(not browser.directories():pwait(5000))
    browser.directories():wait(5000)
    return logs
  end
  return eq(child.lua_func(retry), {{"scan failed", vim.log.levels.ERROR}})
end
T["a failed scan reports its error and an empty retry stays quiet"] = _18_
local function _24_()
  local root = tree({"nested"}, {})
  local file = (root .. "/nested/note #2 | draft.txt")
  child.fn.writefile({"directory fixture"}, file)
  child.fn.chdir(root)
  local function _25_()
    local choices = {}
    local function _26_(items, opts, choose)
      local item = items[#items]
      table.insert(choices, {opts.kind, item})
      local buf = (opts.preview_item and opts.preview_item(item).buf)
      if buf then
        vim.g.preview = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
      else
      end
      choose(item)
      if buf then
        vim.g.disposed = not vim.api.nvim_buf_is_valid(buf)
        vim.g.choices = choices
        return nil
      else
        return nil
      end
    end
    vim.ui.select = _26_
    return nil
  end
  child.lua_func(_25_)
  child.type_keys("<Space>e")
  local function _29_()
    return ("table" == type(child.g.choices))
  end
  eq(vim.wait(5000, _29_, 10), true)
  eq(child.g.choices, {{"directories", "nested"}, {"explorer", "note #2 | draft.txt"}})
  eq(child.g.preview, {"directory fixture"})
  eq(child.g.disposed, true)
  return eq(current_path(), file)
end
T["Space e opens the selected directory and previews and opens a literal path"] = _24_
local function preview_buffer(line)
  local found = nil
  local function _30_()
    local function _31_(buf)
      return (vim.api.nvim_buf_is_loaded(buf) and (vim.bo[buf].buftype == "nofile") and (vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == line))
    end
    found = vim.iter(vim.api.nvim_list_bufs()):find(_31_)
    return (found ~= nil)
  end
  assert(vim.wait(5000, _30_, 20))
  return found
end
local function _32_()
  child.o.columns = 120
  child.o.lines = 35
  local dir = tree({}, {})
  for _, suffix in ipairs({"first", "second"}) do
    child.fn.writefile({("preview fixture " .. suffix)}, (dir .. "/target-" .. suffix .. ".txt"))
  end
  local function _33_(path)
    local fzf = require("fzf-lua")
    fzf.deregister_ui_select()
    fzf.register_ui_select({preview_type = "native"})
    return require("config.explorer").explorer(path)
  end
  child.lua_func(_33_, dir)
  local function _34_()
    return (child.bo.filetype == "fzf")
  end
  eq(vim.wait(5000, _34_, 20), true)
  child.type_keys("target")
  local buf = child.lua_func(preview_buffer, "preview fixture first")
  child.type_keys("<Down>")
  eq(child.lua_func(preview_buffer, "preview fixture second"), buf)
  child.type_keys("<C-c>")
  local function _35_()
    return not child.api.nvim_buf_is_valid(buf)
  end
  return eq(vim.wait(5000, _35_, 20), true)
end
T["terminal previews reuse a scratch buffer and release it on cancel"] = _32_
return T
