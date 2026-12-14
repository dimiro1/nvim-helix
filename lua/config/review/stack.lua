-- Generated from fnl/config/review/stack.fnl by make fennel. Edit the Fennel source.
local check = require("config.review.check")
local stack_query = "query($id: ID!, $after: String) {\n  node(id: $id) {\n    ... on PullRequestStack {\n      number size\n      entries(first: 100, after: $after) {\n        nodes { position pullRequest { number state } }\n        pageInfo { hasNextPage endCursor }\n      }\n    }\n  }\n}"
local function positive_integer_3f(n)
  return (("number" == type(n)) and (n > 0) and (0 == (n % 1)))
end
local function order_entries(nodes, size)
  check((((size == 0) or positive_integer_3f(size)) and (type(nodes) == "table") and (#nodes == size)), "incomplete stack response")
  local ordered = {}
  local numbers = {}
  for _, _1_ in ipairs(nodes) do
    local position = _1_.position
    local pr = _1_.pullRequest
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
  local t_2_ = entries
  if (nil ~= t_2_) then
    t_2_ = t_2_[i]
  else
  end
  if (nil ~= t_2_) then
    t_2_ = t_2_.number
  else
  end
  return t_2_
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
return {query = stack_query, positive_integer = positive_integer_3f, order_entries = order_entries, starting_pr = starting_pr, adjacent_pr = adjacent_pr}
