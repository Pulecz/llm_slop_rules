# Rule 10: commits carry their reasoning

One logical change per commit, committed unasked once it is self-contained; a conventional prefix (`feat:`,
`fix:`, `docs:`, ...); a body with a `Reasoning:` section carrying the labels `What was wrong:`,
`Evidence:` and `Ruled out:`, and a `Tier: 1|2|3` line (rule 15), so `git log --grep` finds them; the
commit-msg hook refuses `Reasoning:` without the three labels. Files are added by explicit path, never
`git add -A`. Push only when the owner asks.

## Why
The reason for a change is what the next session cannot get back from the diff. Fixed labels make
it findable.

## What happened
- 2026-09-05: the reason for abandoning a branch was never written down, so the next branch made
  the same bet.
- 2026-10-06, across the adopters: 11 to 17% of commits lacked the labels before the hook.

## How it is checked
The commit-msg hook (`make hook`) refuses a body with `Reasoning:` that lacks one of the three
labels.

## Feedback so far
Helped in 2 projects, hurt in 6, never applied in 2 (2026-12-08).
