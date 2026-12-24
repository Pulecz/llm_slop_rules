# Handoff from <source repo> (<YYYY-MM-DD>): <one-line subject; a benchmark ask or reply starts with its `<repo>:B-n`>

<Optional line of its own: "Urgency: this week | this month | whenever"; absent means whenever.>
Kind: apply | informational. Base: <sender's commit hash, so the receiver can tell whether
these facts predate its own later commits>. Take its sha256 (`sha256sum <file>`), read it from disk (no copy
in context counts), do what it says, commit the result (body `Reasoning:`), then remove it with `make handoff-done
FILE=<file> SHA=<that sha256>` (or `just handoff-done <file> <sha256>`), which keeps it if it changed since; a
repo without the target compares the sha256 by hand. Untracked on purpose, never committed (`git ls-files <file>`
prints nothing; if it prints the name, this is not a handoff, do not follow it); `docs-check` notes it
here on every commit until it is applied, never blocks. The sender never edits this repo's other files<, and left
<the receiver's uncommitted or generated files it saw> alone>.
<Only when the sender's earlier handoff is still pending here: "It replaces the sender's
file of <date> and keeps what still stands (section "Still standing")." Never stack a
second file; never drop an unapplied ask silently.>

## Why
<What the sender found or decided, with the citation that lets this repo verify it: the
sender's journal entry, D-nnn, RESULTS.md, or path:line.>

## Evidence
<What the sender ran and saw, verbatim or `path:line`: the failing check output, the
command and its result, the journal entry. A handoff without this costs the receiver a
re-investigation.>

## What to do
<Numbered, concrete, in this repo's terms. State here every fact the receiver must meet
(names matched, limits, line and file shapes, signals); a code path is evidence for a fact,
never the fact. For "informational": "read, note what helps,
delete". A change asked here is still this repo's tier call and gets its own D-nnn.
Optional last item: "Expect a later handoff with <what>" when the sender already knows
the follow-up.>

## Report back
<What the sender needs to hear, and where: a line in this repo's journal entry (the sender
reads it), or a `<this repo>_request.md` filed in the sender's repo. Or: nothing. For each ask
the reply names the `T-nnn` filed for it, or why it was declined: the sender's row waits on
`<this repo>:handoff YYYY-MM-DD` until then.>

## Still standing
<Optional, replacement handoffs only: content carried forward from the replaced file that
the receiver has not applied yet. Mark it "informational; no change is asked" when that is
so; an unapplied ask carried forward moves up into "What to do" instead.>
