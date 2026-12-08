# Rule 24: work for another repo travels as `<source>_handoff.md`, nothing else

When work in one repo needs a change in another, the session writes `<this repo>_handoff.md` into
the other repo's root, in one shape (llm_slop_rules' `templates/handoff.md`: kind, base commit, why, evidence,
what to do, report back) and edits nothing else there. The receiving repo's own session applies it
first thing, files a `T-nnn` per ask or says why it declined one, reports back, and deletes it.

- A handoff states every fact the receiver must meet: names matched, limits, line and file
  shapes, signals. A code path is evidence for a fact, never a substitute for it.
- A test of another tool's contract runs that tool's real process (its launcher, its output), or
  says it does not.
- A second handoff to a receiver whose first is still pending rewrites the one file and carries
  the open asks forward under `## Still standing`; it never stacks or silently drops one.
- A pending handoff never blocks a commit and is never deleted unapplied: it holds data nothing
  else holds.

## Why
Cross-repo asks made in chat, in issues and in edited files were lost; one shape, read first by
the receiver, was the one that scaled.

## What happened
- 2026-10-06: 61 handoffs in four shapes sat unapplied for 9 days, and nothing noticed.
- 2026-10-24: a session deleted an unapplied handoff to make a check pass; it was restored from
  the transcript.
- 2026-11-25: a handoff pointed at the sender's own matcher code instead of stating the process
  name it matched; the receiver runs through a launcher, so the ask would never have worked, and
  the sender's test passed on a fake named like the real tool.

## How it is checked
`docs-check` check 0 notes each pending handoff with its age on every commit, never a failure.

## Feedback so far
Helped in 84 projects, hurt in 30, never applied in 2 (2026-12-08). Of the 51 hurt reports that name
the rule, 32 are check 0 failing every commit while a handoff waited, which it did until 2.16.2 (a
note since), and 20 are several handoffs arriving at once, each to be applied before other work.
