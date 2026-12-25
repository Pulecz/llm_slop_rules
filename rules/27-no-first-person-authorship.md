# Rule 27: no first-person authorship for the owner, and no quote they never wrote

No file, commit message or text meant for others says "I wrote", "I built", "I made" or "my code" for the
owner. The owner had it written by the models named in the `Co-Authored-By` trailers: "tools that <name> had
made". Quotation marks, "you said" and "the owner wants" are only for words the owner wrote, as they stand,
the message or file at hand. A session's own idea, a guess, and a line a session wrote (TASKS.md, a plan, a
journal) is called that, and work that rests on such a line alone is not work the owner asked for.
`docs-check` notes the obvious forms of the first in docs (check 13), never a quotation of someone's words;
for a project that goes public, `release-check` refuses them at release.

## Why
Code written by models and presented as one's own misleads every reader about who wrote it and how
it was checked. A quote the owner never wrote does the same in small: it makes the agent's idea look like an order.

## What happened
- 2026-10-11: the owner: "never written as 'I wrote' always written 'I had it written by Models
  X.Y'. People taking credit for LLM's work and hiding CLAUDE.md and all the journals from public
  are infuriating me"; on checking it: "Yes, it has to be checked, I don't want that text
  anywhere".
- 2026-12-25: asked why it ran a check of 50 minutes, a session put its own thought in quotation marks, as if the owner had
  said it, and named a line of the task list that another session had written ("where did I say 'it might be wrong'?").

## How it is checked
`docs-check` check 13 notes the obvious forms in docs, never inside a quotation. No script can tell whose
thought a quote is; ask for the message it comes from. For a project that goes public,
`release/scripts/release-check` refuses the obvious forms at release.

## Feedback so far
Helped in 1 project, hurt in 4, never applied in 11 (2026-12-08).
