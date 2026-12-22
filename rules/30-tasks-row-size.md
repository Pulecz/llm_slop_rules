# Rule 30: a TASKS row is one result, at most L, and a row that outgrows it is split

A row of `TASKS.md` covers one measured result or one feature, with a `done when` line. Sizes are session
time: S under an hour, M up to half a working day, L up to one working day; nothing is bigger. A `done when`
that lists several independent results (a table of checks, "each X has Y") is split into rows when it is
written, and the split is shown to the owner. A failure found while measuring gets its own row, and the
measuring row's status becomes `waits on T-nnn`; a row opened mid-flight is announced with its size. A row
that passes a working day, or reaches its third journal entry, pauses the work (never the session): the
session reports its real size, splits the rest and goes on. Splitting is never the fault. A row that waits
on the owner names the `H-n` that asks them, or the event that will make that item while the owner cannot
act yet: a wait in words alone is one nobody asked. `docs-check` notes a T-nnn not marked done that is the
first id of more than 3 `JOURNAL.md` index rows (check 16), and an unfinished row that waits on the owner
and names no `H-n` (check 18).

## Why
A row that grows without a word hides the project's real size from the human until they ask.

## What happened
- 2026-10-23: a row sized L held 22 separate measurements and every fix, 54 commits and 19 journal
  entries; the owner learned its size only by asking ("Why is this T-034 task as big as 20 M
  tasks?").
- 2026-12-22: a row said "waits on the owner's go" for seven weeks, and no item had ever asked them. By then the
  versions it was to measure were 54 minor releases old ("Oh my god, how did that happen").

## How it is checked
`docs-check` check 16 notes a task id that is the first id of more than three journal index rows
while it is not done; check 18 reads `waits on` in a status cell and notes a wait whose targets
are all done, and a row that waits on the owner in words and names no `H-n`. That note reads prose:
over one person's projects it was right 5 times and wrong once.

## Feedback so far
Helped in 15 projects, hurt in 6, never applied in 12 (2026-12-08).
