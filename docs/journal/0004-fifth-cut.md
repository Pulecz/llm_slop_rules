# 0004 - The fifth cut, 2.30.0: rule 42 in bytes, rule 41 without heredocs

- **Date:** 2026-12-08
- **Commits:** this commit, and 5636736 and c4fe055 (the rule pages it needed first)
- **Tier:** 2
- **Decisions:** D-023

## What + why
Two adopters of the private standard sent it handoffs the day 2.29.0 went out, and both rules changed there:
- Rule 42 counted lines. One adopter's CLAUDE.md failed check 23 at 121 lines its owner had accepted, after six
  rounds of rewrapping prose to the width, two code spans broken across lines. Lines measure the wrong thing:
  what costs is the bytes sent with every request. Check 23 now notes a CLAUDE.md over `[docs] claude_bytes`
  (12000) and fails one over twice that, and CLAUDE.md is exempt from the width (D-023).
- Rule 41 now says a shell command carries no heredoc. Another adopter's session had a heredoc that deleted
  nothing denied by Claude Code's removal check, while the same change made through Write and Edit went through;
  heredocs were a quarter of that session's Bash calls and 71% of their characters.
The kit also gets the private standard's plan_timing cache (a rerun reads only new and changed transcripts) and
the plan-progress mod's fix (it reads this repo's stamp).

## Key files walked
- `rules/41-refused-call-never-resent.md`, `rules/42-claude-md-short.md` - the pages, updated first.
- `templates/check-standard.sh` - check 23 in bytes; the width pass skips CLAUDE.md.
- `templates/standard.toml` - `[docs] claude_bytes`.

## Assumptions + risks
- **Assumed:** 12000 bytes leaves a project room for its own hard rules. **Would break if:** adopters report
  the note on a CLAUDE.md that holds only what every request needs. **DESIGN bet:** D-023.

## How to verify
`make check` and `make selftest`; a fresh `make adopt` and `wc -c CLAUDE.md`; `make release-check` with
public_release_standard beside it.
