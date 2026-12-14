-- Generated from fnl/config/github.fnl by make fennel. Edit the Fennel source.
local async = require("config.async")
local function decode(raw)
  local ok, value = pcall(vim.json.decode, raw, {luanil = {object = true, array = true}})
  if (not ok or ("table" ~= type(value))) then
    error("invalid JSON response", 0)
  else
  end
  return value
end
local function resolve_origin(root)
  local function _2_()
    local git = require("config.git")
    local remote = git.origin(root, git.run)
    local repo = async.checked({"gh", "repo", "view", remote, "--json", "nameWithOwner,url"}, {cwd = root, text = true})
    return repo.stdout
  end
  return vim.async.run("resolve-origin", _2_)
end
local function repository(root)
  local repo = decode(vim.async.await(resolve_origin(root)))
  local host = (("string" == type(repo.url)) and repo.url:match("^https?://([^/]+)"))
  if not (host and ("string" == type(repo.nameWithOwner)) and repo.nameWithOwner:match("^[%w_.-]+/[%w_.-]+$")) then
    error("invalid GitHub repository response", 0)
  else
  end
  return {host = host, name = repo.nameWithOwner}
end
local function api(repo, endpoint, root, ...)
  return decode(async.command({"gh", "api", "--hostname", repo.host, "-H", "Accept: application/vnd.github+json", "-H", "X-GitHub-Api-Version: 2026-03-10", ("repos/" .. repo.name .. "/" .. endpoint), ...}, root))
end
local function graphql(repo, root, query, variables)
  local argv = {"gh", "api", "--hostname", repo.host, "graphql", "-f", ("query=" .. query)}
  for key, value in pairs(variables) do
    vim.list_extend(argv, {"-f", (key .. "=" .. value)})
  end
  local page = decode(async.command(argv, root))
  if page.errors then
    error("GitHub GraphQL returned errors", 0)
  else
  end
  return page.data
end
return {resolve_origin = resolve_origin, repository = repository, api = api, graphql = graphql}
