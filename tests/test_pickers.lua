-- Verify picker roots, prompts, preview lifetime and fzf-lua integration.
local T, child = dofile('tests/helpers/editor.lua')

local eq = MiniTest.expect.equality

T['Space / accepts input after an empty search and Ctrl-g switches modes'] = function()
  child.o.columns = 140
  child.o.lines = 35
  child.lua([[
    local root = vim.fn.tempname() .. '/test project'
    vim.fn.mkdir(root .. '/.git', 'p')
    vim.fn.mkdir(root .. '/lib', 'p')
    vim.fn.writefile({ 'Start here' }, root .. '/TODO.md')
    vim.fn.writefile({ 'first line', 'function example()' }, root .. '/lib/example.txt')
    vim.cmd.edit(vim.fn.fnameescape(root .. '/TODO.md'))
  ]])

  local function wait_for_picker(header, result)
    eq(child.lua([[
      local header, result = ...
      return vim.wait(5000, function()
        if vim.bo.filetype ~= 'fzf' or vim.fn.mode() ~= 't' then return false end
        local screen = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n')
        return screen:find(header, 1, true) and screen:find(result, 1, true) ~= nil
      end, 20)
    ]], { header, result }), true)
  end

  child.type_keys('<Space>/')
  wait_for_picker('Fuzzy Search', '0/0')
  -- Typing immediately can skip the empty-result preview callback that used to hang.
  vim.wait(300)
  child.type_keys('func')
  wait_for_picker('Fuzzy Search', 'example.txt')
  child.type_keys('<C-g>')
  wait_for_picker('Regex Search', 'example.txt')
  child.type_keys('<C-g>')
  wait_for_picker('Fuzzy Search', 'example.txt')
  child.type_keys('<CR>')
  eq(child.lua_get([[vim.wait(5000, function()
    return vim.fn.expand('%:t') == 'example.txt' and vim.fn.line('.') == 2
  end, 20)]]), true)
end

T['path_preview reuses its scratch buffer and disposes of it on close'] = function()
  local got = child.lua_get([[(function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, 'p')
    local file = dir .. '/entry.lua'
    vim.fn.writefile({ 'return true' }, file)
    local preview, close = require('config.pickers').path_preview()
    local file_buf = preview(file).buf
    local file_lines = vim.api.nvim_buf_get_lines(file_buf, 0, -1, false)
    local filetype = vim.bo[file_buf].filetype
    local dir_buf = preview(dir).buf
    local dir_lines = vim.api.nvim_buf_get_lines(dir_buf, 0, -1, false)
    local dir_filetype = vim.bo[dir_buf].filetype
    local missing = preview(dir .. '/missing').buf == nil
    close()
    return {
      file_lines, filetype, file_buf == dir_buf, dir_lines, dir_filetype,
      missing, vim.api.nvim_buf_is_valid(dir_buf),
    }
  end)()]])
  eq(got, { { 'return true' }, 'lua', true, { 'entry.lua' }, '', true, false })
end

T['path_preview skips binary files and recovers after the scratch buffer is wiped'] = function()
  child.lua([[
    local file = vim.fn.tempname()
    local preview, close = require('config.pickers').path_preview()
    vim.fn.writefile({ 'a\nb' }, file, 'b')
    assert(preview(file).buf == nil)
    vim.fn.writefile({ 'plain text' }, file)
    local first = preview(file).buf
    vim.api.nvim_buf_delete(first, { force = true })
    local second = preview(file).buf
    assert(first ~= second and vim.api.nvim_buf_is_loaded(second))
    close()
    close()
    assert(not vim.api.nvim_buf_is_valid(second))
  ]])
end

T['project pickers resolve roots on each call and files_cwd follows the editor'] = function()
  child.lua([[
    local pickers = require('config.pickers')
    local workspace = require('config.worktrees')
    local fzf = require('fzf-lua')
    local root = '/first'
    workspace.workspace_root = function() return root end
    local calls = {}
    local function record(opts) table.insert(calls, opts) end
    fzf.files, fzf.live_grep, fzf.git_status = record, record, record
    pickers.files()
    root = '/second'
    pickers.files()
    pickers.global_search()
    pickers.changed_files()
    pickers.files_cwd()
    assert(calls[1].cwd == '/first' and calls[1].hidden)
    assert(calls[2].cwd == root and calls[2].hidden)
    assert(calls[3].cwd == root and calls[4].cwd == root)
    assert(calls[5].cwd == vim.uv.cwd() and calls[5].hidden)
  ]])
