# Rule 5: the journal entry ships with the code, in the same commit

Every feature and every risky change (tiers 2 and 3, rule 15) and every spike result gets
`docs/journal/NNNN-slug.md`, written from `docs/journal/TEMPLATE.md` and committed with the code it
describes, plus its row in the `JOURNAL.md` index; the commit-msg hook refuses a `Tier: 2` commit that
stages code and no journal file. The entry says what was done and why, the files walked, and its ledger:
what it assumed, what would break it, which DESIGN bet it rests on. It is teaching-style plain English if
the owner does not read the language fluently. Entry 0000 records the adoption of this standard.

## Why
An entry written later is rebuilt from memory and the diff; the ledger of assumptions, the part a
later session needs most, is the part that cannot be rebuilt.

## What happened
- 2026-09-08: a project's review found "the journal did not exist yet, so there are no ledgers to
  quote, which is itself the finding".
- 2026-09-22: a game prototype's ledger was rebuilt from its design document after the fact.
- 2026-10-06, across the adopters: 9 of 269 feature commits shipped without their entry in the
  same commit.

## How it is checked
The commit-msg hook (`make hook`) refuses a `Tier: 2` commit that stages code and no
`docs/journal/NNNN-*` file. `docs-check` checks 3 and 4: a TASKS row marked `done NNNN` has its
entry, and the journal files and the index agree. An entry may end with a `## Standard feedback`
section, one line per rule (helped, hurt, never applied): those lines are how the rules here were
measured, and `make feedback` collects them across your projects.

## Feedback so far
Helped in 5 projects, hurt in 6, never applied in 4 (2026-12-08).
