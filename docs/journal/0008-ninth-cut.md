# 0008 - The ninth cut, 2.34.0: one memory cap per session, co-operation at a blocker

- **Date:** 2026-12-15
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-027

## What + why
The human asked whether the memory rules had grown pedantic, and ruled the lighter form; they also said what rule
43 was really about. Here that is:
- Rule 35: the human starts the session inside one memory cap, so an ad-hoc command needs no cap of its own; a
  data run, suite, build or benchmark still states its own, and only a data run measures its peak on a small input
  first. The disk half is unchanged.
- Rule 43: a blocker goes to the human as a question, its decisive line quoted with what the session knows of the
  human's own tools; no diagnosis or workaround runs unless asked.
- Rule 40: the size report's hub is the file the most code commits touch, which may not be the largest, from a
  new measurement of three agent-built apps and three controls.
- Rule 39: the reason no longer says whose server it was.
- A handoff may carry its own line `Urgency: this week | this month | whenever`; the upgrade handoff says
  `whenever`.
Each touched page's What happened gains its dated line; the text above `## Why` is written from the blocks.

## Key files walked
- `rules/35-budgets.md`, `rules/39-handovers-delete-nothing.md`, `rules/40-rewrite-entry-gate.md`,
  `rules/43-blocker-stops.md`.
- `templates/rules.md`, `templates/handoff.md`, `templates/handoff-upgrade.md`, `templates/handoff-adopt.md`,
  `templates/REWRITE.md`, `templates/standard.toml`.

## Assumptions + risks
- **Assumed:** a session's commands run inside the cap of the session that started them. **Would break if:** a
  harness starts its shells outside that scope; a command that starts its own scope already leaves it, so a data
  run keeps its own cap. **DESIGN bet:** D-027.

## How to verify
`make check` and `make selftest`; in an adopted repo, `make upgrade` writes the new texts of rules 35, 39, 40 and
43 into `docs/rules.md`.
