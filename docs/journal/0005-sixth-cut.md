# 0005 - The sixth cut, 2.31.0: the kit on macOS

- **Date:** 2026-12-15
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-024

## What + why
An adopter of the private standard on macOS sent a series of eight patches against 2.24.0. docs-check stopped
there with an awk syntax error, since macOS's awk is the one-true-awk, which refuses `?:` forms that gawk takes.
Other scripts used GNU-only calls: in-place sed, `stat -c`, `touch -d`, `cp --parents`, `\|` in a basic regex.
Seven of the eight patches no longer applied, so the fixes were ported by hand in the private standard, each with
a selftest case, and reach the kit in this cut (D-024). Two new cases keep them: one runs the kit under a
one-true-awk where the host has one, and one lists GNU-only calls. `make upgrade` also passes a tooling file
already equal to the current template, which an adopter's session had copied before upgrading.

## Key files walked
- `templates/check-standard.sh` - the awk programs; byte reads under `LC_ALL=C`.
- `templates/commit-msg.sh` - `--numstat -z`.
- `Makefile`, `tools/migrate-settings.sh`, `tools/status.sh`, `tools/adopt-rules.sh` - no in-place sed, BSD
  `stat` and `wc`, a case-insensitive disk.
- `tools/selftest.sh` - runs on BSD tools; the two new cases.

## Assumptions + risks
- **Assumed:** the BSD branches (`stat -f`, `date -r`, padded `wc`) behave as the contributor measured on macOS.
  **Would break if:** a Mac run of the selftest fails them; the cut was tested on Linux only. **DESIGN bet:**
  D-024.

## How to verify
`make check` and `make selftest`; on a Mac, the same.
