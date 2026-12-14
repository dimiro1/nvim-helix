-- Generated from fnl/config/review.fnl by make fennel. Edit the Fennel source.
local state = require("config.review.state")
local github = require("config.review.github")
local worktree = require("config.review.worktree")
local refresh_files = require("config.review.refresh")
local worktrunk = require("config.worktrunk")
local check = state.check
local review = {on_first_visit = nil, current = state.current, remember = state.remember, save_session = state.save_session, branch_name = worktree.branch_name, stack_query = github.stack_query, open = github.open, order_entries = github.order_entries, starting_pr = github.starting_pr, adjacent_pr = github.adjacent_pr, busy = false}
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
local function with_worktree(action)
  local function _4_()
    local root = state.root()
    state.unchanged(root)
    check(worktrunk.check(root))
    return action(state.read(root), root)
  end
  return run(_4_)
end
local function review_pr(number)
  local function _5_(data, root)
    return worktree.enter(data, root, number, nil, review.on_first_visit)
  end
  return with_worktree(_5_)
end
local function review_stack(number, from)
  local function _6_(data, root)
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
    local pr = github.starting_pr(entries, from, saved)
    check(pr, "no open PRs remain in this stack")
    return worktree.enter(data, root, pr, number, review.on_first_visit)
  end
  return with_worktree(_6_)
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
    local pr = github.adjacent_pr(github.stack(data, root, number), current.number, step)
    if pr then
      return worktree.enter(data, root, pr, number, review.on_first_visit)
    else
      return vim.notify(edge, vim.log.levels.INFO)
    end
  end
  return with_worktree(_11_)
end
local function stack_next()
  return stack_step(1, "end of review stack")
end
local function stack_prev()
  return stack_step(-1, "start of review stack")
end
local function refresh()
  return with_worktree(refresh_files)
end
local function done()
  return with_worktree(worktree.done)
end
local function approve()
  local function _16_()
    local root = state.root()
    local data = state.read(root)
    local current = check(state.at_root(data, root), "this workspace is not a PR review")
    return github.approve(data, root, current)
  end
  return run(_16_)
end
local function arguments(limit)
  local function _17_(words)
    local _18_ = #words
    if not ((1 <= _18_) and (_18_ <= limit)) then
      local function _19_()
        if (limit == 1) then
          return "expected a PR number"
        else
          return "expected a stack number and optional PR number"
        end
      end
      return nil, _19_()
    else
      local numbers
      do
        local tbl_26_ = {}
        local i_27_ = 0
        for _, word in ipairs(words) do
          local val_28_
          do
            local n = tonumber(word)
            if (word:match("^%d+$") and github.positive_integer(n)) then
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
  return _17_
end
local ReviewPR
do
  local run_25_
  local function _27_(raw_24_)
    local args, err_18_auto = arguments(1)(raw_24_)
    if (err_18_auto or (nil == args)) then
      return vim.notify((err_18_auto or "Invalid args"), vim.log.levels.ERROR)
    else
      return review_pr(args[1])
    end
  end
  run_25_ = _27_
  local function _29_()
    local function _30_(cmd_26_)
      run_25_(cmd_26_.fargs)
      return nil
    end
    return vim.api.nvim_create_user_command("ReviewPR", _30_, {desc = "Review a GitHub PR as uncommitted changes", nargs = "+"})
  end
  ReviewPR = {run = run_25_, setup = _29_}
end
local ReviewStack
do
  local run_32_
  local function _34_(raw_31_)
    local args, err_18_auto = arguments(2)(raw_31_)
    if (err_18_auto or (nil == args)) then
      return vim.notify((err_18_auto or "Invalid args"), vim.log.levels.ERROR)
    else
      return review_stack(args[1], args[2])
    end
  end
  run_32_ = _34_
  local function _36_()
    local function _37_(cmd_33_)
      run_32_(cmd_33_.fargs)
      return nil
    end
    return vim.api.nvim_create_user_command("ReviewStack", _37_, {desc = "Review a GitHub stack, optionally starting at a PR", nargs = "+"})
  end
  ReviewStack = {run = run_32_, setup = _36_}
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
  local _40_
  do
    local t_39_ = opts
    if (nil ~= t_39_) then
      t_39_ = t_39_.on_first_visit
    else
    end
    _40_ = t_39_
  end
  if _40_ then
    review.on_first_visit = opts.on_first_visit
  else
  end
  ReviewPR.setup()
  ReviewStack.setup()
  local command = vim.api.nvim_create_user_command
  command("ReviewApprove", approve, {desc = "Approve the current review pull request without comments"})
  command("ReviewStackNext", stack_next, {desc = "Save this review and open the next open PR in its stack"})
  command("ReviewStackPrev", stack_prev, {desc = "Save this review and open the previous open PR in its stack"})
  command("ReviewOpen", github.open, {desc = "Open the current review pull request in the browser"})
  command("ReviewRefresh", refresh, {desc = "Fetch and refresh the current PR review snapshot"})
  command("ReviewDone", done, {desc = "Return to the original workspace and remove this PR review worktree"})
  local group_43_ = vim.api.nvim_create_augroup("review_sessions", {clear = true})
  local function _44_()
    local function _45_()
      return report_errors(state.remember)
    end
    vim.schedule(_45_)
    return nil
  end
  vim.api.nvim_create_autocmd("DirChanged", {callback = _44_, group = group_43_})
  local function _46_()
    report_errors(state.save_session)
    return nil
  end
  vim.api.nvim_create_autocmd("VimLeavePre", {callback = _46_, group = group_43_})
  return nil
end
review["setup"] = setup
review["review_pr"] = review_pr
review["review_stack"] = review_stack
review["stack_next"] = stack_next
review["stack_prev"] = stack_prev
review["approve"] = approve
review["refresh"] = refresh
review["done"] = done
return review
