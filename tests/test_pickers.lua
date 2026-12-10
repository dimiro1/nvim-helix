local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      child.restart({ '-u', 'init.lua' })
    end,
    post_once = child.stop,
  },
})

local eq = MiniTest.expect.equality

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
