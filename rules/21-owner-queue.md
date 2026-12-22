# Rule 21: TODO_human.md is a queue, not a log

`TASKS.md` is the session's work; `TODO_human.md` is the owner's, as `H-n` items. The session deletes a done
item as soon as the owner reports it, in the commit that writes its result into the journal or `DESIGN.md`:
the owner never has to delete one, and history never piles up there. An item
the owner puts off moves to `## Parked` unchanged, steps and all; nothing waits on it and no session chases
it until the owner moves it back. The close block's TODO_human delta names parks beside adds and removes.
The notes `docs-check` reads from `TODO_human.md` (checks 12 and 15) read only its queued sections:
`[todo_human] queue` names them by title, by default every section but `## Parked`.

## Why
A queue the human has to read through to find what is still open stops being read.

## What happened
- 2026-09-25: a `TODO_human.md` of 512 lines, most of them checks already confirmed, hid its few
  open items.
- 2026-10-08: "Run now" held five items the owner had said would wait ("Park h-32 to do later.
  Why don't we have TODO_human for other delayed H tasks").
- 2026-12-20: the kit's own template said the human deletes a done item, against this rule. Seven finished items
  stayed for up to a day, and the human ran some of their steps twice.

## How it is checked
`docs-check` check 15 notes a task marked done while its `H-n` is still queued. The notes read only
the queued sections (`[todo_human] queue` in `standard.toml`, by default every section but
`## Parked`).

## Feedback so far
Helped in 7 projects, hurt in 1, never applied in 3 (2026-12-08); in by the owner's ruling, with
rule 4's steps it carries.
