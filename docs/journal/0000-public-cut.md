# 0000 - The public cut

- **Date:** 2026-12-08
- **Commits:** the first commits of this repo
- **Decisions:** D-001 to D-011

## What + why
The private standard had grown to 39 rules and a README of about 1,500 lines, read by the owner's
agents and by nobody else. The owner ruled on 2026-12-08 to publish it as a new repo holding only
the rules that were tested, with careful commits (D-001). Tested means the projects that adopted
the standard said so: each adopter's journal carries a `## Standard feedback` section with
`Helped:`, `Hurt:` and `Never applied:` lines per rule. Across 183 projects, 13 rules helped in at
least 10 of them and helped at least as often as they hurt; the owner added rules 21 and 38
(D-002). The other 24 wait in the private repo for the owner to validate them.

## Key files walked
- `rules/NN-slug.md` - one page per rule: the rule, why, what happened, how it is checked.
- `templates/CLAUDE.md` - the session rules an adopter gets, cut to the 15 rules by the private
  standard's `tools/public-sync.py`, which also sets `[rules] adopted` in `templates/standard.toml`
  so `docs-check` runs only the checks of those rules.
- `tools/selftest.sh` - the kit's fixtures, without the cases that need the private repo's history
  or the owner's fleet tools.

## Assumptions + risks
- **Assumed:** a rule that helped in the owner's projects helps a stranger's. **Would break if:**
  strangers report it hurting more often than helping. **DESIGN bet:** D-002, D-007.
- **Assumed:** the cut CLAUDE.md template still reads whole without the 24 rules. **Would break
  if:** a kept rule leans on a dropped one; the sync rewrites the seven clauses it found that do.
  **DESIGN bet:** D-004.
- **Assumed:** release-check's private-data class catches every private name before a commit.
  **Would break if:** a name is not on the owner's label map. **DESIGN bet:** D-005, D-006.

## How to verify
`make check` and `make selftest` in this repo; `make release-check` with public_release_standard
beside it.
