-- Generated from fnl/config/review.fnl by make fennel. Edit the Fennel source.
local state = require("config.review.state")
local stack = require("config.review.stack")
local worktree = require("config.review.worktree")
local check = state.check
local review = {on_first_visit = nil, current = state.current, remember = state.remember, save_session = state.save_session, branch_name = worktree.branch_name, stack_query = stack.query, order_entries = stack.order_entries, starting_pr = stack.starting_pr, adjacent_pr = stack.adjacent_pr, busy = false}
local function report(err)
  return vim.notify(("review: " .. tostring(err)), vim.log.levels.ERROR)
end
local function run(action)
  if review.busy then
    vim.notify("a review command is already running", vim.log.levels.WARN)
  else
    review.busy = true
    local task = vim.async.run(action)
    local function _1_(err)
      review.busy = false
      if err then
        return report(err)
      else
        return nil
      end
    end
    task:on_complete(_1_)
  end
  return nil
end
local function with_workspace(action)
  local function _4_()
    local root = state.root()
    state.unchanged(root)
    return action(state.read(root), root)
  end
  return run(_4_)
end
local function review_pr(number)
  local function _5_(data, root)
    return worktree.enter(data, root, number, nil, review.on_first_visit)
  end
  return with_workspace(_5_)
end
local function review_stack(number, from)
  local function _6_(data, root)
    local github = require("config.review.github")
    local entries = github.stack(data, root, number)
    local saved
    do
      local t_7_ = data
      if (nil ~= t_7_) then
        t_7_ = t_7_.stacks
      else
      end
      if (nil ~= t_7_) then
        t_7_ = t_7_[tostring(number)]
      else
      end
      if (nil ~= t_7_) then
        t_7_ = t_7_.current_pr
      else
      end
      saved = t_7_
    end
    local pr = stack.starting_pr(entries, from, saved)
    check(pr, "no open PRs remain in this stack")
    return worktree.enter(data, root, pr, number, review.on_first_visit)
  end
  return with_workspace(_6_)
end
local function stack_step(step, edge)
  local function _11_(data, root)
    local current = state.at_root(data, root)
    local number
    do
      local t_12_ = current
      if (nil ~= t_12_) then
        t_12_ = t_12_.context
      else
      end
      if (nil ~= t_12_) then
        t_12_ = t_12_.stack
      else
      end
      number = t_12_
    end
    check(number, "this workspace is not a stack review")
    local github = require("config.review.github")
    local pr = stack.adjacent_pr(github.stack(data, root, number), current.number, step)
    if pr then
      return worktree.enter(data, root, pr, number, review.on_first_visit)
    else
      return vim.notify(edge, vim.log.levels.INFO)
    end
  end
  return with_workspace(_11_)
end
local function stack_next()
  return stack_step(1, "end of review stack")
end
local function stack_prev()
  return stack_step(-1, "start of review stack")
end
local function refresh()
  return with_workspace(require("config.review.refresh"))
end
local function done()
  return with_workspace(worktree.done)
end
local function open()
  local current, data = state.current()
  local repo
  do
    local t_16_ = data
    if (nil ~= t_16_) then
      t_16_ = t_16_.github
    else
    end
    repo = t_16_
  end
  if not current then
    return vim.notify("review: this workspace is not a PR review", vim.log.levels.ERROR)
  elseif not (repo and ("string" == type(repo.host)) and ("string" == type(repo.name))) then
    return vim.notify("review: GitHub repository metadata is unavailable", vim.log.levels.ERROR)
  else
    local url = ("https://" .. repo.host .. "/" .. repo.name .. "/pull/" .. current.number)
    local _, err = vim.ui.open(url)
    if err then
      return vim.notify(("review: cannot open pull request: " .. err), vim.log.levels.ERROR)
    else
      return nil
    end
  end
end
local function approve()
  local function _20_()
    local root = state.root()
    local data = state.read(root)
    local current = check(state.at_root(data, root), "this workspace is not a PR review")
    state.check_worktree(data, current)
    local github = require("config.review.github")
    return github.approve(data, root, current)
  end
  return run(_20_)
