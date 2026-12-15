# Rule 1: the design record lives in the repo

Plan files, chat transcripts and generated summaries are not records. What matters is in `DESIGN.md`
(decisions, constraints, open questions) or in a journal entry (what was done and why); a session that
starts cold finds it there and nowhere else. A generated `STATUS.md` (a dashboard's summary, written by a
local model) is a hint, never the project's record; it is never committed and sits in `.gitignore`: its
text can claim more than the repo backs, and a tracked copy keeps the tree dirty.

## Why
A design kept in a chat or in a plan file outside the repo is gone when the session ends, and the
next session rebuilds it from guesses.

## What happened
- 2026-09-03: a project's design lived in a plan file outside the repo, and the file was lost. Its
  postmortem: "Assumed: the design is locked and recorded. Would break if: the record is outside
  the repo. It was; it is gone".
- 2026-09-05: a design study abandoned one branch without writing down why, and the next branch
  made the same bet.

## How it is checked
No check can tell a record from a summary. The `CLAUDE.md` template sends every new session to
`DESIGN.md` and the journal first.

## Feedback so far
Helped in 8 projects, hurt in 0, never applied in 0 (2026-12-08).