end

T['the core picker set is wired'] = function()
  local missing = child.lua_get([[(function()
    local names = {
      'files', 'files_cwd', 'buffers', 'jumps', 'changed_files',
      'document_symbols', 'workspace_symbols',
      'diagnostics_buffer', 'diagnostics_workspace',
      'global_search', 'command_palette', 'resume',
      'definitions', 'type_definitions', 'implementations', 'references',
    }
    local pickers, out = require('config.pickers'), {}
    for _, name in ipairs(names) do
      if type(pickers[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['the module-backed pickers are re-exported through the registry'] = function()
  local missing = child.lua_get([[(function()
    local names = { 'directories', 'explorer_buffer_dir', 'zoxide', 'worktrees' }
    local pickers, out = require('config.pickers'), {}
    for _, name in ipairs(names) do
      if type(pickers[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

T['PROMPTS labels every name-driven picker with a uniform Name> standard'] = function()
  local problems = child.lua_get([[(function()
    local P = require('config.pickers').PROMPTS
    local expected = {
      'files', 'files_cwd', 'buffers', 'jumps', 'changed_files',
      'document_symbols', 'workspace_symbols', 'diagnostics_buffer',
      'diagnostics_workspace', 'global_search', 'command_palette',
      'definitions', 'type_definitions', 'implementations', 'references',
      'zoxide', 'worktrees',
    }
    local out = {}
    for _, name in ipairs(expected) do
      if not P[name] then out[#out + 1] = name .. ': missing' end
    end
    -- Every label is title-cased and ends with the shared `> ` cap.
    for name, prompt in pairs(P) do
      if type(prompt) ~= 'string' or not prompt:match('^%u.*> $') then
        out[#out + 1] = name .. ': ' .. tostring(prompt)
      end
    end
    table.sort(out)
    return out
  end)()]])
  eq(problems, {})
end

T['each core picker emits its standard prompt'] = function()
  local mismatches = child.lua_get([[(function()
    -- registry name -> the fzf-lua picker it delegates to
    local fns = {
      files = 'files', files_cwd = 'files', buffers = 'buffers', jumps = 'jumps',
      changed_files = 'git_status', document_symbols = 'lsp_document_symbols',
      workspace_symbols = 'lsp_live_workspace_symbols',
      diagnostics_buffer = 'diagnostics_document',
      diagnostics_workspace = 'diagnostics_workspace', global_search = 'live_grep',
      definitions = 'lsp_definitions', type_definitions = 'lsp_typedefs',
      implementations = 'lsp_implementations', references = 'lsp_references',
    }
    local fzf, last = require('fzf-lua'), nil
    for _, fn in pairs(fns) do fzf[fn] = function(o) last = o or {} end end
    local pickers, out = require('config.pickers'), {}
    for picker in pairs(fns) do
      last = nil
      pickers[picker]()
      if not last or last.prompt ~= pickers.PROMPTS[picker] then
        out[#out + 1] = picker .. ': ' .. tostring(last and last.prompt)
      end
    end
    table.sort(out)
    return out
  end)()]])
  eq(mismatches, {})
end

T['fzf-lua provides every picker the wiring calls'] = function()
  local missing = child.lua_get([[(function()
    local fzf, out = require('fzf-lua'), {}
    for _, name in ipairs({
      'files', 'buffers', 'jumps', 'git_status',
      'lsp_document_symbols', 'lsp_live_workspace_symbols',
      'diagnostics_document', 'diagnostics_workspace',
      'live_grep', 'resume',
      'lsp_definitions', 'lsp_typedefs', 'lsp_implementations', 'lsp_references',
    }) do
      if type(fzf[name]) ~= 'function' then table.insert(out, name) end
    end
    return out
  end)()]])
  eq(missing, {})
end

return T
