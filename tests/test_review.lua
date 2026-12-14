-- Generated from fnl/tests/test_review.fnl by make fennel. Edit the Fennel source.
local test = require("mini.test")
local review = require("config.review")
local _local_1_ = dofile("tests/helpers/expect.lua")
local eq = _local_1_.eq
local contains = _local_1_.contains
local child = test.new_child_neovim()
local T = test.new_set()
local function _2_()
  review.setup()
  review.setup()
  local commands = vim.api.nvim_get_commands({})
  for _, name in ipairs({"ReviewPR", "ReviewStack", "ReviewStackNext", "ReviewStackPrev", "ReviewApprove", "ReviewOpen", "ReviewRefresh", "ReviewDone"}) do
    local cmd = assert(commands[name], name)
    eq(cmd.nargs, ((((name == "ReviewPR") or (name == "ReviewStack")) and "+") or "0"))
    eq(((type(cmd.desc) == "string") and (cmd.desc:find("%S") ~= nil)), true)
  end
  for _, event in ipairs({"DirChanged", "VimLeavePre"}) do
    eq(#vim.api.nvim_get_autocmds({group = "review_sessions", event = event}), 1)
  end
  return nil
end
T["setup registers eight native commands and one copy of each session hook"] = _2_
local function entries()
  return {{position = 3, pullRequest = {number = 141, state = "OPEN"}}, {position = 1, pullRequest = {number = 125, state = "OPEN"}}, {position = 2, pullRequest = {number = 103, state = "CLOSED"}}}
end
T.ordering = test.new_set()
local function _3_()
  eq(review.order_entries(entries(), 3), {{number = 125, state = "OPEN"}, {number = 103, state = "CLOSED"}, {number = 141, state = "OPEN"}})
  return nil
end
T.ordering["uses explicit positions rather than PR numbers or response order"] = _3_
local function _4_()
  eq(pcall(review.order_entries, entries(), 4), false)
  return nil
end
T.ordering["rejects incomplete pages"] = _4_
local function _5_()
  local nodes = entries()
  nodes[3]["position"] = 1
  eq(pcall(review.order_entries, nodes, 3), false)
  return nil
end
T.ordering["rejects duplicate positions"] = _5_
local function _6_()
  local nodes = entries()
  nodes[2]["pullRequest"] = nil
  eq(pcall(review.order_entries, nodes, 3), false)
  return nil
end
T.ordering["rejects missing PRs"] = _6_
local function _7_()
  local nodes = entries()
  nodes[2].pullRequest["number"] = 141
  eq(pcall(review.order_entries, nodes, 3), false)
  return nil
end
T.ordering["rejects duplicate PR numbers"] = _7_
local function _8_()
  local nodes = entries()
  nodes[1].pullRequest["state"] = "unknown"
  eq(pcall(review.order_entries, nodes, 3), false)
  return nil
end
T.ordering["rejects unknown states"] = _8_
local function _9_()
  eq(review.order_entries({}, 0), {})
  return nil
end
T.ordering["accepts an empty stack"] = _9_
local adjacent_pr = test.new_set()
T["adjacent PR"] = adjacent_pr
local function _10_()
  local ordered = review.order_entries(entries(), 3)
  eq({review.adjacent_pr(ordered, 125, 1), review.adjacent_pr(ordered, 141, -1)}, {141, 125})
  return nil
end
adjacent_pr["steps over closed PRs in either direction"] = _10_
local function _11_()
  local ordered = review.order_entries(entries(), 3)
  eq({(review.adjacent_pr(ordered, 141, 1) == nil), (review.adjacent_pr(ordered, 125, -1) == nil)}, {true, true})
  return nil
end
adjacent_pr["is nil past either end of the stack"] = _11_
local function _12_()
  local ok, err = pcall(review.adjacent_pr, review.order_entries(entries(), 3), 999, 1)
  eq({ok, (string.find(tostring(err), "no longer belongs", 1, true) ~= nil)}, {false, true})
  return nil
end
adjacent_pr["rejects a PR outside the stack"] = _12_
local starting_pr = test.new_set()
T["starting PR"] = starting_pr
local function _13_()
  eq(review.starting_pr(review.order_entries(entries(), 3)), 125)
  return nil
end
starting_pr["starts at the first open PR"] = _13_
local function _14_()
  eq(review.starting_pr(review.order_entries(entries(), 3), 125, 141), 125)
  return nil
end
starting_pr["explicit PR overrides saved progress"] = _14_
local function _15_()
  eq(review.starting_pr(review.order_entries(entries(), 3), nil, 141), 141)
  return nil
end
starting_pr["resumes by PR number"] = _15_
local function _16_()
  eq(review.starting_pr(review.order_entries(entries(), 3), nil, 103), 141)
  return nil
end
starting_pr["advances past a closed saved PR"] = _16_
local function _17_()
  eq(pcall(review.starting_pr, review.order_entries(entries(), 3), 999), false)
  return nil
end
starting_pr["rejects a PR outside the stack"] = _17_
local function _18_()
  eq(pcall(review.starting_pr, review.order_entries(entries(), 3), 103), false)
  return nil
end
starting_pr["rejects an explicitly closed PR"] = _18_
local function _19_()
  local nodes = entries()
  nodes[1].pullRequest["state"] = "MERGED"
  eq(review.starting_pr(review.order_entries(nodes, 3), nil, 141), nil)
  return nil
end
starting_pr["returns nothing after the final open PR closes"] = _19_
local branch_name = test.new_set()
T["branch name"] = branch_name
local function _20_()
  eq(review.branch_name(125, {"main", "review-pr-12", "review-pr-1250"}), "review-pr-125")
  return nil
end
branch_name["uses the plain name when it is free"] = _20_
local function _21_()
  eq(review.branch_name(125, {"main", "review-pr-125"}), "review-pr-125-2")
  return nil
end
branch_name["suffixes a name an existing branch already uses"] = _21_
local function _22_()
  eq(review.branch_name(125, {"review-pr-125-2", "review-pr-125", "review-pr-125-3"}), "review-pr-125-4")
  return nil
end
branch_name["skips every taken suffix"] = _22_
local function _23_()
  eq(review.branch_name(125, {"review-pr-125", "review-pr-125-3"}), "review-pr-125-2")
  return nil
end
branch_name["fills the first gap in the suffixes"] = _23_
local function start_review()
  eq(vim.fn.executable("wt"), 1, {fail_reason = "Worktrunk is required for review integration tests"})
  local help = vim.system({"wt", "--help"}, {text = true}):wait()
  assert(string.find((help.stdout or ""), "worktrunk.dev", 1, true), "wt must be Worktrunk")
  child.restart({"-u", "init.lua"})
  local function _24_(base)
    _G.review_helper = dofile("tests/helpers/review.lua")
    _G.review_helper.setup(base)
    return nil
  end
  return child.lua_func(_24_, vim.fn.tempname())
end
local function cleanup()
  if child.is_running() then
    local function _25_()
      if _G.review_helper then
        _G.review_helper.cleanup()
        return nil
      else
        return nil
      end
    end
    return child.lua_func(_25_)
  else
    return nil
  end
end
T.workflow = test.new_set({hooks = {pre_case = start_review, post_case = cleanup, post_once = child.stop}})
local function _28_()
  local got
  local function _29_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local current = H.current()
    local function git(...)
      return vim.system({"git", "-C", current.path, ...}, {text = true}):wait().stdout
    end
    return {head = vim.trim(git("rev-parse", "HEAD")), want_base = H.main, source_head = current.head_sha, want_head = H.heads["125"], index = vim.trim(git("diff", "--cached", "--name-only")), text = vim.fn.readfile((current.path .. "/a.txt")), added = vim.fn.readfile((current.path .. "/added.txt")), status = git("status", "--porcelain"), original = H.git("status", "--porcelain")}
  end
  got = child.lua_func(_29_)
  eq(got.head, got.want_base)
  eq(got.source_head, got.want_head)
  eq(got.index, "")
  eq(got.text, {"layer one", "two", "three"})
  eq(got.added, {"new file"})
  contains(got.status, "?? added.txt")
  eq(got.original, "")
  return nil
end
T.workflow["single PR preserves the head files and resets HEAD and index to its merge base"] = _28_
local function _30_()
  local function _31_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local first = H.current().number
    H.command("ReviewStackNext")
    return {first, H.current().number, H.state().stacks["42"].current_pr, (H.current().path == H.path(141))}
  end
  eq(child.lua_func(_31_), {125, 141, 141, true})
  return nil
end
T.workflow["fetches all stack pages and skips closed PRs while advancing"] = _30_
local function check_fixture_stack(order)
  local script = vim.fn.fnamemodify("scripts/test_review_live.lua", ":p")
  local result
  local function _32_(script_path, order0)
    local H = _G.review_helper
    local check = assert(loadfile(script_path))
    local exit = nil
    local message = nil
    local cloned = nil
    local workspaces = require("config.worktrees")
    local review0 = require("config.review")
    local function picker()
      return error("unexpected interactive picker")
    end
    workspaces.on_first_visit = picker
    review0.on_first_visit = picker
    vim.cmd.cd(H.base)
    local editor
    local function _33_()
      return H.repo
    end
    local function _34_(argv)
      assert(vim.deep_equal(argv, {"gh", "repo", "clone", "review-tests/demo", H.repo, "--", "--quiet", "--single-branch"}))
      cloned = true
      local function _35_()
        return {code = 0}
      end
      return {wait = _35_}
    end
    local function _36_(_, cmd)
      if ((cmd == "qall!") or (cmd == "cquit 1")) then
        exit = cmd
        return nil
      else
        vim.cmd(cmd)
        return nil
      end
    end
    editor = setmetatable({env = {NVIM_REVIEW_TEST_REPO = "review-tests/demo", NVIM_REVIEW_TEST_STACK = "42", NVIM_REVIEW_TEST_PRS = order0}, fn = setmetatable({tempname = _33_}, {__index = vim.fn}), system = _34_, cmd = setmetatable({cd = vim.cmd.cd}, {__call = _36_})}, {__index = vim, __newindex = vim})
    local stderr
    local function _38_(_, text)
      message = text
      return nil
    end
    stderr = {write = _38_}
    _G.setfenv(check, setmetatable({vim = editor, io = {stderr = stderr}}, {__index = _G}))()
    local cleanup0 = {cloned, vim.fn.isdirectory(H.repo), vim.fn.isdirectory(H.state_dir), #vim.fn.glob((H.repo .. ".review-pr-*"), false, true), (vim.notify == H.capture_notice), ((workspaces.on_first_visit == picker) and (review0.on_first_visit == picker))}
    return {exit = exit, message = message, cleanup = cleanup0}
  end
  result = child.lua_func(_32_, script, order)
  eq(result.cleanup, {true, 0, 0, 0, true, true}, result.message)
  return result
end
local function _39_()
  local result = check_fixture_stack("125,141,112")
  eq(result.exit, "qall!", result.message)
  return nil
end
T.workflow["the optional stack check verifies and cleans a fixture clone offline"] = _39_
local function _40_()
  local result = check_fixture_stack("125,112,141")
  eq(result.exit, "cquit 1")
  eq((result.message:find("unexpected stack order at position 2", 1, true) ~= nil), true, result.message)
  return nil
end
T.workflow["the optional stack check reports an order mismatch and still cleans up"] = _40_
local function _41_()
  local function _42_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local opened = nil
    local function _43_(url)
      opened = url
      return {}
    end
    vim.ui.open = _43_
    vim.fn.writefile({"api"}, (H.fixtures .. "/fail"))
    H.command("ReviewOpen")
    return opened
  end
  eq(child.lua_func(_42_), "https://github.com/review-tests/demo/pull/125")
  return nil
end
T.workflow["ReviewOpen opens the current PR using saved metadata without a GitHub request"] = _41_
local function _44_()
  local function _45_()
    local H = _G.review_helper
    local opened = {}
    local function _46_(url)
      table.insert(opened, url)
      return {}
    end
    vim.ui.open = _46_
    H.command("ReviewStack 42")
    H.command("ReviewOpen")
    H.command("ReviewStackNext")
    H.command("ReviewOpen")
    return opened
  end
  eq(child.lua_func(_45_), {"https://github.com/review-tests/demo/pull/125", "https://github.com/review-tests/demo/pull/141"})
  return nil
end
T.workflow["ReviewOpen follows the current PR while advancing a stack"] = _44_
local function _47_()
  local function _48_()
    local H = _G.review_helper
    local opened = false
    local function _49_()
      opened = true
      return {}
    end
    vim.ui.open = _49_
    local ok, err = pcall(H.command, "ReviewOpen")
    return {ok, (err:find("not a PR review", 1, true) ~= nil), opened}
  end
  eq(child.lua_func(_48_), {false, true, false})
  return nil
end
T.workflow["ReviewOpen outside a review reports an error without launching the browser"] = _47_
local function _50_()
  local function _51_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local function _52_()
      return nil, "no browser available"
    end
    vim.ui.open = _52_
    local ok, err = pcall(H.command, "ReviewOpen")
    return {ok, (err:find("no browser available", 1, true) ~= nil)}
  end
  eq(child.lua_func(_51_), {false, true})
  return nil
end
T.workflow["ReviewOpen reports browser-launch failures"] = _50_
local function _53_()
  local function _54_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    H.command("ReviewStackNext")
    local current = H.current()
    vim.cmd.edit((current.path .. "/a.txt"))
    vim.api.nvim_buf_set_lines(0, 0, 1, false, {"local edit"})
    H.command("ReviewApprove")
    local requests = vim.fn.readfile((H.fixtures .. "/requests.jsonl"))
    local request = vim.json.decode(requests[#requests])
    return {request[8], (request[14] == ("commit_id=" .. current.head_sha)), H.current().number, H.state().stacks["42"].current_pr, vim.bo.modified, vim.fn.getline(1), H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_54_), {"repos/review-tests/demo/pulls/141/reviews", true, 141, 141, true, "local edit", "Approved PR #141"})
  return nil
end
T.workflow["ReviewApprove approves the current stack PR at its saved head without comments"] = _53_
local function _55_()
  local function _56_()
    local H = _G.review_helper
    local ok, err = pcall(H.command, "ReviewApprove")
    return {ok, (err:find("not a PR review", 1, true) ~= nil), vim.fn.filereadable((H.fixtures .. "/requests.jsonl"))}
  end
  eq(child.lua_func(_56_), {false, true, 0})
  return nil
end
T.workflow["ReviewApprove requires a review workspace before contacting GitHub"] = _55_
local function _57_()
  local function _58_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current().head_sha
    local log = (H.fixtures .. "/requests.jsonl")
    local before = #vim.fn.readfile(log)
    local head
    local function _59_(path)
      vim.fn.writefile({"updated PR"}, (path .. "/a.txt"))
      return nil
    end
    head = H.advance_pr(125, _59_)
    local ok, err = pcall(H.command, "ReviewApprove")
    local requests = vim.fn.readfile(log)
    local preflight = vim.json.decode(requests[#requests])
    local kept_old = (H.current().head_sha == old)
    H.command("ReviewRefresh")
    H.command("ReviewApprove")
    return {ok, (err:find(":ReviewRefresh", 1, true) ~= nil), (#requests - before), preflight[8], kept_old, (H.current().head_sha == head), H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_58_), {false, true, 1, "repos/review-tests/demo/pulls/125", true, true, "Approved PR #125"})
  return nil
end
T.workflow["ReviewApprove requires a refresh when the PR head has advanced"] = _57_
local function _60_()
  local function _61_()
    local H = _G.review_helper
    H.command("ReviewPR 141")
    local pr = H.read_json("pr-141.json")
    assert((pr.base.sha ~= H.main))
    pr.base.sha = H.main
    H.json("pr-141.json", pr)
    local log = (H.fixtures .. "/requests.jsonl")
    local before = #vim.fn.readfile(log)
    local ok, err = pcall(H.command, "ReviewApprove")
    local requests = vim.fn.readfile(log)
    local last = vim.json.decode(requests[#requests])
    H.command("ReviewRefresh")
    H.command("ReviewApprove")
    return {ok, (string.find(tostring(err), ":ReviewRefresh", 1, true) ~= nil), (#requests - before), last[8], (H.current().merge_base == H.main), H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_61_), {false, true, 1, "repos/review-tests/demo/pulls/141", true, "Approved PR #141"})
  return nil
end
T.workflow["ReviewApprove requires a refresh after retargeting a PR with the same head"] = _60_
local function _62_()
  local function _63_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local reviewed = H.current().head_sha
    local updated = H.read_json("pr-125.json")
    updated.head.sha = H.heads["141"]
    H.json("pr-125.next.json", updated)
    H.command("ReviewApprove")
    local requests = vim.fn.readfile((H.fixtures .. "/requests.jsonl"))
    local approval = vim.json.decode(requests[#requests])
    return {(H.read_json("pr-125.json").head.sha == updated.head.sha), (updated.head.sha ~= reviewed), approval[8], (approval[14] == ("commit_id=" .. reviewed)), H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_63_), {true, true, "repos/review-tests/demo/pulls/125/reviews", true, "Approved PR #125"})
  return nil
end
T.workflow["ReviewApprove pins the reviewed commit when a push follows the snapshot check"] = _62_
local function _64_()
  local function _65_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    vim.fn.writefile({"event=APPROVE"}, (H.fixtures .. "/fail"))
    local ok, err = pcall(H.command, "ReviewApprove")
    return {ok, (err:find("injected GitHub failure", 1, true) ~= nil), #H.notifications, H.current().number}
  end
  eq(child.lua_func(_65_), {false, true, 1, 125})
  return nil
end
T.workflow["ReviewApprove reports a rejected approval"] = _64_
local function _66_()
  local function _67_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local old = H.current()
    vim.cmd.edit((old.path .. "/a.txt"))
    local buf = vim.api.nvim_get_current_buf()
    local head
    local function _68_(path)
      vim.fn.writefile({"new version", "two", "three"}, (path .. "/a.txt"))
      vim.fn.delete((path .. "/added.txt"))
      vim.fn.writefile({"newly added"}, (path .. "/new.txt"))
      return nil
    end
    head = H.advance_pr(125, _68_)
    local pr = H.read_json("pr-125.json")
    pr.base.sha = old.head_sha
    H.json("pr-125.json", pr)
    vim.fn.writefile({"unrelated file"}, (old.path .. "/local.txt"))
    H.command("ReviewRefresh")
    local current = H.current()
    local disk_base = string.gsub(vim.fn.system({"git", "-C", current.path, "rev-parse", "HEAD"}), "%s+$", "")
    local staged = vim.fn.system({"git", "-C", current.path, "diff", "--cached", "--name-only"})
    local reloaded
    local function _69_()
      return (vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == "new version")
    end
    reloaded = vim.wait(1000, _69_)
    return {(current.path == old.path), (current.head_sha == head), (current.merge_base == old.head_sha), (disk_base == old.head_sha), staged, vim.fn.filereadable((old.path .. "/added.txt")), vim.fn.readfile((old.path .. "/new.txt")), current.context.stack, H.state().stacks["42"].current_pr, (vim.api.nvim_get_current_buf() == buf), reloaded, (H.git("rev-parse", "HEAD") == H.main), vim.fn.readfile((old.path .. "/local.txt"))}
  end
  eq(child.lua_func(_67_), {true, true, true, true, "", 0, {"newly added"}, 42, 125, true, true, true, {"unrelated file"}})
  return nil
end
T.workflow["ReviewRefresh updates files and the merge base in the current stack workspace"] = _66_
local function _70_()
  local function _71_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    H.command("ReviewRefresh")
    return {(H.current().head_sha == old.head_sha), H.notifications[1].message}
  end
  eq(child.lua_func(_71_), {true, "PR #125 is already up to date"})
  return nil
end
T.workflow["ReviewRefresh reports when the saved head and base are current"] = _70_
local function _72_()
  local function _73_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    local function _74_(path)
      vim.fn.writefile({"upstream change"}, (path .. "/added.txt"))
      return nil
    end
    H.advance_pr(125, _74_)
    vim.fn.writefile({"local experiment"}, (old.path .. "/added.txt"))
    local ok, err = pcall(H.command, "ReviewRefresh")
    return {ok, (err:find("added.txt", 1, true) ~= nil), (H.current().head_sha == old.head_sha), vim.fn.readfile((old.path .. "/added.txt"))}
  end
  eq(child.lua_func(_73_), {false, true, true, {"local experiment"}})
  return nil
end
T.workflow["ReviewRefresh preserves local edits to files added by the PR"] = _72_
local function _75_()
  local function _76_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    local function _77_(path)
      vim.fn.writefile({"upstream change"}, (path .. "/a.txt"))
      return nil
    end
    H.advance_pr(125, _77_)
    vim.fn.system({"git", "-C", old.path, "add", "--", "a.txt"})
    assert((vim.v.shell_error == 0))
    local ok, err = pcall(H.command, "ReviewRefresh")
    local staged = vim.fn.system({"git", "-C", old.path, "diff", "--cached", "--name-only"})
    return {ok, (err:find("staged changes", 1, true) ~= nil), (H.current().head_sha == old.head_sha), staged}
  end
  eq(child.lua_func(_76_), {false, true, true, "a.txt\n"})
  return nil
end
T.workflow["ReviewRefresh preserves a staged version even when the files match the PR"] = _75_
local function _78_()
  local function _79_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    local function _80_(path)
      vim.fn.writefile({"upstream version"}, (path .. "/scratch.txt"))
      return nil
    end
    H.advance_pr(125, _80_)
    vim.fn.mkdir((H.repo .. "/.git/info"), "p")
    vim.fn.writefile({"scratch.txt"}, (H.repo .. "/.git/info/exclude"), "a")
    vim.fn.writefile({"local scratch"}, (old.path .. "/scratch.txt"))
    local ok, err = pcall(H.command, "ReviewRefresh")
    return {ok, (err:find("scratch.txt", 1, true) ~= nil), (H.current().head_sha == old.head_sha), vim.fn.readfile((old.path .. "/scratch.txt"))}
  end
  eq(child.lua_func(_79_), {false, true, true, {"local scratch"}})
  return nil
end
T.workflow["ReviewRefresh refuses to overwrite an ignored file"] = _78_
local function _81_()
  local function _82_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    local pr = H.read_json("pr-125.json")
    pr.head.sha = string.rep("f", 40)
    H.json("pr-125.json", pr)
    local ok = pcall(H.command, "ReviewRefresh")
    return {ok, (H.current().head_sha == old.head_sha), vim.fn.readfile((old.path .. "/a.txt"))}
  end
  eq(child.lua_func(_82_), {false, true, {"layer one", "two", "three"}})
  return nil
end
T.workflow["ReviewRefresh keeps the snapshot if fetching fails"] = _81_
local function _83_()
  local function _84_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local old = H.current()
    local function _85_(path)
      vim.fn.writefile({"upstream version"}, (path .. "/a.txt"))
      return nil
    end
    H.advance_pr(125, _85_)
    local index = vim.trim(vim.fn.system({"git", "-C", old.path, "rev-parse", "--path-format=absolute", "--git-path", "index"}))
    assert((vim.v.shell_error == 0))
    vim.fn.writefile({}, (index .. ".lock"))
    local ok, err = pcall(H.command, "ReviewRefresh")
    vim.fn.delete((index .. ".lock"))
    return {ok, (err:find("index.lock", 1, true) ~= nil), (H.current().head_sha == old.head_sha), vim.fn.readfile((old.path .. "/a.txt"))}
  end
  eq(child.lua_func(_84_), {false, true, true, {"layer one", "two", "three"}})
  return nil
end
T.workflow["ReviewRefresh restores prior files if updating the real index fails"] = _83_
local function _86_()
  local got
  local function _87_()
    local H = _G.review_helper
    H.command("ReviewStack 42 141")
    local current = H.current()
    local out = vim.system({"git", "-C", current.path, "diff", "--name-status"}, {text = true}):wait()
    return {number = current.number, base = current.merge_base, want_base = H.heads["103"], changes = out.stdout, deleted = vim.fn.filereadable((current.path .. "/deleted.txt")), earlier_layer = vim.fn.readfile((current.path .. "/added.txt"))}
  end
  got = child.lua_func(_87_)
  eq(got.number, 141)
  eq(got.base, got.want_base)
  eq(got.changes, "M\ta.txt\nD\tdeleted.txt\n")
  eq(got.deleted, 0)
  eq(got.earlier_layer, {"new file"})
  return nil
end
T.workflow["starting at a middle PR shows only that layer including deletions"] = _86_
local function _88_()
  local function _89_()
    local H = _G.review_helper
    local ok, err = pcall(H.command, "ReviewStack 42 999")
    return {ok, (err:find("does not belong", 1, true) ~= nil), (require("config.worktrees").canonical(vim.uv.cwd()) == H.repo), #vim.fn.glob((H.repo .. ".review-pr-*"), false, true)}
  end
  eq(child.lua_func(_89_), {false, true, true, 0})
  return nil
end
T.workflow["invalid starting PR does not create a worktree or switch"] = _88_
local function _90_()
  local function _91_()
    local H = _G.review_helper
    local ok, err = pcall(H.command, "ReviewStack 42 103")
    return {ok, (err:find("not open", 1, true) ~= nil), (H.current() == nil)}
  end
  eq(child.lua_func(_91_), {false, true, true})
  return nil
end
T.workflow["closed starting PR is rejected"] = _90_
local function _92_()
  local function _93_()
    local H = _G.review_helper
    vim.cmd(("vsplit " .. vim.fn.fnameescape((H.repo .. "/deleted.txt"))))
    H.command("ReviewStack 42")
    local path = H.current().path
    H.command("ReviewStackNext")
    local removed = H.current().path
    H.command("ReviewDone")
    return {(require("config.worktrees").canonical(vim.uv.cwd()) == H.repo), #vim.api.nvim_tabpage_list_wins(0), vim.fs.basename(vim.api.nvim_buf_get_name(0)), vim.fn.filereadable((path .. "/added.txt")), H.state().stacks["42"].current_pr, vim.fn.isdirectory(removed), (H.state().reviews["141"] == nil), vim.fn.filereadable(require("config.worktrees").session_file(removed)), H.git("branch", "--list", "review-pr-141")}
  end
  eq(child.lua_func(_93_), {true, 2, "deleted.txt", 1, 141, 0, true, 0, ""})
  return nil
end
T.workflow["completion restores the original layout and removes only the current review"] = _92_
local function _94_()
  local function _95_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local path = H.current().path
    vim.cmd.edit((path .. "/added.txt"))
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"personal experiment"})
    vim.cmd.write()
    vim.cmd(("vsplit " .. vim.fn.fnameescape((path .. "/a.txt"))))
    assert(require("config.worktrees").switch(H.repo))
    H.command("ReviewPR 125")
    return {vim.fn.readfile((path .. "/added.txt")), #vim.api.nvim_tabpage_list_wins(0), vim.fs.basename(vim.api.nvim_buf_get_name(0))}
  end
  eq(child.lua_func(_95_), {{"personal experiment"}, 2, "a.txt"})
  return nil
end
T.workflow["revisiting a review restores its layout and preserves personal edits"] = _94_
local function _96_()
  local function _97_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    vim.cmd.edit((H.current().path .. "/a.txt"))
    vim.api.nvim_buf_set_lines(0, 0, 1, false, {"unsaved"})
    local ok, err = pcall(H.command, "ReviewStackNext")
    return {ok, (err:find("unsaved buffers", 1, true) ~= nil), H.current().number, H.state().stacks["42"].current_pr, vim.bo.modified}
  end
  eq(child.lua_func(_97_), {false, true, 125, 125, true})
  return nil
end
T.workflow["unsaved buffers block navigation without advancing saved progress"] = _96_
local function _98_()
  local function _99_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    vim.fn.writefile({"stacks/42"}, (H.fixtures .. "/fail"))
    local ok, err = pcall(H.command, "ReviewStackNext")
    return {ok, (err:find("injected GitHub failure", 1, true) ~= nil), H.current().number, H.state().stacks["42"].current_pr}
  end
  eq(child.lua_func(_99_), {false, true, 125, 125})
  return nil
end
T.workflow["API failure keeps the current workspace and resume point"] = _98_
local function _100_()
  local function _101_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local pr = H.read_json("pr-141.json")
    pr.head.sha = string.rep("f", 40)
    H.json("pr-141.json", pr)
    local ok = pcall(H.command, "ReviewStackNext")
    return {ok, H.current().number, H.state().stacks["42"].current_pr, vim.fn.isdirectory(H.path(141))}
  end
  eq(child.lua_func(_101_), {false, 125, 125, 0})
  return nil
end
T.workflow["fetch failure does not switch or advance"] = _100_
local function _102_()
  local function _103_()
    local H = _G.review_helper
    H.json("page1.json", {errors = {{message = "unavailable"}}})
    local ok, err = pcall(H.command, "ReviewStack 42")
    return {ok, (err:find("GraphQL returned errors", 1, true) ~= nil), (H.current() == nil)}
  end
  eq(child.lua_func(_103_), {false, true, true})
  return nil
end
T.workflow["GraphQL errors are not treated as an empty stack"] = _102_
local function _104_()
  local function _105_()
    local H = _G.review_helper
    local page = H.read_json("page2.json")
    page.data.node.entries.pageInfo = {hasNextPage = true, endCursor = "second-page"}
    H.json("page2.json", page)
    local ok, err = pcall(H.command, "ReviewStack 42")
    return {ok, (err:find("invalid stack cursor", 1, true) ~= nil), (H.current() == nil)}
  end
  eq(child.lua_func(_105_), {false, true, true})
  return nil
end
T.workflow["repeated pagination cursors fail without switching"] = _104_
local function _106_()
  local function _107_()
    local H = _G.review_helper
    H.command("ReviewStack 42 112")
    H.command("ReviewStackNext")
    return {H.current().number, H.state().stacks["42"].current_pr, H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_107_), {112, 112, "end of review stack"})
  return nil
end
T.workflow["end of stack keeps the current review and reports completion"] = _106_
local function _108_()
  local function _109_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local first = H.current().path
    vim.cmd.edit((first .. "/added.txt"))
    H.command("ReviewStackNext")
    local second = H.current().path
    H.command("ReviewStackPrev")
    return {H.current().number, H.state().stacks["42"].current_pr, (require("config.worktrees").canonical(vim.uv.cwd()) == first), vim.fs.basename(vim.api.nvim_buf_get_name(0)), vim.fn.isdirectory(second), (H.current().context.return_root == H.repo)}
  end
  eq(child.lua_func(_109_), {125, 125, true, "added.txt", 1, true})
  return nil
end
T.workflow["previous returns to the earlier review with its layout and resume point"] = _108_
local function _110_()
  local function _111_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    H.command("ReviewStackPrev")
    return {H.current().number, H.state().stacks["42"].current_pr, H.notifications[#H.notifications].message}
  end
  eq(child.lua_func(_111_), {125, 125, "start of review stack"})
  return nil
end
T.workflow["start of stack keeps the current review and reports it"] = _110_
local function _112_()
  local function _113_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local first = H.current().path
    H.command("ReviewStackNext")
    assert(require("config.worktrees").switch(first))
    local function _114_()
      return false
    end
    vim.wait(30, _114_, 10)
    return H.state().stacks["42"].current_pr
  end
  eq(child.lua_func(_113_), 125)
  return nil
end
T.workflow["switching through Worktrees also updates the stack resume point"] = _112_
local function _115_()
  local function _116_()
    local H = _G.review_helper
    local result = {}
    for _, cmd in ipairs({"ReviewPR -1", "ReviewStack 0", "ReviewStack 42 xyz", "ReviewPR 1 2", "ReviewStack 1 2 3"}) do
      local ok = pcall(H.command, cmd)
      table.insert(result, ok)
    end
    return result
  end
  eq(child.lua_func(_116_), {false, false, false, false, false})
  return nil
end
T.workflow["numeric command arguments are validated before work begins"] = _115_
local function _117_()
  local function _118_()
    local H = _G.review_helper
    vim.cmd("ReviewStack 42")
    vim.api.nvim_buf_set_lines(0, 0, 1, false, {"edited while fetching"})
    local function _119_()
      return not require("config.review").busy
    end
    vim.wait(20000, _119_, 10)
    return {(H.current() == nil), vim.bo.modified, (require("config.worktrees").canonical(vim.uv.cwd()) == H.repo), (string.find(H.notifications[#H.notifications].message, "unsaved buffers", 1, true) ~= nil)}
  end
  eq(child.lua_func(_118_), {true, true, true, true})
  return nil
end
T.workflow["editing during asynchronous discovery cancels the switch"] = _117_
local function _120_()
  local function _121_()
    local H = _G.review_helper
    vim.fn.mkdir((H.base .. "/elsewhere"), "p")
    vim.cmd("ReviewStack 42")
    vim.cmd.cd((H.base .. "/elsewhere"))
    local function _122_()
      return not require("config.review").busy
    end
    vim.wait(20000, _122_, 10)
    return {vim.fs.basename(vim.uv.cwd()), (string.find(H.notifications[#H.notifications].message, "workspace changed", 1, true) ~= nil)}
  end
  eq(child.lua_func(_121_), {"elsewhere", true})
  return nil
end
T.workflow["changing workspace during discovery does not pull the user back"] = _120_
local function _123_()
  local function _124_()
    local H = _G.review_helper
    vim.cmd("ReviewStack 42")
    vim.cmd("ReviewPR 141")
    local function _125_()
      return not require("config.review").busy
    end
    vim.wait(20000, _125_, 10)
    return {H.current().number, H.notifications[1].message}
  end
  eq(child.lua_func(_124_), {125, "a review command is already running"})
  return nil
end
T.workflow["overlapping commands do not start a second review"] = _123_
local function _126_()
  local function _127_()
    local H = _G.review_helper
    local path = H.path(125)
    vim.fn.mkdir(path, "p")
    vim.fn.writefile({"keep me"}, (path .. "/sentinel"))
    local ok, err = pcall(H.command, "ReviewPR 125")
    return {ok, (type(err) == "string"), vim.fn.readfile((path .. "/sentinel")), (H.current() == nil)}
  end
  eq(child.lua_func(_127_), {false, true, {"keep me"}, true})
  return nil
end
T.workflow["an occupied review path is preserved and rejected"] = _126_
local function _128_()
  local function _129_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local path = H.current().path
    assert(require("config.worktrees").switch(H.repo))
    local data = H.state()
    data.reviews["125"]["ready"] = false
    vim.fn.writefile({vim.json.encode(data)}, (H.state_dir .. "/state.json"))
    vim.fn.writefile({"keep this experiment"}, (path .. "/added.txt"))
    local ok, err = pcall(H.command, "ReviewPR 125")
    return {ok, (err:find("preparation is incomplete", 1, true) ~= nil), vim.fn.readfile((path .. "/added.txt")), (H.current() == nil)}
  end
  eq(child.lua_func(_129_), {false, true, {"keep this experiment"}, true})
  return nil
end
T.workflow["incomplete reviews are preserved rather than reset"] = _128_
local function _130_()
  local function _131_()
    local H = _G.review_helper
    vim.fn.writefile({"not json"}, (H.fixtures .. "/stack.json"))
    local ok, err = pcall(H.command, "ReviewStack 42")
    return {ok, (err:find("invalid JSON response", 1, true) ~= nil), vim.fn.filereadable((H.state_dir .. "/state.json"))}
  end
  eq(child.lua_func(_131_), {false, true, 0})
  return nil
end
T.workflow["malformed JSON does not create review state"] = _130_
local function _132_()
  local function _133_()
    local H = _G.review_helper
    local page = H.read_json("page2.json")
    page.data.node.size = 5
    H.json("page2.json", page)
    local ok, err = pcall(H.command, "ReviewStack 42")
    return {ok, (err:find("stack changed while fetching", 1, true) ~= nil), (H.current() == nil)}
  end
  eq(child.lua_func(_133_), {false, true, true})
  return nil
end
T.workflow["stack size changes between pages are rejected"] = _132_
local function _134_()
  local function _135_()
    local H = _G.review_helper
    H.command("ReviewStack 42")
    local page = H.read_json("page1.json")
    page.data.node.entries.nodes[2].pullRequest["number"] = 999
    H.json("page1.json", page)
    local ok, err = pcall(H.command, "ReviewStackNext")
    return {ok, (err:find("no longer belongs", 1, true) ~= nil), H.current().number, H.state().stacks["42"].current_pr}
  end
  eq(child.lua_func(_135_), {false, true, 125, 125})
  return nil
end
T.workflow["a PR removed from the stack cannot advance using stale membership"] = _134_
local function _136_()
  local function _137_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    vim.cmd.edit((H.current().path .. "/a.txt"))
    local diff = require("mini.diff")
    local ready
    local function _138_()
      local data = diff.get_buf_data(0)
      return (data and data.hunks and (#data.hunks > 0))
    end
    ready = vim.wait(10000, _138_, 20)
    local data = diff.get_buf_data(0)
    return {ready, (data and data.hunks[1].buf_start), (data and data.hunks[1].type)}
  end
  eq(child.lua_func(_137_), {true, 1, "change"})
  return nil
end
T.workflow["the existing diff gutter sees a PR change against the reset index"] = _136_
local function _139_()
  local function _140_()
    local H = _G.review_helper
    require("config.review")["on_first_visit"] = H.review_first_visit
    H.command("ReviewPR 125")
    local picker = (vim.bo.filetype == "fzf")
    local includes_added
    local function _141_()
      return (string.find(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"), "added.txt", 1, true) ~= nil)
    end
    includes_added = vim.wait(10000, _141_, 20)
    local number = H.current().number
    if (vim.bo.buftype == "terminal") then
      vim.api.nvim_chan_send(vim.bo.channel, "\3")
    else
    end
    local function _143_()
      return (vim.bo.filetype ~= "fzf")
    end
    vim.wait(1000, _143_, 10)
    return {picker, includes_added, number}
  end
  eq(child.lua_func(_140_), {true, true, 125})
  return nil
end
T.workflow["first entry opens the real changed-file picker at the review root including new files"] = _139_
local function _144_()
  local function _145_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local current = H.current()
    return {(current.path == H.path(125)), current.branch, vim.fn.isdirectory((H.state_dir .. "/worktrees"))}
  end
  eq(child.lua_func(_145_), {true, "review-pr-125", 0})
  return nil
end
T.workflow["Worktrunk creates the review beside the main worktree with its own branch"] = _144_
local function _146_()
  local function _147_()
    local H = _G.review_helper
    H.git("branch", "review-pr-125", "HEAD")
    local before = H.git("rev-parse", "review-pr-125")
    H.command("ReviewPR 125")
    local current = H.current()
    local got = {current.branch, (current.path == require("config.worktrees").canonical((H.repo .. ".review-pr-125-2"))), vim.fn.isdirectory(H.path(125))}
    H.command("ReviewDone")
    vim.list_extend(got, {(H.git("rev-parse", "review-pr-125") == before), H.git("branch", "--list", "review-pr-125-2"), (H.state().reviews["125"] == nil)})
    return got
  end
  eq(child.lua_func(_147_), {"review-pr-125-2", true, 0, true, "", true})
  return nil
end
T.workflow["an existing branch with the review name gets a suffixed review branch and survives completion"] = _146_
local function _148_()
  local function _149_()
    local H = _G.review_helper
    H.git("remote", "set-branches", "--add", "origin", "layer-125")
    H.git("fetch", "-q", "origin")
    H.git("switch", "-q", "--track", "-c", "layer-125", "origin/layer-125")
    vim.fn.writefile({"local work"}, (H.repo .. "/local.txt"))
    H.git("add", "local.txt")
    H.git("-c", "core.hooksPath=/dev/null", "commit", "-qm", "local work")
    local before = {H.git("rev-parse", "layer-125"), H.git("rev-parse", "origin/layer-125")}
    H.command("ReviewPR 125")
    local current = H.current()
    local got = {current.branch, (current.head_sha == H.heads["125"]), vim.fn.readfile((current.path .. "/a.txt"))[1], vim.fn.filereadable((current.path .. "/local.txt"))}
    H.command("ReviewDone")
    vim.list_extend(got, {(H.git("rev-parse", "layer-125") == before[1]), (H.git("rev-parse", "origin/layer-125") == before[2]), (before[1] ~= before[2]), H.git("branch", "--show-current"), H.git("branch", "--list", "review-pr-125")})
    return got
  end
  eq(child.lua_func(_149_), {"review-pr-125", true, "layer one", 0, true, true, true, "layer-125", ""})
  return nil
end
T.workflow["a checked-out local branch tracking the PR head branch is left untouched"] = _148_
local function _150_()
  local function _151_()
    local H = _G.review_helper
    local template = (H.base .. "/custom trees/{{ repo }}/{{ branch | sanitize }}")
    vim.fn.writefile({("worktree-path = " .. vim.json.encode(template))}, (H.base .. "/worktrunk.toml"))
    H.command("ReviewPR 125")
    local path = H.current().path
    local expected = require("config.worktrees").canonical((H.base .. "/custom trees/source/review-pr-125"))
    H.command("ReviewDone")
    return {(path == expected), vim.fn.isdirectory(path), (H.state().reviews["125"] == nil)}
  end
  eq(child.lua_func(_151_), {true, 0, true})
  return nil
end
T.workflow["Worktrunk custom paths are honored including spaces"] = _150_
local function _152_()
  local function _153_()
    local H = _G.review_helper
    assert(vim.uv.fs_symlink(vim.fn.exepath("git"), (H.bin .. "/git")))
    vim.env.PATH = H.bin
    local ok, err = pcall(H.command, "ReviewPR 125")
    return {ok, (err:find("Worktrunk (wt) is required", 1, true) ~= nil), vim.fn.isdirectory(H.path(125))}
  end
  eq(child.lua_func(_153_), {false, true, 0})
  return nil
end
T.workflow["Worktrunk is required before review preparation starts"] = _152_
local function _154_()
  local function _155_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local path = H.current().path
    local out = vim.system({"git", "-C", path, "-c", "core.hooksPath=/dev/null", "switch", "--create", "unrelated-branch"}, {text = true}):wait()
    assert((out.code == 0), out.stderr)
    local ok, err = pcall(H.command, "ReviewDone")
    return {ok, (err:find("different branch", 1, true) ~= nil), vim.fn.isdirectory(path), (H.state().reviews["125"] ~= nil)}
  end
  eq(child.lua_func(_155_), {false, true, 1, true})
  return nil
end
T.workflow["completion refuses to remove a worktree switched to an unrelated branch"] = _154_
local function _156_()
  local function _157_()
    local H = _G.review_helper
    H.command("ReviewPR 125")
    local path = H.current().path
    vim.cmd.edit((path .. "/added.txt"))
    vim.api.nvim_buf_set_lines(0, 0, -1, false, {"saved experiment"})
    vim.cmd.write()
    vim.cmd(("vsplit " .. vim.fn.fnameescape((path .. "/a.txt"))))
    assert(require("config.worktrees").switch(H.repo))
    local old = (H.state_dir .. "/worktrees/pr-125")
    vim.fn.mkdir(vim.fs.dirname(old), "p")
    H.git("worktree", "move", path, old)
    local detached = vim.system({"git", "-C", old, "-c", "core.hooksPath=/dev/null", "switch", "--detach"}, {text = true}):wait()
    assert((detached.code == 0), detached.stderr)
    H.git("branch", "-D", "review-pr-125")
    local wt = require("config.worktrees")
    local session = table.concat(vim.fn.readfile(wt.session_file(path)), "\n")
    local function _158_()
      return old
    end
    session = session:gsub(path:gsub("(%W)", "%%%1"), _158_)
    vim.fn.writefile(vim.split(session, "\n", {plain = true}), wt.session_file(old))
    vim.fn.delete(wt.session_file(path))
    local data = H.state()
    data.reviews["125"]["path"] = old
    data.reviews["125"]["branch"] = nil
    vim.fn.writefile({vim.json.encode(data)}, (H.state_dir .. "/state.json"))
    H.command("ReviewPR 125")
    return {(H.current().path == path), vim.fn.isdirectory(old), vim.fn.readfile((path .. "/added.txt")), #vim.api.nvim_tabpage_list_wins(0), vim.fs.basename(vim.api.nvim_buf_get_name(0))}
  end
  eq(child.lua_func(_157_), {true, 0, {"saved experiment"}, 2, "a.txt"})
  return nil
end
T.workflow["legacy state-directory reviews relocate with their files and saved layout"] = _156_
local function _159_()
  local saved
  local function _160_()
    local H = _G.review_helper
    H.command("ReviewStack 42 141")
    local path = H.current().path
    vim.cmd.edit((path .. "/a.txt"))
    vim.cmd(("vsplit " .. vim.fn.fnameescape((path .. "/added.txt"))))
    vim.api.nvim_win_set_cursor(0, {1, 3})
    return {base = H.base, repo = H.repo, remote = H.remote, fixtures = H.fixtures, bin = H.bin, state_dir = H.state_dir, old_path = H.old_path, path = path}
  end
  saved = child.lua_func(_160_)
  local function _161_()
    local function _162_()
      vim.cmd("qall")
      return nil
    end
    vim.defer_fn(_162_, 20)
    return nil
  end
  child.lua_func(_161_)
  eq(vim.fn.jobwait({child.job.id}, 5000), {0})
  child.stop()
  child.restart({"-u", "init.lua"})
  local function _163_(saved0)
    _G.review_helper = dofile("tests/helpers/review.lua")
    local H = _G.review_helper
    for key, value in pairs(saved0) do
      H[key] = value
    end
    H.notifications = {}
    H.old_notify = vim.notify
    vim.notify = H.capture_notice
    vim.env.PATH = (H.bin .. ":" .. H.old_path)
    vim.env.NVIM_REVIEW_FIXTURES = H.fixtures
    H.configure_worktrunk()
    local function _164_()
      return nil
    end
    require("config.worktrees")["on_first_visit"] = _164_
    local function _165_()
      return nil
    end
    require("config.review")["on_first_visit"] = _165_
    vim.cmd.cd(H.repo)
    vim.cmd("ReviewStack 42")
    local function _166_()
      return not require("config.review").busy
    end
    assert(vim.wait(20000, _166_, 10))
    return nil
  end
  child.lua_func(_163_, saved)
  local function _167_()
    local H = _G.review_helper
    return {H.current().number, #vim.api.nvim_tabpage_list_wins(0), vim.fs.basename(vim.api.nvim_buf_get_name(0)), vim.api.nvim_win_get_cursor(0), (H.current().context.return_root == H.repo)}
  end
  eq(child.lua_func(_167_), {141, 2, "added.txt", {1, 3}, true})
  return nil
end
T.workflow["a normal editor exit saves the active session and a fresh editor resumes it"] = _159_
return T
