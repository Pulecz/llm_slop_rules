# Rule 41: a refused call is never sent again as it was, "stop" means no tool call, and a shell command carries no heredoc

Trial. When the owner rejects a tool call, or says no to one the harness held for approval, the session
does not send it again unchanged: it says what it will change and waits for a go on that. An owner message
mid-turn that says stop means no tool call at all, reads included, until the owner's next message. A
complaint is not a stop: a message that swears, mocks or asks why, and does not say stop, changes nothing
that is running. The session answers in one or two lines with the fact asked for, keeps the run going and
goes on with the work; only the word stop, or a plain order to end that thing, ends it. A run stopped by
mistake is said at once, with what it cost.
A shell command never carries a heredoc body: a file changes through the edit or write tool; a commit
message is written to a scratch file and committed with `git commit -F <path>`; a change in many places is
a script written to a file and run by its path, checked like an edit: its old text copied from a fresh
read, never typed from memory; the diff read back; the suite run before the commit. A call the harness held
is never moved into a script, `git apply` or any other route to get past the approval prompt: the prompt
goes, and the check with it.

## Why
A refusal is the human's only brake on an agent at work. Sent again, routed around or ignored, it
stops being one, and the human stops trusting the run. The other way round, a complaint read as an order
throws away work the human wanted.

## What happened
- 2026-12-08: a script editing a Makefile was held for approval twice and rejected. The agent sent
  it again unchanged, then ran the same edit as a script by path, which failed twice on old text
  typed from memory, and fired three edits while the human was saying stop ("NEVER WORK LIKE THAT
  EVER ... AGAIN").
- A survey of seven months of the owner's transcripts (2026-12-08): the human was asked on 0.1% of
  tool calls; a refused heredoc was sent again 9 times; the same edit run as a script by path was not
  held, the prompt seeing only the path.
- 2026-12-08, in a project that adopted the standard: a heredoc that deleted nothing was denied by
  the harness's own removal check, which could not be sure it read the command as the shell would;
  the same change made with the edit and write tools went through. Heredocs were a quarter of that
  session's shell calls and 71% of their characters. The human: "they are the cause of refused
  commands".
- 2026-12-22, counted because the human doubted the heredoc ban: since 2026-11-01 the harness's removal check had
  refused 26 of 41,080 heredocs, 19 of them deleting nothing, against 9 of 167,549 other shell commands. In the two
  weeks after the ban, 1 of 789. The ban stays.
- 2026-12-22: a review the human had approved was stopped after 79 seconds because they complained about its cost
  and asked why it ran again. The tokens of the stopped call were lost. The human: "I did not ask you to stop, finish, I
  just like to complain."

## How it is checked
Not by the kit: it is the agent's conduct, and the session transcript shows it. A guard in the
plan-progress mod that refuses a call sent again waits until this rule has run a month (2027-01-08).

## Feedback so far
New in 2.28.0; the heredoc clause in 2.30.0, from the report above, counted in 2.35.0;
the complaint in 2.36.0.
