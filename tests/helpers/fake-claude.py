#!/usr/bin/env python3
"""A strict process-boundary fixture for claude; never accesses the network."""
import json
import os
from pathlib import Path
import sys
import time

root = Path(os.environ["NVIM_ANNOTATE_FIXTURES"])
args = sys.argv[1:]
stdin = sys.stdin.read()
with (root / "requests.jsonl").open("a") as log:
    log.write(json.dumps({"argv": args, "stdin": stdin}) + "\n")


def emit(event):
    print(json.dumps(event), flush=True)


try:
    assert len(args) == 14, args
    assert args[0] == "-p" and args[1], args
    assert args[2] == "--model" and args[3], args
    assert args[4:] == ["--tools", "", "--strict-mcp-config", "--setting-sources", "",
                        "--no-session-persistence", "--output-format", "stream-json",
                        "--verbose", "--include-partial-messages"], args
except AssertionError as error:
    print("unexpected claude argv: " + str(error), file=sys.stderr)
    sys.exit(2)

fail = os.environ.get("NVIM_ANNOTATE_FAIL", "")
if fail == "error":
    emit({"type": "result", "is_error": True, "result": "injected failure"})
    sys.exit(0)
if fail == "exit":
    print("boom", file=sys.stderr)
    sys.exit(1)

delay = float(os.environ.get("NVIM_ANNOTATE_DELAY", "0"))
notes = (root / "notes" / os.environ["NVIM_ANNOTATE_NOTES"]).read_text().splitlines()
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
    emit({"type": "result", "is_error": False})
