# Rule 23: upgrades arrive as `standard_handoff.md`

A project gets a new version of the standard as a handoff (rule 24). In the checkout of
llm_slop_rules, `make status` lists the projects (the stamped repos under `PLAYGROUND`, by default
`~/playground`) with the version each carries, and `make handoff` writes an untracked `standard_handoff.md`
into each one that is behind (`make handoff DRY=1` shows who would get one). The project's own session
applies it first thing: `make upgrade DEST=<repo>` from the checkout refreshes the tooling and bumps the
stamp, the handoff's steps walk the doc changes, and the session commits and removes the file with `make
handoff-done` (rule 24). `docs-check` notes a pending handoff with its age and never fails on it. A project
someone else owns is named in `.status-exclude` and upgraded by its owner, from their own checkout.

## Why
A standard that projects copy once drifts: each project stays on the version it was adopted at.

## What happened
- 2026-10-06, across the adopters: 32 of 43 were behind, four releases had never reached anyone,
  and 8 projects were stamped by copying a sibling and carried no tooling at all.
- 2026-10-20: a friend's project, cloned by the owner, was listed as behind with no way for a
  handoff to reach its owner.

## How it is checked
`docs-check` notes a pending `standard_handoff.md` with its age (rule 24); `make status` lists who
is behind; `make handoff-done` removes the applied handoff only at the sha256 of its read (rule 24).

## Feedback so far
Helped in 7 projects, hurt in 6, never applied in 0 (2026-12-08).
