# Rule 16: decisions carry ids

Every decision is a `D-nnn` row in the decisions ledger of `DESIGN.md`: one line, the date, the
section it belongs to, where it came from. Journals, tasks and later decisions cite `D-nnn`, never
a section number: sections move, ids do not. Answering an open question (`Q-n` from the owner,
`O-n` from the design) produces a `D-nnn`. Another repo's decision is cited `<repo>:D-nnn`.

The same goes for the other things a project keeps referring to: tasks `T-nnn` (`TASKS.md`), the
owner's queue `H-n` (rule 21), spikes `Sn` (rule 2), walkthroughs `W-n` (rule 38) and benchmarks
`B-n`: one row per recorded benchmark in a table under "Benchmarks by id" (id, date, builds
compared, machines, result, journal entry), cited `<repo>:B-n` from elsewhere.

## Why
An agent that reads "as decided in section 4.2" after the file was reorganised finds a different
decision, and acts on it.

## What happened
- 2026-09-26: a project cited another project's decision without its repo name; the check then
  demanded the row in its own ledger.
- 2026-10-20: eight benchmark requests between two repos were cited by their order only; the two
  repos' orders disagreed for the first four, and one result's only handle was a pair of commit
  hashes. The owner asked for `B-1, B-2, ...`.

## How it is checked
`docs-check` check 5 fails on a `D-nnn` cited outside `DESIGN.md` that has no ledger row; check 5b
on a `B-n` without its row.

## Feedback so far
Helped in 20 projects, hurt in 7, never applied in 61 (2026-12-08).
