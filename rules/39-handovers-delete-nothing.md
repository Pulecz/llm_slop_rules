# Rule 39: a command handed over deletes nothing at its destination

No `rsync` with a deleting flag (`--delete`, `--del`, any `--delete-` form) or
`--remove-source-files`, in any command, script, Makefile, doc or step handed to the human: one wrong
destination and it wipes everything there that the source lacks. Copy without deleting, and list
the stale files at the destination by name for the human to remove. A step that writes to a
destination checks its write permission first (`ssh <host> test -w <dir>`), or says how to stage
around it.

## Why
A deleting copy is safe only while its destination is exactly the one it was written for, and a
step handed to a human gets retargeted.

## What happened
- 2026-12-03: a release step copied a build folder to a server with the deleting flag. The target
  directory was root-owned, the owner pointed the step at another directory, and the flag removed
  everything there that the build folder lacked. The owner: "NEVER USE rsync --delete it's
  IDIOTIC".
- About 30 of the owner's repos carried the flag when it was counted that week.

## How it is checked
`docs-check` check 22 fails the flag in code, in fenced blocks and in commands, with `path:line`;
history files (the journal, POSTMORTEM, the changelog, handoffs) are exempt.

## Feedback so far
Helped in 1 project, hurt in 0, never applied in 10 (2026-12-08).
