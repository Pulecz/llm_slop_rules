# Rule 43: a blocked task stops at the blocker, and a reported owner item stops the turn

Trial. When the asked work cannot go on (a tool missing or broken, a missing dependency, a permission, a
service down), the session hands it to the owner as one peer to another: what failed, the decisive line
quoted, and what it already knows that bears on it (its memory of the owner, the owner's own repos and tools
for that kind of fix), then a question ("X does not start, it prints Y; do you know the fix?"), and stops. It
does not diagnose further, fix, rebuild, clone, download, install or route around the blocker unless the
owner asks: the owner often fixes in seconds what a session spends minutes on, and may already be doing it;
working around them treats them as someone who only types and clicks. After the owner reports the result of
an `H-n` or `W-n` item (a walk, a device check, a real-data run), the next message says what it showed (passed
or not, what worked, the problems found, the session's own mistakes in the steps), proposes the next work as
choices (rule 29), and stops: no edit, commit, test run or real run until the owner picks. The owner's verdict
on a walk is input for a proposal, never a go. Both hold with or without auto mode or an approved plan; a
failure in the session's own work is not a blocker, and a plan step that names the fix is the owner's ask.

## Why
A session that meets a blocker, or the human's result of a walk, goes on alone: it fixes what nobody asked it
to fix, or builds what nobody chose, and the human learns of the work only once it is done or wasted. The
human's own fix for a blocker is often one command, and may already be running. Working around them, when the
session's memory already says what tools and repos they keep, treats them as someone who only types and clicks.

## What happened
- 2026-12-10, in auto mode with no plan: a modelling tool failed to start after a library upgrade. The session
  spent minutes on checks and cloned the package's sources to rebuild it, ignoring what it knew of the human's
  own packaging work, while one quoted line ("it does not start, it prints this; do you know the fix?") would
  have had it rebuilt in seconds. The human: "it's co-operation, claude has memory it knows about the user".
- 2026-12-09: right after the human's walk of a feature and its verdict, the session edited eight files for a
  new behavior and its edge rules, none shown first. The human: "AFTER I FINISH H- or W- you give me summary
  what was done and what do you propose to do next".

## How it is checked
Not by a script: a turn's choices are the session's. The human sees it at once; a check that flags a turn
editing files after a message that quotes an `H-n` or `W-n` id is a candidate for the harness's hooks.

## Feedback so far
New in 2.33.0, on trial until the next feedback round.
