# 0003 - The fourth cut, 2.29.0, and the owner's walk

- **Date:** 2026-12-08
- **Commits:** this commit, and 7fa0b66 and a6ddfc2 (the rule pages it needed first)
- **Tier:** 2
- **Decisions:** D-022

## What + why
The owner walked 2.28.1 by hand (a walkthrough of the private standard) and it passed all six steps:
an agent with only this repo read the README and the questionnaire, asked the rules' questions, adopted
into an empty project and filled its placeholders until `docs-check` was green; then a MERGE adopt
beside an existing project, and an upgrade that refused an old adopter's files. The walk found:
- an adopted `CLAUDE.md` of 458 lines and 32.8 KB, sent with every request; rule 42 and the split into
  one line per rule plus `docs/rules.md` cut it to about 95 lines and 5.6 KB (D-022);
- `DEST=~/...` reaching make unexpanded under zsh; the kit expands a leading `~/` now;
- the demo project's report back: a plan's closing report left unticked (rule 18 now says it is not a
  plan step) and check 8 passing DESIGN's risk register example row (it fails it now);
- rule 26's page not saying where a step's estimate goes, and rule 24's case against naming no real
  cost; both pages were fixed before this cut (1b3ba3e, b26a938);
- adopt saying nothing beside a Makefile whose default target is `build`; it notes it now, with the
  two other items D-021 left for a new feature (a kept rule leaning on one left out, a repo with no
  journal entry).

## Key files walked
- `templates/CLAUDE.md` - one line per rule; `templates/rules.md` - the texts `docs/rules.md` gets.
- `tools/rules-doc.sh` - writes and verifies `docs/rules.md`; `Makefile` adopt and upgrade call it.
- `rules/42-claude-md-short.md` - the new rule; `QUESTIONNAIRE.md` asks it in modal 11.
- `templates/check-standard.sh` - check 23 (CLAUDE.md over 120 lines), check 4 (no journal entry).

## Assumptions + risks
- **Assumed:** an agent looks a rule's text up in `docs/rules.md` before the work it names. **Would
  break if:** adopters report a rule missed because only its title was in context. **DESIGN bet:**
  D-022.
- **Assumed:** 120 lines leave a project room for its own hard rules. **Would break if:** adopters
  move hard rules out of `CLAUDE.md` only to pass check 23. **DESIGN bet:** D-022.

## How to verify
`make check` and `make selftest` in this repo; a fresh `make adopt` and `wc -l CLAUDE.md`;
`make release-check` with public_release_standard beside it.
