# <Project> postmortems

Two sizes. A full entry per direction that went bad enough to revert, rewrite, or reopen a
DESIGN decision: input = the assumptions + risks ledgers of the journal entries that bet on
the direction, output = a DESIGN change so it cannot recur the same way. A short entry per
failure that reached a person or did damage (rule 28): the owner or a user hit it, or it
cost data, a process, a device or the owner's time. Normal work gets neither: a test that
fails before the work is called done, a typo, a command that errored and was rerun. Write
the entry while the failure is fresh, in the commit that fixes it.

## Short entry

## <YYYY-MM-DD> - <short title> (short)
- What failed: <what happened, in one line>
- Caught by: <who hit it: the owner, a user, a check; their words when they gave some>
- Cause: <the underlying cause, one line>
- Fix: <commit hash and what it changed>
- Lesson: <what prevents it next time, one line>

## Full entry

## <YYYY-MM-DD> - <short title>

### Trigger / symptom
What went wrong and how it showed up.

### Timeline
Journal entries, commits, tags, in order: what was built, when the problem entered, when it
surfaced.

### Root cause
The underlying cause, not the symptom.

### Which assumptions broke
The specific **Assumed / Would break if** lines from the journal ledgers that were wrong,
each as `D-nnn, journal NNNN: <the line>`, so the reader reaches the ledger line that
made the bet, not only the decision. This is the heart of the entry.

### Blast radius / recovery
- Last known-good tag to revert or branch from: `vX.Y.Z`.
- Keep vs discard.

### DESIGN updates
D-nnn rows superseded, D-mmm rows added, sections changed; in the same commit as this
entry (rule 6).

### Lessons
Short, concrete; include any spike that should have run first, and any rule that should be
encoded structurally rather than in a comment.
