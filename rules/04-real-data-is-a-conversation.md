# Rule 4: real-data and real-device work is a conversation, never a copy-paste list

When the data or the device is reachable from the session's machine, the session runs the commands itself,
dry-runs first where the tool allows, reads the logs, and asks the owner only for what needs hands: plug,
load, power cycle, judge a result, a root or account step. When it is not reachable, it writes a commented
script that can be rerun and logs to a report the session reads back. Tiny local smoke checks are fine; a
full-scale run on the owner's data is the owner's call. So is starting or stopping a long run on the
owner's hardware (a disk test, a benchmark, a build on a device), with auto mode on too: the yes to start
one is rule 45's, and an unclear answer stops nothing.
The owner's part is an `H-n` item in `TODO_human.md` (rule 21), written as numbered steps and printed in
chat the moment it is made; every later message on it says "step N of M" and lists what remains that the
owner can do now. A step that waits on a run of the session's (a test, a measurement, a build) is written
and printed only when that run has ended: an item that mixes the two is split at the run, and "(after test
1)" in a step is no gate. Each step:
- is printed in chat as `Step N of M`, the action first, the literal text to type or paste alone in its
  fenced block, then `you should see:` and what shows; a step that needs an earlier one's result says which;
- holds only what the owner's hands must do, never a pointer into a file, RUN.md or another document; building,
  reading results, running summaries and comparing numbers stay with the session wherever it may read the
  data, so "report back" shrinks to "say done, plus anything odd"; a check asks for normal use only, never
  typing by rules or counting;
- carries literal values, never a shell variable, alias or function from an earlier step or session, and
  restates a value the owner already gave; a secret is said in chat only, never written to a tracked file;
- carries the real value: a command with a made-up one gets run as it stands. An example is a sentence or shown
  output, never in a fenced block; where only the owner knows the value, the step asks for it first, and the
  command is written with the answer in it;
- names a window or terminal by what runs in it ("the terminal running the tool"), never by a label the
  owner must track ("window A"), and carries no rehearsal's script and no canned prompt to type;
- puts each command in its own fenced block (one block, one `Enter`), a long one split between its
  arguments with ` \` continuation lines, never a heredoc (the session writes the file, the step copies it
  into place); no "Then `Enter`" line, no note on an obvious prompt (a sudo or ssh password, pacman's `y`),
  a prompt that is not obvious said;
- names a step that suspends, reboots, unplugs or installs as such, agreed on its own, never as a tick in
  a longer list;
- gives a short value the owner types on a line of its own, nothing after its closing backtick; key names
  and names shown on screen stay inline (`docs-check` fails a typed line followed by anything, check 19).

An item to listen to or watch gives each candidate its own file and its own play command, never one
combined file with start times. `docs-check` notes an `H-n` that names RUN.md or uses a variable no step of
its item sets, and a RUN.md with more than five lines in fences unless its spike's RESULTS.md holds a verdict
(check 12).

## Why
A list of forty commands to copy is work moved onto the human, and every copy is a chance to
break something. A conversation lets the agent see the output and fix the next step.

## What happened
- 2026-08-07: tests ran against the live database; a missed patch was destructive, not loud.
- 2026-08-18: 5,407 transcript files lost in a data-directory move.
- 2026-10-10: a scanner spike failed twice as a script; run as a conversation it passed in 20
  minutes.
- 2026-10-13: a variable set in a step two days earlier was empty in a new terminal; a copy went
  to the wrong account, and the owner concluded a password was forgotten.
- 2026-10-29 and 2026-11-30: a comma after a typed value was copied with it, twice.
- 2026-12-09: an adopter's owner asked for one format for every step they run: `Step N of M`, the action first,
  the text alone in its fence, `you should see:`, the earlier step named, never a pointer into a file.
- 2026-12-08: two root commands were handed over as heredocs, and the human's terminal filled with `heredoc>`
  prompts in the middle of a firewall test.
- 2026-12-17: a walkthrough called its terminal windows "A" to "E"; the human had to ask which was which.
- 2026-12-19: steps were printed while the agent's own disk test was running. The human trimmed the disk before the
  first test, so the speed before the trim was never measured, and later deleted the test file under a running
  test. The agent then stopped its own run on an unclear "yes" ("why do you stop it?").
- 2026-12-24: three commands were handed over with made-up values, as an example. The human ran them as they stood ("I have
  no idea what I did"), and the made-up entries stood in the archive.

## How it is checked
`docs-check` check 12 notes an `H-n` that points to a RUN.md or uses a variable no step of it
sets; check 19 notes a typed value with text after its closing backtick.

## Feedback so far
Helped in 66 projects, hurt in 23, never applied in 28 (2026-12-08).
