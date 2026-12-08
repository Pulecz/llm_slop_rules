# Rule 38: the human walks the features by hand, in groups of about an hour

A walkthrough is a session the human runs by hand: real jobs on one group of features, on copies
the agent prepared, answering what green tests cannot: can the human still use what was built?
Each group is a `W-n`, one row of the `## Walkthroughs` table in `DESIGN.md`: what it walks, the
test copies with a full config (never the human's own data), its status, and below the table its
jobs ("do X - you should see Y", one command per step, rule 4) and its pass line: the human does
the jobs without help, every write reads back right, and the human is not annoyed.

The agent offers the list (never a walk mid-task) when the human asks where things stand or what
a feature does, or when `make progress` shows a heading all done. Before the human gets a group,
the agent rehearses every job on the same copy; each finding is a row the walk waits on; then the
copy is written fresh. A failed walk sends its feature back, and the group is walked again whole.

## Why
A suite tests what its author thought of. The human using the program finds what nobody did.

## What happened
- 2026-11-29: the owner's walk failed on a cover image never saved, which the suite had not
  caught ("if I get annoyed then it's a failure"). The rehearsal of the next group found two
  shortfalls before the owner walked it.
- 2026-11-30: `make progress` read "162 of 229 rows done" when the owner asked whether the
  workflow was still the best they had.

## How it is checked
`docs-check` check 21 fails on a `W-n` cited without its row; `make progress` counts the groups.

## Feedback so far
Helped in 1 project, hurt in 1, never applied in 30 (2026-12-08); in by the owner's ruling.
