# 0010 - The eleventh cut, 2.36.0: how to make a project public, and two actions that ask when they start

- **Date:** 2026-12-22
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-031, D-032

## What + why
- `release/`, 29 files: a how-to, templates and three tools for the day a project is published. The rules behind them
  lived in a repo that was to go public beside this one; the human decided it stays private, since most who use this
  standard never publish and should not have to read it. The texts here that named that repo point at the folder.
  `release.mk` is the folder's own template with its path set to `release`.
- Rule 45: an agent started an unattended session in a second project on an approved plan step, for a measurement that
  needed an idle PC. The human knew neither when nor how long. Those two actions now need the yes when they start.
- Rule 41: an agent stopped an approved run because the human complained about its cost. A complaint is not a stop.
- Rule 30: a task row waited seven weeks on a go nobody had asked for; `docs-check` notes such a row.
- The README's credit names Claude Opus 5.6, which wrote the last two cuts.

## Key files walked
- `release/README.md`, `release.mk`, `.release-check` (the folder's made-up test strings, each counted once by hand).
- `rules/45-hard-to-undo.md`, `rules/41-refused-call-never-resent.md`, `rules/30-tasks-row-size.md`.
- `README.md` (Making a project public, Related projects), `QUESTIONNAIRE.md` (the question before part 4).
- `templates/check-standard.sh` (checks 12 and 18), `tools/names-check.sh` (reads `release/`).

## Assumptions + risks
- **Assumed:** the folder is written again whenever its source changes. **Would break if:** nobody runs the script; the
  copy then checks by older rules than the owner's own. **DESIGN bet:** D-031.

## How to verify
`make check`, `make selftest`, `make release-check`; `make test` in `release/` runs its tools' own tests.
