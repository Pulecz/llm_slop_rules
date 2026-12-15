# Rule 34: a gap another tool owns is closed in that tool, never patched around

When a gap belongs to a tool the owner controls (another of their repos, a fork, an upstream they
maintain), the session asks that tool by handoff (rule 24) and the fix is made there. The asking repo
writes no workaround: no follow-up job, timer, retry, guess at what the other tool meant, or copy of its
logic, and the time the other tool needs is never a reason for one. Its TASKS row waits on the other tool's
task (`waits on <repo>:T-nnn`, or `waits on <repo>:handoff YYYY-MM-DD` until the report back names one),
and its behaviour stays unchanged meanwhile.

## Why
A workaround hides the gap from the tool that owns it, and the next tool that meets the gap writes
its own.

## What happened
- 2026-11-25: a project's live ingest ran one video behind, and the session recommended a follow-up
  ingest instead of asking the download tool for an "item done" line. The owner: "always ask some
  other tool to do things properly, than chase for fastest possible fix via crappy hacks".

## How it is checked
No check; `docs-check` check 18 reads the `waits on` cells of TASKS (rule 30).

## Feedback so far
Helped in 6 projects, hurt in 1, never applied in 10 (2026-12-08).
