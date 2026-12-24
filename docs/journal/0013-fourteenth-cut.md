# 0013 - The fourteenth cut, 2.39.0: a review's findings closed

- **Date:** 2026-12-24
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-036

## What + why
- auditer (published as fuguhiki) read this whole repo before its first push and gave no stamp. What it found had one shape: a
  check that looks at a stranger's work must not run any of it. A file's name, a tag, a branch's own script, a setting in the
  checked project, a committed handoff: each could give an order. None can now, and each has a test that fails without its
  fix.
- `scrub-history` is written in Rust, in the same program as `release-check`. It was compared with the old one on two real
  histories and an odd-shaped one: every commit id is the same.
- A machine ran out of memory while an agent repeated a small test. Rule 35 names such a run, the check counts what lies in
  `/tmp`, and `make memory-cap` prints a cap for whoever wants one.

## Key files walked
- `templates/check-standard.sh` and `templates/commit-msg.sh` (the checks), `templates/standard.mk` and
  `templates/standard.just` (`hook`, `handoff-done`, `memory-cap`).
- `release/release-check/src/`: `git.rs` (what of git is trusted), `private.rs`, `metadata.rs`, `scrub/` (the history
  rewrite).
- `tools/git-read.sh`: how the tools ask git about a project that is not theirs.

## Assumptions + risks
- **Assumed:** you read a change to the check script before you accept it with `make hook`. **Would break if:** it is accepted
  unread; the hook can only say that it changed.
- **Assumed:** the review found what there is. **Would break if:** a check that nobody attacked still runs something; the next
  review looks at the fixes first.

## How to verify
`make check`; `make selftest`; `make -C release test`. For one fix: take it out and run them again.
