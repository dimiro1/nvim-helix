-- Generated from fnl/config/review/github.fnl by make fennel. Edit the Fennel source.
local github = require("config.github")
local check = require("config.review.check")
local stack_info = require("config.review.stack")
local function repository(data, root)
  if not data.github then
    data.github = github.repository(root)
  else
  end
  return data.github
end
local function stack_page(repo, root, info, cursor)
  local page = github.graphql(repo, root, stack_info.query, {id = info.node_id, after = cursor})
  local value
  do
    local t_2_ = page
    if (nil ~= t_2_) then
      t_2_ = t_2_.node
    else
    end
    value = t_2_
  end
  check(((type(value) == "table") and (value.number == info.number) and (type(value.entries) == "table")), "invalid stack entries response")
  return value
end
local function stack(data, root, number)
  local repo = repository(data, root)
  local info = github.api(repo, ("stacks/" .. number), root)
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
  return stack_info.order_entries(nodes, size)
end
local function sha_3f(value)
  return ((type(value) == "string") and ((#value == 40) or (#value == 64)) and value:match("^%x+$"))
end
local function snapshot(data, root, number)
  local pr = github.api(repository(data, root), ("pulls/" .. number), root)
  check(((pr.number == number) and (type(pr.head) == "table") and (type(pr.base) == "table") and sha_3f(pr.head.sha) and sha_3f(pr.base.sha)), "invalid PR response")
  return {head_sha = pr.head.sha, base_sha = pr.base.sha}
end
local function matches(a, b)
  return ((a.head_sha == b.head_sha) and (a.base_sha == b.base_sha))
end
local function approve(data, root, review)
  check(matches(review, snapshot(data, root, review.number)), string.format("The head or base of PR #%d changed. Run :ReviewRefresh and review the changes before approving", review.number))
  local approval = github.api(repository(data, root), ("pulls/" .. review.number .. "/reviews"), root, "--method", "POST", "-f", "event=APPROVE", "-f", ("commit_id=" .. review.head_sha))
  check(((approval.state == "APPROVED") and (approval.commit_id == review.head_sha)), "GitHub did not confirm the approval for the reviewed commit")
  return vim.notify(("Approved PR #" .. review.number), vim.log.levels.INFO)
end
return {stack = stack, snapshot = snapshot, matches = matches, approve = approve}
