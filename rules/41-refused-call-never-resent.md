# Rule 41: a call the human refused is never sent again as it was, and "stop" means no tool call

Trial. When the human rejects a tool call, or says no to one the agent's harness held for approval,
the agent does not send it again unchanged: it says what it will change and waits for a go on that.
A message from the human mid-turn that says stop means no tool call at all, reads included, until
the human's next message. An edit by script (a heredoc, or a script run by its path) is allowed when
it is checked like an editor edit: its old text copied from a fresh read, never typed from memory;
the diff read back; the tests run before the commit. A call the harness held is never moved into a
script, a patch or any other route to get past the approval prompt: the prompt goes, and the check
with it.

## Why
A refusal is the human's only brake on an agent at work. Sent again, routed around or ignored, it
stops being one, and the human stops trusting the run.

## What happened
- 2026-12-08: a script editing a Makefile was held for approval twice and rejected. The agent sent
  it again unchanged, then ran the same edit as a script by path, which failed twice on old text
  typed from memory, and fired three edits while the human was saying stop ("NEVER WORK LIKE THAT
  EVER ... AGAIN").
- A survey of seven months of the owner's transcripts (2026-12-08): the human was asked on 0.1% of
  tool calls; a refused heredoc was sent again 9 times; the same edit run as a script by path was not
  held, the prompt seeing only the path.

## How it is checked
Not by the kit: it is the agent's conduct, and the session transcript shows it. A guard in the
plan-progress mod that refuses a call sent again waits until this rule has run a month (2027-01-08).

## Feedback so far
New in 2.28.0; no reports yet.
