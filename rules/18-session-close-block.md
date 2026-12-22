# Rule 18: every session closes with the summary block

The plan checklist (rule 26) is ticked through before this block. An `H-n` added or continued this session
has the steps the owner can do now printed in the final message, "step N of M"; a step that waits on a run
of the session's is not printed until the run has ended (rule 4). Every session ends with this block,
verbatim headings, after the answer to any owner question, never above it; each id on its lines carries a
few words of what it is. A line with nothing to report is left out, never written as "none". `[close]` in
standard.toml turns lines off or shortens them, and `make progress` prints those settings on its first line
(`close: ...`): open_questions "owner" names only the questions waiting on the owner and counts the rest,
"count" gives numbers only; commits "count" gives how many and the hash range; estimates "total" gives one
line (steps, work against the estimates, a step off by more than twice named). The block is not a plan
step, and neither is the report above it, which is the project's own; no tool call follows them to tick a
step, so a plan that carries the report anyway ticks it before the report is written. After a compaction the
session re-reads the plan file first, not DESIGN; CLAUDE.md carries a `# Compact instructions` section saying
what to keep.
```
OPEN questions: Q-n (<what it asks>) ..., O-n (<what it asks>) ...
TASKS delta: opened T-nnn (<title>) ..., done T-nnn (<title>) -> NNNN ...
Progress: <the last line of make progress, as printed>
TODO_human delta: added H-n (<what>) ..., parked H-n (<what>) ..., removed H-n (<what>) ...
Docs touched: DESIGN X.Y (D-nnn), ...
Next blocking spike: Sn <name>   (code profile only)
Commits: <hash> tier N <subject> ...
Failures: <POSTMORTEM entries written this session>
Estimates: <step> ~E min, work W, wait V; ...   (one per plan step, the mod's numbers)
```

## Why
A session that ends in a wall of prose leaves the human to find what changed; a fixed block is read
in seconds and compared by eye across sessions.

## What happened
- 2026-10-07: four plans ended in a "session close block" step and left the progress band at 4 of
  5.
- 2026-12-04: the owner, on the projects' final messages: "that is HUGE ... if there are no open
  questions, no reason to print that there are none every time". Over 89 sessions a final message
  ran a median 52 rows, the block 14 of them; the settings came from that count.
- 2026-12-19: this rule asked for all remaining steps in the last message, so the agent printed some that waited on
  its own running test (rule 4). Since 2.35.0 only the steps the human can do now are printed.

## How it is checked
No check reads a session's last message; `make progress` prints the block's settings and its
`Progress:` line.

## Feedback so far
Helped in 3 projects, hurt in 7, never applied in 1 (2026-12-08).
