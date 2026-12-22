# Rule 38: a walkthrough is the owner's to ask for, and never repeats what the session tested

What the session can test itself (unit and pty tests, a rehearsal of the jobs on a throwaway copy) it tests
and reports, and never hands to the owner. What it cannot see (the real desktop: window focus, workspace
rules, notifications on screen; a real device) is said in one line, as what to notice in normal use.
A walkthrough is written only when the owner asks for one: never a plan step, never offered on a finished
heading or on the owner's signals. It is a `W-n` (not padded, never reused), one row of `## Walkthroughs` in
`DESIGN.md`: what it walks, the test copies with a full config (state and cache folders inside the copy,
never the owner's data), its status (`waits on T-nnn, ...`, `ready`, `walking H-n`, `passed YYYY-MM-DD`,
`failed YYYY-MM-DD, waits on T-nnn, ...`, `dropped YYYY-MM-DD (D-nnn)`), and below the table its jobs as
rule 4's steps and its pass line: the owner does the jobs without help, every write reads back right, and the
owner is not annoyed. The session rehearses the jobs first (in a pty for a terminal UI); each finding is a row
the walk waits on; the group's `H-n` is written when every such row is done, and printed in chat (rule 4). A
walk is `passed` only on the owner's plain pass; a hedged report ("idk", "I guess") is asked about first. A
failed walk sends its feature back, and the group is walked again whole. `make progress` counts the rows but
the `dropped` ones; check 21 fails a cited `W-n` with no row.

## Why
A suite tests what its author thought of, and no test sees the human's real desktop; the human using the
program finds what nobody did. But a walk through jobs the agent has already passed finds nothing, spends an hour
of the human's time and teaches them to answer "I guess". So the agent tests all it can, and the human walks when
they want to.

## What happened
- 2026-11-29: the owner's walk failed on a cover image never saved, which the suite had not
  caught ("if I get annoyed then it's a failure"). The rehearsal of the next group found two
  shortfalls before the owner walked it.
- 2026-11-30: `make progress` read "162 of 229 rows done" when the owner asked whether the
  workflow was still the best they had.
- 2026-12-17: an agent rehearsed two walks, passed every job, then handed both to the human as 15 and 18 steps, with
  windows named "A" to "E" and canned prompts to type. The walk found nothing new, and "idk I guess done" was
  recorded as passed. The human: "don't repeat [walks] that were ... tested ... unless they're asked for". Until
  2.35.0 this rule told the agent to offer them.

## How it is checked
`docs-check` check 21 fails on a `W-n` cited without its row; `make progress` counts the groups, the
`dropped` ones left out.

## Feedback so far
Helped in 1 project, hurt in 1, never applied in 30 (2026-12-08); in by the owner's ruling. The
counts are of the rule as it was until 2.35.0.
