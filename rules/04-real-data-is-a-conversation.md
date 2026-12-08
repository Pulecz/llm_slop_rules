# Rule 4: real-data and real-device work is a conversation, never a copy-paste list

When the data or the device is reachable from the session's machine, the agent runs the commands
itself, dry-runs first where the tool allows, reads the logs, and asks the human only for what
needs hands: plug, load, power cycle, judge a result, a root or account step. When it is not
reachable, it writes a commented script that can be rerun and logs to a report the agent reads
back.

The human's part is an `H-n` item in `TODO_human.md` (rule 21), written as numbered steps and
printed in chat the moment it is made; every later message says "step N of M". Each step:
- holds only what the human's hands must do; building, reading results and comparing numbers stay
  with the agent;
- carries literal values, never a shell variable or alias from an earlier step, and restates a
  value the human already gave; a secret is said in chat only, never written to a tracked file;
- puts each command in its own fenced block (one block, one Enter), a long one split with ` \`;
- names a step that suspends, reboots, unplugs or installs as such, agreed on its own;
- gives a short value the human types on a line of its own, nothing after its closing backtick.

## Why
A list of forty commands to copy is work moved onto the human, and every copy is a chance to
break something. A conversation lets the agent see the output and fix the next step.

## What happened
- 2026-08-07: tests ran against the live database; a missed patch was destructive, not loud.
- 2026-08-18: 5,407 transcript files lost in a data-directory move.
- 2026-10-10: a scanner spike failed twice as a script; run as a conversation it passed in 20
  minutes.
- 2026-10-13: a variable set in a step two days earlier was empty in a new terminal; a copy went
  to the wrong account, and the owner concluded a password was forgotten.
- 2026-10-29 and 2026-11-30: a comma after a typed value was copied with it, twice.

## How it is checked
`docs-check` check 12 notes an `H-n` that points to a RUN.md or uses a variable no step of it
sets; check 19 notes a typed value with text after its closing backtick.

## Feedback so far
Helped in 66 projects, hurt in 23, never applied in 28 (2026-12-08).
