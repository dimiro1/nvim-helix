-- Generated from fnl/config/annotate/process.fnl by make fennel. Edit the Fennel source.
local stream = require("config.annotate.stream")
local log = require("config.annotate.log")
local function exit_error(name, out)
  if (out.code ~= 0) then
    return (string.match(vim.trim((out.stderr or "")), "[^\n]+$") or string.format("%s exited with code %d", name, out.code))
  elseif (out.signal ~= 0) then
    return string.format("%s killed by signal %d", name, out.signal)
  else
    return nil
  end
end
local function reader(backend, on_note, on_exit)
  local events = stream.splitter()
  local notes = stream.splitter()
  local problem = nil
  local done_3f = false
  local received_3f = false
  local skipped = 0
  local function consume(text)
    for _, line in ipairs(notes(text)) do
      local case_2_, case_3_ = stream.parse_note(line)
      if ((case_2_ == nil) and (case_3_ == "malformed")) then
        skipped = (skipped + 1)
      elseif ((case_2_ == nil) and true) then
        local _0 = case_3_
      elseif (nil ~= case_2_) then
        local note = case_2_
        if on_note(note) then
          received_3f = true
        else
          skipped = (skipped + 1)
        end
      else
      end
    end
    return nil
  end
  local function feed(chunk)
    for _, line in ipairs(events(chunk)) do
      local case_6_ = (stream.backends[backend].parse(line) or {})
      if ((_G.type(case_6_) == "table") and (nil ~= case_6_.error)) then
        local message = case_6_.error
        problem = message
      elseif ((_G.type(case_6_) == "table") and (case_6_.done == true)) then
        done_3f = true
      elseif ((_G.type(case_6_) == "table") and (nil ~= case_6_.text)) then
        local text = case_6_.text
        consume(text)
      else
      end
    end
    return nil
  end
  local function finish(out)
    feed("\n")
    consume("\n")
    local or_8_ = problem or exit_error(backend, out)
    if not or_8_ then
      if not done_3f then
        or_8_ = (backend .. " exited without a result")
      else
        or_8_ = nil
      end
    end
    if not or_8_ then
      if not received_3f then
        or_8_ = (backend .. " returned no valid annotations")
      else
        or_8_ = nil
      end
    end
    return on_exit(or_8_, skipped)
  end
  return feed, finish
end
local function cleanup(dir)
  local ok, _, code = vim.uv.fs_rmdir(dir)
  if (not ok and (code ~= "ENOENT")) then
    log.warn("could not remove annotation working directory", {code = code})
  else
  end
  return nil
end
local function start(_12_, on_note, on_exit)
  local backend = _12_.backend
  local model = _12_.model
  local prompt = _12_.prompt
  local root = _12_.root
  local input = _12_.input
  local spec = stream.backends[backend]
  local argv = spec.argv(model, prompt)
  local cwd, err
  if spec.isolated then
    cwd, err = vim.uv.fs_mkdtemp((vim.fn.tempname() .. "-annotate-XXXXXX"))
  else
    cwd, err = root, nil
  end
  if not cwd then
    return nil, ("could not create Codex working directory: " .. tostring(err))
  else
    local feed, finish = reader(backend, on_note, on_exit)
    local release
    local function _14_()
      if spec.isolated then
        return cleanup(cwd)
      else
        return nil
      end
    end
    release = _14_
    local opts
    local function _16_(_, data)
      if data then
        local function _17_()
          return feed(data)
        end
        return vim.schedule(_17_)
      else
        return nil
      end
    end
    opts = {cwd = cwd, stdin = input, text = true, stdout = _16_}
    local ok, proc
    local function _19_(out)
      release()
      local function _20_()
        return finish(out)
      end
      return vim.schedule(_20_)
    end
    ok, proc = pcall(vim.system, argv, opts, _19_)
    if ok then
      return proc
    else
      release()
      return nil, tostring(proc)
    end
  end
end
return {start = start}
