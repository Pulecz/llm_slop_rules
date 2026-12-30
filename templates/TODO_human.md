# TODO_human - the owner's queue

The LLM's work lives in `TASKS.md`; this file is the owner's. It holds only what the LLM
cannot do: runs against real data or real devices, root and system actions, accounts and
network the LLM must not touch, and decisions waiting on the owner. The LLM adds items
as numbered steps and prints them in chat the moment it adds them. The LLM also deletes a
done item, as soon as the owner reports it, in the commit that writes its result into the
journal or DESIGN (rule 21); the owner never has to delete one. Results never go back into
this file; `git log` is the history.

Item shape: `- **H-n** (date added, unblocks T-nnn) what and why in one line`, what it unblocks
being a `T-nnn`, `Q-n`, `O-n` or `Sn`; below it numbered steps, each printed in chat as `Step N
of M`: the action first, the literal text to type or paste alone in its fenced block (a short
value alone on its line, nothing after its closing backtick; key names inline), then `you should
see:` and what shows, an earlier step it needs named; only what the owner's hands must do, never
a pointer into a file or RUN.md, literal values only (no variable set in an earlier step or
session), never a secret (a password is restated in chat, never written here), an item to listen
to or watch giving each candidate its own file and its own play command (never one combined file
with start times) | what to report back, only for what the LLM cannot read itself. An approval
another session asks the owner for itself (a bench service's plan) is not an item.

## Run now
- **H-1** (YYYY-MM-DD, unblocks <T-nnn>) <what and why, one line>
  1. <step 1 of M: the action first; the text to type alone in a fenced block; you should see: what shows>
  2. <step 2 of M, naming the earlier step it needs>
  Report back: <say done, plus anything odd; a number only when the LLM cannot read it>

## Parked
<Items the owner put off: moved here unchanged, steps and all; nothing waits on one, no
session chases it until the owner moves it back to Run now or Decide.>

## Decide
- **H-2** (YYYY-MM-DD, answers <Q-n>) <question, options, the LLM's recommendation>
