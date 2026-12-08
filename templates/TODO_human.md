# TODO_human - the owner's queue

The LLM's work lives in `TASKS.md`; this file is the owner's. It holds only what the LLM
cannot do: runs against real data or real devices, root and system actions, accounts and
network the LLM must not touch, and decisions waiting on the owner. The LLM adds items
as numbered steps and prints them in chat the moment it adds them; the owner deletes an
item once it is done. Results go to the journal or DESIGN, never back into this file;
`git log` is the history.

Item shape: id `H-n` | date added | what it unblocks (`T-nnn`, `Q-n`, `O-n`, `Sn`) | one
line of what and why | numbered steps, each with its command inline and how to do it (a line to
type or paste alone on its own line, nothing after its closing backtick; key names inline), only
what the owner's hands must do, never a pointer to RUN.md, literal values only (no variable
set in an earlier step or session), never a secret (a password is restated in chat, never
written here), an item to listen to or watch giving each candidate its own file and its own
play command (never one combined file with start times) | what to report back, only for what
the LLM cannot read itself. An approval
another session asks the owner for itself (a bench service's plan) is not an item.

## Run now
- **H-1** (YYYY-MM-DD, unblocks <T-nnn>) <what and why, one line>
  1. <step: the command inline, or the physical action, and how to do it>
  2. <step>
  Report back: <say done, plus anything odd; a number only when the LLM cannot read it>

## Parked
<Items the owner put off: moved here unchanged, steps and all; nothing waits on one, no
session chases it until the owner moves it back to Run now or Decide.>

## Decide
- **H-2** (YYYY-MM-DD, answers <Q-n>) <question, options, the LLM's recommendation>
