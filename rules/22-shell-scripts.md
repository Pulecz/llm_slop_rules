# Rule 22: shell scripts are `#!/bin/sh` or `#!/bin/bash`, and the agent's one-liners are written for bash

No zsh-only syntax (`${=v}`, `${f:t}`, `=cmd`, a bare `**`); a glob that must not expand is quoted
(`--include='*.rs'`); loops and anything with a glob go in a script file, not a one-liner. A command left
running unattended (in the background, under `nohup`, a long test suite) gets `</dev/null`, so a program
that prompts fails at once instead of waiting forever.
The session's ad-hoc commands (probes, one-off checks, breakage runs) never delete: a probe is a script file
in the session's scratchpad, run by its path, each run in a fresh `mktemp -d` directory that it leaves
there, and damage a probe needs is a `mv` aside. Deleting stays in project code that its tests cover. A
session the harness gives no scratchpad makes one with `mktemp -d` outside the repo at its first probe, says
its path, and uses it the same way.

## Why
The agent's shell is often not the human's, and a one-liner that works in bash aborts in zsh. A
probe that deletes asks the human to confirm a command that can hit what it did not mean to.

## What happened
- 2026-09 to 2026-10, in the owner's transcripts: 3,061 "no matches found" aborts, about half of
  them from an unquoted `--include=*.ext`.
- 2026-10-20: a background test run asked a yes-or-no question on a stdin that never answered and
  waited 1 h 50 min.
- 2026-11-26: a probe ended in two deleting commands; the owner: "I am tired of such commands, I
  have to confirm them".
- 2026-12-13: an adopter marked the scratchpad sentence as hurting, for a session whose harness gives none.

## How it is checked
No check; shellcheck, where the project runs it, catches part of it.

## Feedback so far
Helped in 2 projects, hurt in 5, never applied in 2 (2026-12-08).
