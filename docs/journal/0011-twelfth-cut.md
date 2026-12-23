# 0011 - The twelfth cut, 2.37.0: less output, files a prompt pulls in, a public name taken for a private one

- **Date:** 2026-12-23
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-034

## What + why
- `release-check` and `scrub-history` took a public project's name for the private one it begins with. The check then failed
  for good, and the scrub would have written the private name's phrase into the public name everywhere. A public name in
  `labels.tsv` now shields what is inside it. A longer private name still wins, and your `tokens` file is never softened.
- Rule 33: an agent printed whole files with shell commands, and the human lost the answer above them. Files go through the
  agent's own file tool, and a command prints about 20 lines.
- Rule 37: `claude -p` sends along any file its prompt names with an `@`. A script that feeds it a stranger's text turns that
  off, by the one switch there is.
- Rules 26 and 45: the yes for another agent session comes before the plan begins. A prompt in the middle of one waited over 8
  hours, and it was a false alarm.
- `release/README.md`: two-factor authentication with a hardware key is advice, no longer a condition.

## Key files walked
- `release/scripts/release-check.awk` (`cover`, `covered`), `release/scripts/scrub-history` (the rows it builds),
  `release/scripts/scrub-history.awk` (rule 3), and both test folders.
- `rules/26-estimates.md`, `rules/33-owner-reads-first-and-last.md`, `rules/37-outside-text-is-data.md`,
  `rules/45-hard-to-undo.md`.

## Assumptions + risks
- **Assumed:** every private project has a row in `labels.tsv`. **Would break if:** one without a row has a name that begins
  with a public one; the short private name inside no longer catches it.
- **Assumed:** Claude Code keeps the switch of rule 37. **Would break if:** a later version drops it; a tool that depends on it
  asks the installed one.

## How to verify
`make check`, `make selftest`, `make release-check`; `make test` in `release/` runs its tools' own tests.
