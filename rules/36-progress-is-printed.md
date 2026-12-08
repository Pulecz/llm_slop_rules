# Rule 36: how far the project is, is a measure the repo prints

`make progress` (or `just progress`) reads `TASKS.md` and prints a line per `##` heading and a
total: rows done of rows counted, by count and by size (S 1, M 4, L 8), how many are open, how
many wait and on what kind of id. A status is one of `open`, `next`, `waits on <id>`, `parked`,
`handed off to <repo>`, `superseded by <id>`, `dropped (<reason>)` or `done NNNN`; any other word
is listed as unread, never guessed. It also lists what is not in `TASKS.md` yet: an open question
no row cites, a milestone no tag reaches. When the human asks how far the project is, the agent
runs it and quotes it.

## Why
An agent asked for progress counts from memory, differently each time, and the human cannot tell
which count to trust.

## What happened
- 2026-11-27: a new project's owner asked for "some kind of measure about how much of the project
  is done"; ruled the next day: "user can quickly call for it and the project can quickly get it,
  no need to calculate it from fresh".

## How it is checked
The target is the check: a status word it cannot read is listed, never counted as done.

## Feedback so far
Helped in 23 projects, hurt in 8, never applied in 2 (2026-12-08).
