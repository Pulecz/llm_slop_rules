# Rule 45: a hard-to-undo action runs only on the owner's yes to that action

Trial. Moving, renaming or deleting a folder or the owner's files, pushing, publishing, sending, installing,
and writing the home directory's configuration or another repo (the handoff files of rules 23 and 24
excepted) run only after the owner's yes to that action and its target. The yes is the answer to a question
that asks just that, or the approval of a plan in which the action is a step of its own naming the target
("rename `old-name` to `new-name`"). An option's text, its case against included, a step that only implies
the action, a TASKS row or a `D-nnn` is never that yes: a choice that would bring such an action with it
says so and asks for it apart. A standing instruction in the owner's own CLAUDE.md that names the action is
a yes. What git brings back, and what the session itself made this session, needs none.

## Why
An action mentioned in passing gets read as agreed. The human picked an option for its first line; the rename in
its case against was never a question to them. What cannot be undone then costs hours, and trust in every later
answer they give.

## What happened
- 2026-12-20: an agent renamed a project's folder with `mv`. The rename stood only in the case against of two
  options the human had picked for other reasons, and what had made it useful was gone by then. Claude Code keys
  its history by the folder's path, so three days of transcripts and memory were orphaned, and the recovery took
  the human an hour. The human: "this has to be a new rule".
- 2026-12-22: the report asked that an approved plan never counts as the yes. The human ruled "Only as its own
  plan step": asking again before every such action would stop a plan they had left running.

## How it is checked
Not by a script: what counts as a yes is in the conversation. A plan shows it before it is approved, each such
action being a step of its own that names its target. `contrib/claude-code/move-project/` moves a project folder
together with its Claude Code history.

## Feedback so far
New in 2.35.0, on trial until the next feedback round.
