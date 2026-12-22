# Rule 19: plans and audits are grounded

Every file, function, API or command a plan names is verified to exist before the work starts, or marked
NEW. A code step's approach is read against the functions and lines it names before the plan is approved;
one not read so is marked UNVERIFIED on its step line. A check the session asks the owner to let it run (a
browser, a device) is read first, so a failed run of the session's own making does not cost the owner a
second yes. A write an approved plan's step names (a file outside the repo, a handoff, a release, a command
handed over) has its yes in that approval: the step says what it writes and where, never that it will be
"asked alone", and the write is asked again only when it changed from what the step said; a hard-to-undo
action is a step of its own, or it has no yes (rule 45). Every defect an audit or review records cites its
evidence (`path:line`, or a command and its output) or is marked UNVERIFIED.

## Why
A plan written from memory of the code describes code that may not exist. The human approves it,
and the gap shows up halfway through, as a question or a different build.

## What happened
- 2026-09-06: a review claimed a class of failures was silent; the scripts already exited
  non-zero, and the real gap was found only when the task started.
- 2026-12-04: a step said where to move a piece of setup code without reading it; the build found
  it interleaved with the config loading, built it another way and asked for approval afterwards.
- 2026-12-03: a browser check missed the click its page needs, so the owner was asked a second
  time for the same run.
- 2026-12-09: a write the approved plan named, and had called "asked alone", was asked for again.
- 2026-12-20: a folder was renamed on the strength of an option's text; an approved plan is the yes to a
  hard-to-undo action only where it is a step of its own (rule 45).

## How it is checked
Not by a script: it is a habit of the plan. The plan-progress mod (`contrib/claude-code/`) shows
the plan's steps; NEW and UNVERIFIED are on them for the human to see.

## Feedback so far
Helped in 56 projects, hurt in none, never applied in none (2026-12-08).
