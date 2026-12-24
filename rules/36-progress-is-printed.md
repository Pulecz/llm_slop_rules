# Rule 36: how far the project is, is a measure the repo prints

`make progress` (or `just progress`) reads `TASKS.md` and prints a line per `##` heading and a total: rows
done of rows counted, by count and by size (S 1, M 4, L 8; any other size counts as M and is listed), how
many are open, how many wait and on what kind of id. A status is one of `open`, `next`, `waits on <id>`,
`parked`, `handed off to <repo>`, `superseded by <id>`, `dropped (<reason>)` or `done NNNN`; superseded and
dropped rows leave the count, a wait whose every target is done counts as open, and any other word is listed
as unread, never guessed. A heading that ends `(outside the total, D-nnn)` keeps its own line and stays out
of the total; the last line names what is open and waiting there. It also lists what is not in `TASKS.md`
yet: an open `Q-n` or `O-n` that no row and no owner item cites, a milestone `vX.Y` no tag reaches; each
is cleared by a row that cites it, an owner item that holds it, RESOLVED or CLOSED on its ledger line, or
the step named in a heading. 100 % means no open row. A repo whose owner wants the figure in STATUS.md
copies it there (rule 1); the standard writes none. When the owner asks how far the project is, the
session runs it and quotes it as printed, never recounted from the docs; its last line is the close
block's `Progress:` line, its first (`close: ...`) the repo's close settings. A status word it lists as
unread is renamed to one it reads; an item it lists as not in TASKS yet gets a row, an owner item, or its
step named in a heading.

## Why
An agent asked for progress counts from memory, differently each time, and the human cannot tell
which count to trust.

## What happened
- 2026-11-27: a new project's owner asked for "some kind of measure about how much of the project
  is done"; ruled the next day: "user can quickly call for it and the project can quickly get it,
  no need to calculate it from fresh".
- 2026-12-24: between two versions all of a project's work stood under a heading outside the total, and the last line
  said "0 open". It names what is open there now.

## How it is checked
The target is the check: a status word it cannot read is listed, never counted as done.

## Feedback so far
Helped in 23 projects, hurt in 8, never applied in 2 (2026-12-08).
