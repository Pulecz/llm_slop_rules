# Rule 18: every session closes with the summary block

A session ends with this block, after the answer to any question of the human's, never above it.
Each id on its lines carries a few words of what it is; a line with nothing to report is left out.

```
OPEN questions: Q-n (<what it asks>) ..., O-n (<what it asks>) ...
TASKS delta: opened T-nnn (<title>) ..., done T-nnn (<title>) -> NNNN ...
Progress: <the last line of make progress, as printed>
TODO_human delta: added H-n (<what>) ..., parked H-n (<what>) ..., removed H-n (<what>) ...
Docs touched: DESIGN X.Y (D-nnn), ...
Next blocking spike: Sn <name>
Commits: <hash> tier N <subject> ...
Failures: <POSTMORTEM entries written this session>
Estimates: <step> ~E min, work W, wait V; ...
```

`[close]` in `standard.toml` turns lines off or shortens them (open questions "owner" or "count",
commits "count", estimates "total"), and `make progress` prints those settings on its first line.
The block is not a plan step, and neither is the report above it, which is the project's own. No
tool call follows them to tick a step, so a plan that carries the report anyway ticks it before the
report is written.

## Why
A session that ends in a wall of prose leaves the human to find what changed; a fixed block is read
in seconds and compared by eye across sessions.

## What happened
- 2026-10-07: four plans ended in a "session close block" step and left the progress band at 4 of
  5.
- 2026-12-04: the owner, on the projects' final messages: "that is HUGE ... if there are no open
  questions, no reason to print that there are none every time". Over 89 sessions a final message
  ran a median 52 rows, the block 14 of them; the settings came from that count.

## How it is checked
No check reads a session's last message; `make progress` prints the block's settings and its
`Progress:` line.

## Feedback so far
Helped in 3 projects, hurt in 7, never applied in 1 (2026-12-08).
