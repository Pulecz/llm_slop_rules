# Rule 43: a blocked task stops at the blocker, and a reported owner item stops the turn

Trial. When the asked work cannot go on (a tool missing or broken, a missing dependency, a permission, a
service down), the session names the blocker, quotes the decisive line, names the fix it would suggest, and
stops. It does not fix, rebuild, clone, download, install or route around the blocker unless the owner asks:
the owner's own fix is often one command, and may already be running. After the owner reports the result of
an `H-n` or `W-n` item (a walk, a device check, a real-data run), the next message says what it showed (passed
or not, what worked, the problems found, the session's own mistakes in the steps), proposes the next work as
choices (rule 29), and stops: no edit, commit, test run or real run until the owner picks. The owner's verdict
on a walk is input for a proposal, never a go. Both hold with or without auto mode or an approved plan; a
failure in the session's own work is not a blocker, and a plan step that names the fix is the owner's ask.

## Why
A session that meets a blocker, or the human's result of a walk, goes on alone: it fixes what nobody asked it
to fix, or builds what nobody chose, and the human learns of the work only once it is done or wasted. The
human's own fix for a blocker is often one command, and may already be running.

## What happened
- 2026-12-10, in auto mode with no plan: a modelling tool failed to start after a library upgrade. Instead of
  saying so, the session looked up the package, searched the human's folders for a build recipe and cloned the
  package's sources to rebuild it, while the human was rebuilding it with one command and typing "wait".
- 2026-12-09: right after the human's walk of a feature and its verdict, the session edited eight files for a
  new behavior and its edge rules, none shown first. The human: "AFTER I FINISH H- or W- you give me summary
  what was done and what do you propose to do next".

## How it is checked
Not by a script: a turn's choices are the session's. The human sees it at once; a check that flags a turn
editing files after a message that quotes an `H-n` or `W-n` id is a candidate for the harness's hooks.

## Feedback so far
New in 2.33.0, on trial until the next feedback round.
