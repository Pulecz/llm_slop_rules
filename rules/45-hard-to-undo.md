# Rule 45: a hard-to-undo action runs only on the owner's yes to that action

Trial. Moving, renaming or deleting a folder or the owner's files, pushing, publishing, sending, installing,
and writing the home directory's configuration or another repo (the handoff files of rules 23 and 24
excepted) run only after the owner's yes to that action and its target. The yes is the answer to a question
that asks just that, or the approval of a plan in which the action is a step of its own naming the target
("rename `old-name` to `new-name`"). An option's text, its case against included, a step that only implies
the action, a TASKS row or a `D-nnn` is never that yes: a choice that would bring such an action with it
says so and asks for it apart. A standing instruction in the owner's own CLAUDE.md that names the action is
a yes. What git brings back, and what the session itself made this session, needs none.
Two actions need a yes of their own; a plan that lists them is not enough:
- Starting another agent session, in this repository or another, from a shell, a script, a schedule or the
  cloud: never, unless the session offers that start and the owner says yes to it. The offer names the
  repository, what the session does there, how many minutes, and what the PC must be free of. A plan with
  such a start asks it before the plan begins, as a question of its own, while the owner is there, and
  nothing waits for one in the middle of the plan. A yes to a question that names the repository ("May I
  start Claude sessions in `other-repo`?") holds for every start there until this session ends; a yes to one
  that quotes a command holds for that command. A standing yes names two repositories, the one a session
  works in and the one it may start others in, and the owner alone writes it.
  Drawing a design with the agent's own tools starts no session and needs no such yes.
- A run whose result other work on the PC would spoil, or that loads the PC for more than 30 minutes:
  asked at the moment it starts, since it depends on what the PC does then. The question says what runs,
  how many minutes, what must stay off meanwhile (compiling, a browser, a game, other sessions), what it
  loads, and what happens to the result if the PC is used anyway. One line says when it starts ("PC needed
  free until about 07:10") and one when it ends ("PC free again"). On a busy PC it is not started and
  nobody is asked to stop their work: it is offered for later. A spike's RUN.md says it in its line
  `Needs the PC free:`; `docs-check` notes one that speaks of an idle machine without that line (check 12). A
  shorter suite, build or release goes on under the plan.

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
- 2026-12-22: a session started an unattended one in a second project, as its approved plan said. The human did not
  know when it would start, that it would run for two hours, or that the PC had to be idle for its measurement;
  their other projects were compiling. Stopped after about 23 minutes, it left unfinished files. The human: "If you
  explicitly ask me, that you can run it and I explicitly approve, then it's ok, that didn't happen last time"
  (spelling corrected). So these two actions need a yes of their own.
- 2026-12-22: the hook below took the word "claude" in a script that drew pictures for a start. Its prompt held an
  approved plan for over 8 hours, with nobody there. The human: "it should have asked at the start of the plan where I
  could confirm". So another session is asked for before the plan begins, and the hook lost its false alarms.
- 2026-12-24: a project starts sessions in nine others, and its human had said yes to that several times. The hook knew
  only a yes to a quoted command and asked 15 times in two days. A yes that names the repository holds now, and so does
  a list the human writes.

## How it is checked
Check 12 notes a spike's `RUN.md` that speaks of an idle machine and has no `Needs the PC free:` line. The rest is
not checked by the kit: what counts as a yes is in the conversation. (In Claude Code, a PreToolUse hook that answers
`ask` turns a command that starts `claude` into a prompt. It must look for a start, not for the word: a false alarm
holds a plan that nobody watches.)
A plan shows a hard-to-undo action before it is approved, as a step of its own that names its target.
`contrib/claude-code/move-project/` moves a project folder together with its Claude Code history.

## Feedback so far
New in 2.35.0, on trial until the next feedback round; the two actions in 2.36.0, the first asked before the plan
since 2.37.0, with a yes to a repository since 2.39.0.
