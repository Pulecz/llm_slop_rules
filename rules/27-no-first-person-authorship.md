# Rule 27: no first-person authorship for the owner

No file, commit message or text meant for others says "I wrote", "I built", "I made" or "my code" for the
owner. The owner had it written by the models named in the `Co-Authored-By` trailers: "tools that <name> had
made". `docs-check` notes the obvious forms in docs (check 13), never a quotation of someone's words; for a
project that goes public, `release-check` refuses them at release.

## Why
Code written by models and presented as one's own misleads every reader about who wrote it and how
it was checked.

## What happened
- 2026-10-11: the owner: "never written as 'I wrote' always written 'I had it written by Models
  X.Y'. People taking credit for LLM's work and hiding CLAUDE.md and all the journals from public
  are infuriating me"; on checking it: "Yes, it has to be checked, I don't want that text
  anywhere".

## How it is checked
`docs-check` check 13 notes the obvious forms in docs, never inside a quotation; for a project that
goes public, `release/scripts/release-check` refuses them at release.

## Feedback so far
Helped in 1 project, hurt in 4, never applied in 11 (2026-12-08).
