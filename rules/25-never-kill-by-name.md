# Rule 25: never kill a process by name or pattern

No `pkill`, `killall`, `kill $(pgrep ...)`, `kill $(pidof ...)` or `pgrep | xargs kill`, in a command or a
script. Kill only a pid recorded when the process was started (`cmd & P=$!; kill $P`, `Popen.pid`), its
process group when it was started with `setsid`, or a process whose ownership a sweep proved (a private
runtime directory in `/proc/<pid>/environ`). A command line that matches is not proof. `docs-check` fails
on these forms in code (check 11).

## Why
The agent's processes share names with the human's: the terminal, the editor, the agent itself.

## What happened
- 2026-10-08: a session ran `pkill -u $(id -u) -x foot` to close one test terminal and closed
  every terminal of the owner, and the session with them.

## How it is checked
`docs-check` check 11 fails on these forms in code.

## Feedback so far
Helped in 15 projects, hurt in 3, never applied in 7 (2026-12-08).
