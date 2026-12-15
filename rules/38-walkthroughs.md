# Rule 38: the owner walks the features by hand, in groups of about an hour

A walkthrough is a session the owner runs by hand: real jobs on one group of features, on copies the
session prepared, answering what green tests cannot: can the owner still use what was built? Each group is
a `W-n` (not padded, never reused), one row of the `## Walkthroughs` table in `DESIGN.md`: what it walks,
the test copies with a full config (state and cache folders inside the copy, never the owner's data), its
status (`waits on T-nnn, ...`, `ready`, `walking H-n`, `passed YYYY-MM-DD`, `failed YYYY-MM-DD, waits on
T-nnn, ...`), and below the table its jobs ("do X - you should see Y", one command per step, literal paths,
rule 4) and its pass line: the owner does the jobs without help, every write reads back right, and the
owner is not annoyed.
The session offers the list, never a walk mid-task, when the owner asks where things stand, what a built
feature does or whether the whole is still right, or when `make progress` shows a heading all done; the list
covers every feature, read from the README's usage part and the help or key lists. Before the owner gets a
group, the session rehearses every job on the same copy (in a pty for a terminal UI) against the pass line;
each finding is a row the walk waits on; then the copy is written fresh. The group's `H-n` is written when
every row it waits on is done, and printed in chat (rule 4). A failed walk sends its feature back, and the
group is walked again whole. `make progress` counts the groups; check 21 fails a cited `W-n` with no row.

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
