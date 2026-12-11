#!/usr/bin/env python3
"""A strict process-boundary fixture for gh; never accesses the network."""
import json
import os
from pathlib import Path
import re
import sys

root = Path(os.environ["NVIM_REVIEW_FIXTURES"])
args = sys.argv[1:]
with (root / "requests.jsonl").open("a") as log:
    log.write(json.dumps(args) + "\n")

try:
    if (root / "fail").exists() and (root / "fail").read_text().strip() in " ".join(args):
        raise ValueError("injected GitHub failure")
    if args[:2] == ["repo", "view"]:
        assert args == ["repo", "view", (root / "remote").read_text().strip(),
                        "--json", "nameWithOwner,url"], args
        print(json.dumps({"nameWithOwner": "review-tests/demo", "url": "https://github.com/review-tests/demo"}))
    elif args[:3] == ["api", "--hostname", "github.com"]:
        if args[3] == "graphql":
            fields = {}
            for i in range(4, len(args), 2):
                assert args[i] == "-f", args
                key, value = args[i + 1].split("=", 1)
                fields[key] = value
            assert set(fields) in ({"query", "id"}, {"query", "id", "after"}), fields
            assert fields["id"] == "S_fixture42", fields
            for required in ("PullRequestStack", "position", "pullRequest", "state", "pageInfo", "after: $after"):
                assert required in fields["query"], required
            assert fields.get("after") in (None, "second-page"), fields
            name = "page2.json" if "after" in fields else "page1.json"
        else:
            assert args[3:7] == ["-H", "Accept: application/vnd.github+json",
                                 "-H", "X-GitHub-Api-Version: 2026-03-10"], args
            endpoint = args[7]
            assert endpoint.startswith("repos/review-tests/demo/"), endpoint
            route = endpoint.removeprefix("repos/review-tests/demo/")
            if route.startswith("pulls/") and route.endswith("/reviews"):
                _, number, _ = route.split("/")
                assert (root / f"pr-{number}.json").is_file(), route
                commit = args[-1].removeprefix("commit_id=")
                assert re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", commit), args
                assert args[8:] == ["--method", "POST", "-f", "event=APPROVE",
                                    "-f", "commit_id=" + commit], args
                print(json.dumps({"state": "APPROVED", "commit_id": commit, "body": ""}))
                sys.exit(0)
            assert len(args) == 8, args
            if route == "stacks/42":
                name = "stack.json"
            else:
                assert route.startswith("pulls/"), route
                name = "pr-" + route.split("/")[1] + ".json"
        response = root / name
        print(response.read_text())
        # A queued update takes effect between this response and the next request.
        following = response.with_suffix(".next.json")
        if following.exists():
            following.replace(response)
    else:
        raise ValueError("unexpected gh command: " + repr(args))
except (AssertionError, ValueError, OSError) as error:
    print(str(error), file=sys.stderr)
    sys.exit(1)
