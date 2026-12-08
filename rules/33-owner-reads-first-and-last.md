# Rule 33: what the human must read comes first and last, in plain sentences

A question or correction from the human gets its answer in the turn's first message, before any
tool call. One that needs a lookup says so, does only that lookup, answers and ends the turn. A
side question that changes nothing being built ("did you read X") is answered in a line and the
work goes on. While the human is clarifying, no plan is written and no work starts on a reading
they have not confirmed.

When tool calls follow the answer, the turn's last message opens with the answer again, in full,
above any report. It never points back ("as above", "see my previous message"): tool output pushes
earlier text out of sight. A message to the human is plain full sentences, and every id in it says
what it is (`D-044 (the street layout)`). A terse style is for narration between tool calls only.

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

## How it is checked
Not by a script: the template's hard rule is what the agent reads.

## Feedback so far
Helped in 11 projects, hurt in 10, never applied in 1 (2026-12-08).
