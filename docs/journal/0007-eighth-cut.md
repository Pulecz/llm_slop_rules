# 0007 - The eighth cut, 2.33.0: rule 43, the step format, a shorter upgrade handoff

- **Date:** 2026-12-15
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-026

## What + why
Every open row the private standard had from its adopters went into one release, by the owner's ruling
("EVERYTHING"). Here that is:
- Rule 43, new and on trial: a blocked task stops at the blocker, and a reported owner item stops the turn. Its
  page `rules/43-blocker-stops.md` is written here: the Why, What happened (two adopters' sessions that went on
  alone), How it is checked and Feedback.
- New clauses in rules 4 (one format for a step handed to the human), 19 (a write a plan step names is not asked
  again), 22 (a session with no scratchpad) and 26 (a choice a user sees is asked before approval); each page's
  What happened gains the dated line that earned it, and its text above `## Why` is written from the block.
- `[checks] not_ids` for a product name shaped like an id; docs-check reads a file name with a space as one file.
- The upgrade handoff a release writes into each adopting repo cuts the steps with nothing to do there and names
  the CHANGELOG by path.
The private standard's opt-in rule stays out of this cut (D-026); the kit's `[rules] opt_in` setting has nothing to
list here.

## Key files walked
- `rules/04-*.md`, `rules/19-*.md`, `rules/22-*.md`, `rules/26-*.md`, `rules/43-blocker-stops.md`.
- `templates/rules.md`, `templates/CLAUDE.md`, `templates/check-standard.sh`, `templates/standard.toml`,
  `templates/TODO_human.md`, `templates/DESIGN.md`, `templates/handoff-upgrade.md`, `tools/handoff.sh`.

## Assumptions + risks
- **Assumed:** rule 43 holds for sessions without auto mode or a plan too. **Would break if:** a harness's own
  stop behavior differs; the trial's feedback round says. **DESIGN bet:** D-026.

## How to verify
`make check` and `make selftest`; in an adopted repo, `make upgrade` writes rule 43 into `docs/rules.md`.
