# Rule 22: shell scripts are `#!/bin/sh` or `#!/bin/bash`, and the agent's one-liners are written for bash

No zsh-only syntax (`${=v}`, `${f:t}`, `=cmd`, a bare `**`); a glob that must not expand is quoted
(`--include='*.rs'`); loops and anything with a glob go in a script file, not a one-liner. A command left
running unattended (in the background, under `nohup`, a long test suite) gets `</dev/null`, so a program
that prompts fails at once instead of waiting forever.
The session's ad-hoc commands (probes, one-off checks, breakage runs) never delete: a probe is a script file
in the session's scratchpad, run by its path, each run in a fresh `mktemp -d` directory that it leaves
there, and damage a probe needs is a `mv` aside. What passes 100 MB goes to a disk, the project's ignored
output directory or `~/.cache/<project>/`, never to the scratchpad or /tmp, which can be memory and which
nothing clears when a session ends. Deleting stays in project code that its tests cover. A
session the harness gives no scratchpad makes one with `mktemp -d` outside the repo at its first probe, says
its path, and uses it the same way.
A variable in a pattern or a path given to `pgrep`, `kill`, `rm` or `find` is written `${v:?}`, so an empty
one fails instead of matching everything. A check that gates a commit is never piped into something that
hides its exit status (`check | grep x && git commit`). A probe, dry run or test never opens a window on the
owner's screen: it runs with `WAYLAND_DISPLAY` and `DISPLAY` unset, or on a headless display of its own, and
sets what asks for input (pinentry, askpass) before the first command that can start it; a window the work
needs is asked for first.

## Why
The agent's shell is often not the human's, and a one-liner that works in bash aborts in zsh. A
probe that deletes asks the human to confirm a command that can hit what it did not mean to. An
empty variable in a pattern matches everything, a pipe hides a failed check, and a probe that opens
a window interrupts the person at the screen.

## What happened
- 2026-09 to 2026-10, in the owner's transcripts: 3,061 "no matches found" aborts, about half of
  them from an unquoted `--include=*.ext`.
- 2026-10-20: a background test run asked a yes-or-no question on a stdin that never answered and
  waited 1 h 50 min.
- 2026-11-26: a probe ended in two deleting commands; the owner: "I am tired of such commands, I
  have to confirm them".
- 2026-12-23: hundreds of sessions had left their output in `/tmp`, which was memory on that machine; it ran out of
  memory (rule 35).
- 2026-12-13: an adopter marked the scratchpad sentence as hurting, for a session whose harness gives none.
- 2026-12-19, one session: `pgrep` with an empty variable listed every process of the machine; a failing check piped
  into `grep` let two commits through; a dry run on throwaway keys opened a passphrase window on the human's
  desktop, twice ("you ... open something I didn't ask for").

## How it is checked
No check; shellcheck, where the project runs it, catches part of it.

## Feedback so far
Helped in 2 projects, hurt in 5, never applied in 2 (2026-12-08).
