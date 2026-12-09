#!/usr/bin/env python3
"""A strict process-boundary fixture for Claude and Codex; never accesses the network."""
import json
import os
from pathlib import Path
import sys
import time

root = Path(os.environ["NVIM_ANNOTATE_FIXTURES"])
backend = Path(sys.argv[0]).name
args = sys.argv[1:]
stdin = sys.stdin.read()
with (root / "requests.jsonl").open("a") as log:
    log.write(json.dumps({"backend": backend, "argv": args, "stdin": stdin, "cwd": os.getcwd()}) + "\n")


def emit(event):
    print(json.dumps(event), flush=True)


try:
    if backend == "claude":
        assert args[0] == "-p" and args[1], args
        assert args[2] == "--model" and args[3], args
        assert args[4:] == ["--tools", "", "--strict-mcp-config", "--setting-sources", "",
                            "--no-session-persistence", "--output-format", "stream-json",
                            "--verbose", "--include-partial-messages"], args
    else:
        assert backend == "codex", backend
        assert args[:-2] == [
            "exec", "--json", "--ephemeral", "--ignore-user-config", "--ignore-rules",
            "--skip-git-repo-check", "--sandbox", "read-only", "--color", "never",
            "--disable", "shell_tool", "--disable", "plugins", "--disable", "multi_agent", "--disable", "multi_agent_v2",
            "-c", 'approval_policy="never"', "-c", 'web_search="disabled"',
            "-c", "project_doc_max_bytes=0", "-c", 'model_reasoning_effort="low"',
            "--model",
        ], args
        assert args[-2] and args[-1], args
        assert not list(Path.cwd().iterdir()), os.getcwd()
except AssertionError as error:
    print("unexpected " + backend + " invocation: " + str(error), file=sys.stderr)
    sys.exit(2)

fail = os.environ.get("NVIM_ANNOTATE_FAIL", "")
if fail == "error":
    if backend == "codex":
        emit({"type": "turn.failed", "error": {"message": "injected failure"}})
    else:
        emit({"type": "result", "is_error": True, "result": "injected failure"})
    sys.exit(0)
if fail == "exit":
    print("boom", file=sys.stderr)
    sys.exit(1)

delay = float(os.environ.get("NVIM_ANNOTATE_DELAY", "0"))
notes = (root / "notes" / os.environ["NVIM_ANNOTATE_NOTES"]).read_text().splitlines()
if fail == "empty":
    notes = []
if backend == "codex":
    emit({"type": "thread.started", "thread_id": "test-thread"})
    emit({"type": "turn.started"})
    emit({"type": "item.completed", "item": {"id": "item_0", "type": "agent_message",
                                            "phase": "commentary", "text": "Preparing notes"}})
    time.sleep(delay)
    emit({"type": "item.completed", "item": {"id": "item_1", "type": "agent_message",
                                            "phase": "final_answer", "text": "\n".join(notes)}})
else:
    emit({"type": "system", "subtype": "init"})
    for line in notes:
        text = line + "\n"
        middle = len(text) // 2
        for part in (text[:middle], text[middle:]):
            emit({"type": "stream_event", "event": {"type": "content_block_delta", "index": 0,
                                                    "delta": {"type": "text_delta", "text": part}}})
            time.sleep(delay)
if fail == "late":
    print("lost connection", file=sys.stderr)
    sys.exit(1)
if fail != "truncate":
    if backend == "codex":
        emit({"type": "turn.completed", "usage": {"input_tokens": 15, "output_tokens": 25}})
    else:
        emit({"type": "result", "is_error": False})
