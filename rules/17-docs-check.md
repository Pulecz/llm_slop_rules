# Rule 17: docs-sync is checked, not trusted

`docs-check` (`make docs-check`, or `just docs-check`) runs before every commit that touches docs,
and a failure blocks the commit. It reads docs only and finishes in under a second; the project's
tests, lint and build are its own targets and never run inside it. `make hook` installs it as the
pre-commit hook, with the commit-msg hook (rules 5, 10 and 15). In the hook a failure prints in full
and the notes as one count line; `make docs-check` lists the notes.

- A public project sets `[commits] email` in `standard.toml`; the hook then refuses a commit from
  another address, or with a clock outside UTC.
- With auditer (a security audit tool, released with this standard) named in the global settings
  file's `[auditer] path`, the hook also runs its fast pass over the staged changes: secrets in the
  diff, shellcheck on staged scripts, new dependencies in lock files against lists of malicious
  packages. Without it the hook prints "fast pass skipped" and commits. A hit is fixed, or accepted
  after a look; a pass that could not run is reported, never bypassed with `--no-verify`.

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

## How it is checked
It is the check. Each of its checks belongs to a rule, and `[rules] adopted` in `standard.toml`
turns off the checks of the rules a project has not adopted.

## Feedback so far
Helped in 15 projects, hurt in 21, never applied in 8 (2026-12-08).
