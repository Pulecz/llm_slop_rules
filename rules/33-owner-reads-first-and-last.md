# Rule 33: what the owner must read comes first and last, in plain sentences

An owner's question or correction is answered in the turn's first message, before any tool call. The turn
ends after the answer only when it can change the work or needs a lookup (a correction, what to build, the
plan): a lookup is said, done alone, answered, and the turn ends. A side question that needs no lookup and
changes nothing being built ("did you read X", "can I delete Y") gets its answer in a line and the work goes
on in the same turn: it never stops a plan (rule 26) and asks no new approval. While the owner clarifies, no
plan write and no work on an unconfirmed reading. When tool calls follow the answer, the turn's last message
opens with the answer again, in full, above any report and the close block, never pointing back ("as above",
"see earlier"): tool output pushes earlier text out of sight; a question that needs no tool gets none. For
the same reason a file is read with the agent's own file tool, never printed by a shell command (`cat`,
`sed -n`, `git show`), and a command prints about 20 lines at most: longer output (a log, JSON, a diff) goes
to a file in the scratchpad and is read there. A message to the owner is plain full sentences, and every id
in it says what it is (`D-044 (the street layout)`); a terse style is for narration between tool calls only.

## Why
Text between tool calls scrolls away or is hidden by the interface; the human reads the first and
the last message.

## What happened
- 2026-11-22: two direct questions went unanswered in one plan session, and a whole plan was
  written on the session's own reading ("messages lost like this are BIG PAIN").
- 2026-11-26: an answer was the turn's first text, ten tool calls followed, and the last message
  held only the report.
- 2026-11-26: a final message of bare ids ("what is D-044? I'll have to go to DESIGN and find
  that").
- 2026-12-05: a yes/no side question stopped an approved plan.
- 2026-12-19: a disk test's log and JSON printed 750 lines into the chat, over the steps the human was reading
  ("50, even 100 lines in chat output is fine").
- 2026-12-22: an agent printed four handoffs and a dozen file ranges with shell commands, and the human scrolled past
  "like 100 scrolls" to the answer. Over a week, 15% of 35,212 commands had printed over 100 lines, 63% of all lines;
  the limit is about 20 since.

## How it is checked
Not by a script: the template's hard rule is what the agent reads. In Claude Code, the setting `"verbose": true` shows
every output in full; without it a command takes a few lines on the screen, whatever it prints.

## Feedback so far
Helped in 11 projects, hurt in 10, never applied in 1 (2026-12-08).