end
local function arguments(limit)
  local function _21_(words)
    local _22_ = #words
    if not ((1 <= _22_) and (_22_ <= limit)) then
      local function _23_()
        if (limit == 1) then
          return "expected a PR number"
        else
          return "expected a stack number and optional PR number"
        end
      end
      return nil, _23_()
    else
      local numbers
      do
        local tbl_26_ = {}
        local i_27_ = 0
        for _, word in ipairs(words) do
          local val_28_
          do
            local n = tonumber(word)
            if (word:match("^%d+$") and stack.positive_integer(n)) then
              val_28_ = n
            else
              val_28_ = nil
            end
          end
          if (nil ~= val_28_) then
            i_27_ = (i_27_ + 1)
            tbl_26_[i_27_] = val_28_
          else
          end
        end
        numbers = tbl_26_
      end
      if (#numbers == #words) then
        return numbers
      else
        return nil, "review numbers must be positive integers"
      end
    end
  end
  return _21_
end
local ReviewPR
do
  local run_29_
  local function _31_(raw_28_)
    local args, err_18_auto = arguments(1)(raw_28_)
    if (err_18_auto or (nil == args)) then
      return vim.notify((err_18_auto or "Invalid args"), vim.log.levels.ERROR)
    else
      return review_pr(args[1])
    end
  end
  run_29_ = _31_
  local function _33_()
    local function _34_(cmd_30_)
      run_29_(cmd_30_.fargs)
      return nil
    end
    return vim.api.nvim_create_user_command("ReviewPR", _34_, {desc = "Review a GitHub PR as uncommitted changes", nargs = "+"})
  end
  ReviewPR = {run = run_29_, setup = _33_}
end
local ReviewStack
do
  local run_36_
  local function _38_(raw_35_)
    local args, err_18_auto = arguments(2)(raw_35_)
    if (err_18_auto or (nil == args)) then
      return vim.notify((err_18_auto or "Invalid args"), vim.log.levels.ERROR)
    else
      return review_stack(args[1], args[2])
    end
  end
  run_36_ = _38_
  local function _40_()
    local function _41_(cmd_37_)
      run_36_(cmd_37_.fargs)
      return nil
    end
    return vim.api.nvim_create_user_command("ReviewStack", _41_, {desc = "Review a GitHub stack, optionally starting at a PR", nargs = "+"})
  end
  ReviewStack = {run = run_36_, setup = _40_}
end
local function report_errors(action)
  local ok, err = pcall(action)
  if not ok then
    return report(err)
  else
    return nil
  end
end
local function setup(opts)
  local _44_
  do
    local t_43_ = opts
    if (nil ~= t_43_) then
      t_43_ = t_43_.on_first_visit
    else
    end
    _44_ = t_43_
  end
  if _44_ then
    review.on_first_visit = opts.on_first_visit
  else
  end
  ReviewPR.setup()
  ReviewStack.setup()
  local command = vim.api.nvim_create_user_command
  command("ReviewApprove", approve, {desc = "Approve the current review pull request without comments"})
  command("ReviewStackNext", stack_next, {desc = "Save this review and open the next open PR in its stack"})
  command("ReviewStackPrev", stack_prev, {desc = "Save this review and open the previous open PR in its stack"})
  command("ReviewOpen", open, {desc = "Open the current review pull request in the browser"})
  command("ReviewRefresh", refresh, {desc = "Fetch and refresh the current PR review snapshot"})
  command("ReviewDone", done, {desc = "Return to the original workspace and remove this PR review worktree"})
  local group_47_ = vim.api.nvim_create_augroup("review_sessions", {clear = true})
  local function _48_()
    local function _49_()
      return report_errors(state.remember)
    end
    vim.schedule(_49_)
    return nil
  end
  vim.api.nvim_create_autocmd("DirChanged", {callback = _48_, group = group_47_})
  local function _50_()
    report_errors(state.save_session)
    return nil
  end
  vim.api.nvim_create_autocmd("VimLeavePre", {callback = _50_, group = group_47_})
  return nil
end
review["setup"] = setup
review["review_pr"] = review_pr
review["review_stack"] = review_stack
review["stack_next"] = stack_next
review["stack_prev"] = stack_prev
review["open"] = open
review["approve"] = approve
review["refresh"] = refresh
review["done"] = done
return review
