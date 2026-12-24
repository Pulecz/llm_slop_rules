# Rule 17: docs-sync is checked, not trusted

`docs-check` (`make docs-check`, or `just docs-check`) runs before every commit that touches docs, and a
failure blocks the commit. It reads docs only and finishes in under a second; the project's tests, lint
and build are its own targets and never run inside it. `make hook` installs it as the pre-commit hook,
with the commit-msg hook (rules 5, 10 and 15). Both start only the two scripts they were installed for,
since a branch of somebody else can bring its own: when they refuse one, the session reads what changed in
`scripts/`, and `make hook` again accepts it; `make upgrade` renews them itself. The hooks run from the
adopter's directory, so an adopter nested in a larger repository works, and pass on a branch that lacks
the standard's files (a fork's pull-request branch). In the hook a failure prints in full and the notes as
one count line; `make docs-check` lists the notes, and `STANDARD_NOTES=all` lists them in the hook too.
- A public project sets `[commits] email` in `standard.toml`; the hook then refuses a commit from another
  address, or with a clock outside UTC.
- With auditer (a security audit tool, released with this standard) named in the global settings file's
  `[auditer] path`, the hook also runs its fast pass over the staged changes: secrets in the diff,
  shellcheck on staged scripts, new dependencies in lock files against lists of malicious packages; it reads
  the staged index only and runs nothing of the project, and `make fast-pass` runs it by hand. Without it the
  hook prints "fast pass skipped" and commits. A commit the fast pass blocks (exit 1) is fixed, or
  its hit accepted after a look with `own fast accept ... --reason`; exit 2 (it could not run) is reported,
  never bypassed with `--no-verify`.

## Why
A docs-sync rule that is only trusted drifts, and a check that is slow or named like a full build
gets skipped.

## What happened
- 2026-10-06, across the adopters: 10 of 35 were failing at HEAD. The check had been named `check`,
  collided with the projects' own full checks, and sessions skipped it.
- 2026-10-16: the owner ruled a security fast pass into every commit; with nothing to look up it
  takes about 0.1 s.
- 2026-12-06: 55 note lines on a one-file commit hid its one failure; the hook now counts the
  notes.
- 2026-12-24: auditer (published as fuguhiki) read this repo and found that the commit hook ran whatever check script a
  branch brought along, and that a journal page could carry a command in its file name. Both are closed in 2.39.0: a
  hook starts only the scripts it was installed for.

## How it is checked
It is the check. Each of its checks belongs to a rule, and `[rules] adopted` in `standard.toml`
turns off the checks of the rules a project has not adopted. The checks, by the number the other
pages cite:

| check | what | rule |
|---|---|---|
| 0 | a pending `*_handoff.md` is applied first (a note) | 24 |
| 1 | typography notes and prose width in docs | none |
| 2 | `CLAUDE.md` carries the stamp | none |
| 3 | a TASKS row `done NNNN` has its journal entry | 5 |
| 4 | journal files and the `JOURNAL.md` index agree | 5 |
| 5, 5b | every `D-nnn` and `B-n` cited has its ledger row | 16 |
| 6, 7 | spikes in the risk register have their run and a filled verdict | 2 |
| 8 | no template placeholder left in the adopted docs | none |
| 9 | code is ASCII | 11 |
| 10 | an answered one-shot request is deleted | 24 |
| 11 | no kill by process name or pattern | 25 |
| 12, 19 | steps for the human are in chat, a typed line stands alone | 4 |
| 13 | no first-person authorship for the human (a note) | 27 |
| 14 | a generated `STATUS.md` is not tracked (a note) | 36 |
| 15 | a task done while its run for the human is still queued (a note) | 21 |
| 16, 18 | a TASKS row is one result; `waits on` names real ids | 30 |
| 17 | prior art searched before the first spike (a note) | 31 |
| 20 | invisible characters in docs | 37 |
| 21 | every `W-n` cited has its walkthrough | 38 |
| 22 | no deleting `rsync` in a command handed over | 39 |

## Feedback so far
Helped in 15 projects, hurt in 21, never applied in 8 (2026-12-08).
