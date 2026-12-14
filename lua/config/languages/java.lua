-- Generated from fnl/config/languages/java.fnl by make fennel. Edit the Fennel source.
local api = vim.api
local server = {cmd = {"jdtls"}, filetypes = {"java"}, root_markers = {"settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts", "pom.xml", "mvnw", "gradlew", ".git"}, init_options = {extendedClientCapabilities = {classFileContentsSupport = true}}}
local function class_contents(client, uri, buf)
  local reply = client:request_sync("java/classFileContents", {uri = uri}, 5000, buf)
  return ((reply and reply.result) or "")
end
local function open_jdt_class(buf, uri)
  local client = vim.lsp.get_clients({name = "jdtls"})[1]
  if client then
    local lines = vim.split(class_contents(client, uri, buf), "\n", {plain = true})
    local opts = vim.bo[buf]
    opts.modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    opts.filetype = "java"
    opts.modifiable = false
    opts.modified = false
    return vim.lsp.buf_attach_client(buf, client.id)
  else
    return nil
  end
end
local function setup()
  local group_2_ = vim.api.nvim_create_augroup("config.lsp.java", {clear = true})
  local function _3_(ev)
    open_jdt_class(ev.buf, ev.match)
    return nil
  end
  vim.api.nvim_create_autocmd("BufReadCmd", {pattern = "jdt://*", callback = _3_, group = group_2_})
  return nil
end
return {server = server, setup = setup, open_jdt_class = open_jdt_class}
