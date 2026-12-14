-- Generated from fnl/config/review/github.fnl by make fennel. Edit the Fennel source.
local git = require("config.review.git")
local _local_1_ = require("config.review.state")
local check = _local_1_.check
local decode = _local_1_.decode
local current = _local_1_.current
local check_worktree = _local_1_.check_worktree
local stack_query = "query($id: ID!, $after: String) {\n  node(id: $id) {\n    ... on PullRequestStack {\n      number size\n      entries(first: 100, after: $after) {\n        nodes { position pullRequest { number state } }\n        pageInfo { hasNextPage endCursor }\n      }\n    }\n  }\n}"
local function positive_integer_3f(n)
  return (("number" == type(n)) and (n > 0) and (0 == (n % 1)))
end
local function order_entries(nodes, size)
  check((((size == 0) or positive_integer_3f(size)) and (type(nodes) == "table") and (#nodes == size)), "incomplete stack response")
  local ordered = {}
  local numbers = {}
  for _, _2_ in ipairs(nodes) do
    local position = _2_.position
    local pr = _2_.pullRequest
    check((positive_integer_3f(position) and (position <= size) and not ordered[position]), "invalid or duplicate stack position")
    check(((type(pr) == "table") and positive_integer_3f(pr.number) and not numbers[pr.number]), "missing or duplicate PR in stack")
    check(((pr.state == "OPEN") or (pr.state == "CLOSED") or (pr.state == "MERGED")), "invalid PR state")
    ordered[position] = {number = pr.number, state = pr.state}
    numbers[pr.number] = true
  end
  return ordered
end
local function position_of(entries, number)
  local pos = nil
  for i, pr in ipairs(entries) do
    pos = (pos or ((pr.number == number) and i))
  end
  return pos
end
local function find_open(entries, start, step)
  local i = start
  while (entries[i] and ("OPEN" ~= entries[i].state)) do
    i = (i + step)
  end
  local t_3_ = entries
  if (nil ~= t_3_) then
    t_3_ = t_3_[i]
  else
  end
  if (nil ~= t_3_) then
    t_3_ = t_3_.number
  else
  end
  return t_3_
end
local function starting_pr(entries, requested, saved)
  local wanted = (requested or saved)
  local start
  if wanted then
    start = check(position_of(entries, wanted), ("PR #" .. wanted .. " does not belong to this stack; choose a starting PR"))
  else
    start = 1
  end
  if requested then
    check(("OPEN" == entries[start].state), "starting PR is not open")
  else
  end
  return find_open(entries, start, 1)
end
local function adjacent_pr(entries, number, step)
  local pos = check(position_of(entries, number), "current PR no longer belongs to this stack; choose a starting PR")
  return find_open(entries, (pos + step), step)
end
local function repository(data, root)
  if not data.github then
    local repo = decode(vim.async.await(git.resolve_origin(root)))
    local host = ((type(repo.url) == "string") and repo.url:match("^https?://([^/]+)"))
    check((host and ("string" == type(repo.nameWithOwner)) and repo.nameWithOwner:match("^[%w_.-]+/[%w_.-]+$")), "invalid GitHub repository response")
    data.github = {host = host, name = repo.nameWithOwner}
  else
  end
  return data.github
end
local function api(repo, endpoint, root, ...)
  return decode(git.command({"gh", "api", "--hostname", repo.host, "-H", "Accept: application/vnd.github+json", "-H", "X-GitHub-Api-Version: 2026-03-10", ("repos/" .. repo.name .. "/" .. endpoint), ...}, root))
end
local function stack_page(repo, root, info, cursor)
  local argv = {"gh", "api", "--hostname", repo.host, "graphql", "-f", ("query=" .. stack_query), "-f", ("id=" .. info.node_id)}
  if cursor then
    vim.list_extend(argv, {"-f", ("after=" .. cursor)})
  else
  end
  local page = decode(git.command(argv, root))
  check(not page.errors, "GitHub GraphQL returned errors")
  local value
  do
    local t_10_ = page
    if (nil ~= t_10_) then
      t_10_ = t_10_.data
    else
    end
    if (nil ~= t_10_) then
      t_10_ = t_10_.node
    else
    end
    value = t_10_
  end
  check(((type(value) == "table") and (value.number == info.number) and (type(value.entries) == "table")), "invalid stack entries response")
  return value
end
local function stack(data, root, number)
  local repo = repository(data, root)
  local info = api(repo, ("stacks/" .. number), root)
  check(((info.number == number) and ("string" == type(info.node_id))), "invalid stack response")
  local nodes = {}
  local seen = {}
  local cursor = nil
  local size = nil
  local more = true
  while more do
    local value = stack_page(repo, root, info, cursor)
    check((not size or (size == value.size)), "stack changed while fetching; retry the command")
    size = value.size
    check((type(value.entries.nodes) == "table"), "missing stack entries")
    vim.list_extend(nodes, value.entries.nodes)
    local paging = value.entries.pageInfo
    check(((type(paging) == "table") and (type(paging.hasNextPage) == "boolean")), "invalid stack pagination")
    more = paging.hasNextPage
    if more then
      cursor = paging.endCursor
      check(((type(cursor) == "string") and (cursor ~= "") and not seen[cursor]), "invalid stack cursor")
      seen[cursor] = true
    else
    end
  end
  return order_entries(nodes, size)
end
local function sha_3f(value)
  return ((type(value) == "string") and ((#value == 40) or (#value == 64)) and value:match("^%x+$"))
end
local function snapshot(data, root, number)
  local pr = api(repository(data, root), ("pulls/" .. number), root)
  check(((pr.number == number) and (type(pr.head) == "table") and (type(pr.base) == "table") and sha_3f(pr.head.sha) and sha_3f(pr.base.sha)), "invalid PR response")
  return {head_sha = pr.head.sha, base_sha = pr.base.sha}
end
local function matches(a, b)
  return ((a.head_sha == b.head_sha) and (a.base_sha == b.base_sha))
end
local function approve(data, root, review)
  check_worktree(data, review)
  check(matches(review, snapshot(data, root, review.number)), string.format("The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving", review.number))
  local approval = api(repository(data, root), ("pulls/" .. review.number .. "/reviews"), root, "--method", "POST", "-f", "event=APPROVE", "-f", ("commit_id=" .. review.head_sha))
  check(((approval.state == "APPROVED") and (approval.commit_id == review.head_sha)), "GitHub did not confirm the approval for the reviewed commit")
  return vim.notify(("Approved PR #" .. review.number), vim.log.levels.INFO)
end
local function open()
  local review, data = current()
  local repo
  do
    local t_14_ = data
    if (nil ~= t_14_) then
      t_14_ = t_14_.github
    else
    end
    repo = t_14_
  end
  if not review then
    return vim.notify("review: this workspace is not a PR review", vim.log.levels.ERROR)
  elseif not (repo and ("string" == type(repo.host)) and ("string" == type(repo.name))) then
    return vim.notify("review: GitHub repository metadata is unavailable", vim.log.levels.ERROR)
  else
    local url = ("https://" .. repo.host .. "/" .. repo.name .. "/pull/" .. review.number)
    local _, err = vim.ui.open(url)
    if err then
      return vim.notify(("review: cannot open pull request: " .. err), vim.log.levels.ERROR)
    else
      return nil
    end
  end
end
return {stack_query = stack_query, positive_integer = positive_integer_3f, order_entries = order_entries, starting_pr = starting_pr, adjacent_pr = adjacent_pr, stack = stack, snapshot = snapshot, matches = matches, approve = approve, open = open}
