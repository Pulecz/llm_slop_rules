# 0002 - The third cut, 2.28.0

- **Date:** 2026-12-08
- **Commits:** this commit, and 88aa0ca and a7f7647 (the rule pages it needed first)
- **Tier:** 2
- **Decisions:** D-020, D-021

## What + why
The owner ruled the private standard's proposals on held tool calls ("I guess all good"): rule 41, on
trial, says a call the human refused is never sent again as it was and a stop means no tool call;
rule 26 names the steps a harness can hold (D-020). A second stranger's run of 2.27.1, an agent with
only this repo's README, found 19 defects (D-021). The worst: rule 12's own page held `Reason: <`, a
phrase `docs-check` fails, so no adopter of rule 12 could get it green without editing the rule; and
`docs-check` let half the template lines pass unfilled. Both are fixed, with selftest cases.

## Key files walked
- `rules/41-refused-call-never-resent.md` - the new rule; `QUESTIONNAIRE.md` asks it as modal 11.
- `rules/12-hard-rules-with-reasons.md` - reworded; the sync refuses a page holding a placeholder.
- `rules/17-docs-check.md` - the checks by the number the other pages cite.
- `templates/check-standard.sh` - check 8's new phrases, the journal entry check, stderr.

## Assumptions + risks
- **Assumed:** a stranger now adopts without editing a rule's text. **Would break if:** the owner's
  walk by hand still hits a placeholder that is not a template line. **DESIGN bet:** D-021.
- **Assumed:** rule 41 holds as text. **Would break if:** refused calls are sent again in the month to
  2027-01-08; the private standard's research queue then proposes a guard. **DESIGN bet:** D-020.

## How to verify
`make check` and `make selftest` in this repo; `make release-check` with public_release_standard
beside it.
