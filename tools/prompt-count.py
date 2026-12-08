#!/usr/bin/env python
# SPDX-License-Identifier: GPL-3.0-or-later
"""prompt-count.py DIR SINCE: owner prompts in a repo's Claude Code transcripts.

DIR is ~/.claude/projects/<the repo's absolute path, every character but a letter or digit turned
into ->; SINCE is a Unix time (the first commit that added a code file; 0 counts every prompt).
Prints "COUNT OLDEST": the prompts at or after SINCE, and the Unix time of the oldest line in any
transcript there ("-" when there is none). tools/status.sh reads it for README "Who adopts, and
when" (2.24.0, an adopter's handoff): COUNT against the 50-prompt trigger, OLDEST to tell whether
the transcripts reach back to SINCE.

An owner prompt is a user line of a top-level *.jsonl that the owner typed: not a tool result, not
a meta line, a compaction summary or a subagent's line, and not text that starts with "<" (a slash
command, a `!` command and its output, a task notification) or "[Request interrupted". Sessions
started in a parent or child directory sit under another DIR and are not counted. Read-only.
"""
import json
import os
import re
import sys
from datetime import datetime

TS = re.compile(rb'"timestamp":"([^"]+)"')


def epoch(ts):
    try:
        return int(datetime.fromisoformat(ts).timestamp())
    except ValueError:
        return None


def typed(o):
    """The text of an owner-typed prompt, or None."""
    if not isinstance(o, dict) or o.get("type") != "user":
        return None
    if o.get("isMeta") or o.get("isCompactSummary") or o.get("isSidechain"):
        return None
    msg = o.get("message")
    content = msg.get("content") if isinstance(msg, dict) else None
    if isinstance(content, list):
        parts = [x for x in content if isinstance(x, dict)]
        if any(x.get("type") == "tool_result" for x in parts):
            return None
        content = " ".join(str(x.get("text", "")) for x in parts if x.get("type") == "text")
    if not isinstance(content, str):
        return None
    text = content.lstrip()
    if not text or text.startswith(("<", "[Request interrupted")):
        return None
    return text


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: prompt-count.py DIR SINCE")
    d, since = sys.argv[1], int(sys.argv[2])
    count, oldest = 0, None
    try:
        names = sorted(n for n in os.listdir(d) if n.endswith(".jsonl"))
    except OSError:
        names = []
    for n in names:
        first = True
        try:
            with open(os.path.join(d, n), "rb") as f:
                for line in f:
                    if first:
                        m = TS.search(line)
                        if m:
                            t = epoch(m.group(1).decode("ascii", "replace"))
                            if t is not None:
                                oldest = t if oldest is None else min(oldest, t)
                                first = False
                    if b'"type":"user"' not in line:
                        continue
                    try:
                        o = json.loads(line)
                    except (ValueError, RecursionError):
                        continue
                    if typed(o) is None:
                        continue
                    t = epoch(str(o.get("timestamp", "")))
                    if t is not None and t >= since:
                        count += 1
        except OSError:
            continue
    print(count, "-" if oldest is None else oldest)


if __name__ == "__main__":
    main()
