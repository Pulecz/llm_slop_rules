# Rule 28: a failure that reached a person or did damage is written down

It gets a short entry in `POSTMORTEM.md` (what failed, who caught it, the cause, the fix commit, the lesson)
in the commit that fixes it; a direction that failed keeps a full entry, naming the ledger lines that broke.
Normal work gets none: a test that fails before the work is called done, a typo, a command that errored and
was run again. The close block's `Failures:` line (rule 18) names the entries a session wrote, so every
session answers whether anything failed.

## Why
A failure fixed forward and never written down is failed again by the next session.

## What happened
- 2026-10-15: an outside adopter, through the owner: "Failures were mentioned but not written to
  POSTMORTEM.md". 97 of 136 adopters had never written an entry while their sessions fixed forward.
- 2026-10-08: a kill-by-name incident (rule 25) went to a separate file, because the old bar, a
  direction gone bad, did not fit it. The owner on the new bar: "small fixes would make spam, don't
  do that".

## How it is checked
No check: whether something reached a person is judgement.

## Feedback so far
Helped in 7 projects, hurt in 0, never applied in 18 (2026-12-08).
