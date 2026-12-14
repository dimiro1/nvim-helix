-- Generated from fnl/config/termbg.fnl by make fennel. Edit the Fennel source.
local osc_reset = "\27]111\27\\"
local applied = false
local function osc_set(bg)
  if bg then
    return string.format("\27]11;#%06x\27\\", bg)
  else
    return nil
  end
end
local function background()
  return vim.api.nvim_get_hl(0, {name = "Normal", link = false}).bg
end
local function tui_attached_3f()
  local attached = false
  for _, ui in ipairs(vim.api.nvim_list_uis()) do
    attached = (attached or ui.stdout_tty)
  end
  return attached
end
local function write(seq)
  io.stdout:write(seq)
  return nil
end
local function report()
  if tui_attached_3f() then
    local seq = (osc_set(background()) or osc_reset)
    write(seq)
    applied = (seq ~= osc_reset)
    return seq
  else
    return nil
  end
end
local function reset()
  if applied then
    applied = false
    write(osc_reset)
    return osc_reset
  else
    return nil
  end
end
local active = nil
local function enabled()
  return (active == true)
end
local function sync()
  if active then
    return report()
  else
    return nil
  end
end
local function enable()
  if not active then
    do
      local group_5_ = vim.api.nvim_create_augroup("config.termbg", {clear = true})
      local function _6_()
        report()
        return nil
      end
      vim.api.nvim_create_autocmd({"UIEnter", "ColorScheme", "VimResume"}, {callback = _6_, group = group_5_})
      local function _7_()
        reset()
        return nil
      end
      vim.api.nvim_create_autocmd({"UILeave", "VimSuspend"}, {callback = _7_, group = group_5_})
    end
    active = true
    if (vim.v.vim_did_enter == 1) then
      return report()
    else
      return nil
    end
  else
    return nil
  end
end
local function disable()
  if active then
    vim.api.nvim_del_augroup_by_name("config.termbg")
    reset()
  else
  end
  active = false
  return nil
end
local function toggle()
  if active then
    return disable()
  else
    return enable()
  end
end
local function setup()
  vim.api.nvim_create_user_command("TermBackgroundToggle", toggle, {desc = "Toggle terminal background sync with the colorscheme"})
  if (active == nil) then
    return enable()
  else
    return nil
  end
end
return {osc_set = osc_set, osc_reset = osc_reset, background = background, write = write, sync = sync, reset = reset, setup = setup, enabled = enabled, enable = enable, disable = disable, toggle = toggle}
