# 0001 - The second cut, 2.27.1

- **Date:** 2026-12-08
- **Commits:** the root commit of this repo (D-019)
- **Tier:** 2
- **Decisions:** D-012 to D-019

## What + why
The first cut (0000) carried the 15 rules that helped in at least 10 of the owner's projects. A
stranger's dry run of it found 15 defects: the README never said `git init` or what each adopted file
is for, `make upgrade` overwrote edited tooling where there was no tag, private terms in the kit,
dangling README sections, a placeholder check that read CLAUDE.md only, two real project names in a
mod. The owner then ruled that every rule is public and recommended (D-013): the 15 are marked
tested, the other 24 are listed for the owner to verify, rule 40 is on trial (D-018). The repo is
named llm_slop_rules (D-014), adopts through a questionnaire (D-015), builds its CLAUDE.md template
from the rule pages (D-016) and ships the fleet tools (D-017). Its history was replaced by one root
commit before the first push (D-019).

## Key files walked
- `rules/NN-slug.md` - one page per rule, 40 of them: the rule, why, what happened, how it is
  checked, feedback so far.
- `QUESTIONNAIRE.md` - what an adopter's agent explains and asks: all 40 first, else 10 modals of
  four rules, then `make adopt` with the rules taken.
- `templates/CLAUDE.md` - built by the private standard's `tools/public-sync.py` from the pages,
  each rule between `<!-- rule:N -->` markers that `make adopt RULES=` keeps or drops.
- `tools/selftest.sh` - case 62 replays the README's start by hand in a HOME of its own.

## Assumptions + risks
- **Assumed:** a stranger can adopt from the README alone. **Would break if:** the README-flow case
  passes and a person still gets stuck; the owner's walk is the check. **DESIGN bet:** D-015.
- **Assumed:** the 24 rules not yet verified help a stranger as they helped the owner. **Would break
  if:** feedback reports them hurting more often than helping. **DESIGN bet:** D-013.
- **Assumed:** the gate catches every private name before a commit. **Would break if:** a project
  name is neither on the label map nor a folder under the owner's roots. **DESIGN bet:** D-005,
  D-006.

## How to verify
`make check` and `make selftest` (226 cases) in this repo; `make release-check` with
public_release_standard beside it.
