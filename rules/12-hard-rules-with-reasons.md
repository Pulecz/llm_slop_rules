# Rule 12: hard rules in CLAUDE.md are prohibitions with the reason attached

Each hard rule in a project's `CLAUDE.md` says what never happens and why (a `Reason:` naming the failure
that taught it). Where it can be, the rule is encoded in a type or a structure the code cannot get around,
not in a comment; comments get re-broken.

## Why
A rule without its reason gets argued away by the next session; a comment gets edited away by the
next refactor.

## What happened
No incident was recorded in the owner's projects.

## How it is checked
`docs-check` check 8 fails a `CLAUDE.md` that still carries the template's placeholders, its empty
`Reason:` among them.

## Feedback so far
Helped in 3 projects, hurt in 0, never applied in 2 (2026-12-08).
