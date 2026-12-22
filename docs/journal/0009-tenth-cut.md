# 0009 - The tenth cut, 2.35.0: rule 45, walkthroughs on request, and rule 43 in the lists

- **Date:** 2026-12-22
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-030

## What + why
Seven projects reported failures between 2026-12-16 and 2026-12-21; the human ruled on each. Here that is:
- Rule 45, new and on trial, with its page `rules/45-hard-to-undo.md`: an agent renamed a project's folder because an
  option the human had picked for another reason mentioned it.
- Rule 38, a new title and text: the agent tests what it can, and a walkthrough is written only when the human asks.
- Rule 29: the agent never answers the human's open questions itself; one had decided 17 inside a plan.
- Clauses in rules 4, 18, 19, 21, 22, 24, 33, 35 and 41, each page's What happened with its dated line.
- The README's table and `QUESTIONNAIRE.md` had never named rule 43, in since 2.33.0: a person choosing rule by rule was
  not asked about it, and "all 42" installed 43. Both name all 44 now, and the sync stops when one is missing.
The private standard's rule 44 is opt-in and stays out of the cut (D-026), so the numbers skip it.

## Key files walked
- `rules/45-hard-to-undo.md`, `rules/38-walkthroughs.md`, `rules/29-choices-argue-against.md`,
  `rules/04-real-data-is-a-conversation.md`, `rules/22-shell-scripts.md`.
- `README.md`, `QUESTIONNAIRE.md`.
- `Makefile` (`upgrade`), `templates/check-standard.sh`, `templates/handoff-upgrade.md`, `templates/TODO_human.md`,
  `tools/known-tooling.sh`, `tools/status.sh`.

## Assumptions + risks
- **Assumed:** an agent knows a hard-to-undo action that rule 45's list does not name. **Would break if:** the next damage
  comes from such an action; then the list grows. **DESIGN bet:** D-030.

## How to verify
`make check` and `make selftest`; in an adopted repo, `make upgrade` writes rule 45 into `docs/rules.md` and prints
`upgrade: step 2's diff: ...`.
