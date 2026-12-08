# Rule 6: docs-sync

A change that affects `DESIGN.md`, the README, `TASKS.md`, `spikes/README.md` or the journal
updates them in the same commit. An older doc the change contradicts is amended in that commit:
marked superseded and pointing to the new place, never left to drift.

## Why
A docs pass per feature keeps one section true while the rest of the record drifts false, and the
next session trusts all of it.

## What happened
- 2026-09-08: a project's record drifted false, section by section, behind its per-feature docs
  commits.
- 2026-09-22: a project's docs claimed features that were config-only shells.

## How it is checked
No check knows what a change affects. `docs-check` (rule 17) catches the mechanical half: ids with
no row, entries that do not exist, spikes without a verdict.

## Feedback so far
Helped in 3 projects, hurt in 1, never applied in 0 (2026-12-08).
