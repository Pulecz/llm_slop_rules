# Rule 35: a run has a budget in time, disk and memory, and all three are measured

Memory: a session can run inside a cap that every command it starts inherits, so that a runaway dies in the
session, never in the desktop. That cap is the owner's choice: `make memory-cap` prints one worked out for
the PC and writes nothing. With it an ad-hoc command needs no cap of its own; without it, a command that
can grow with its input carries one. A batch run states its own cap either way: a data run, a suite, a
build, a benchmark, a container, and also a test repeated in a loop, several runs at once or faults
planted in parallel, however small the test. `systemd-run --user --scope --quiet --slice-inherit -p
MemoryMax=<cap> -p MemorySwapMax=0 <cmd>`, the cap from `[memory] probe_cap` (default 2G) or `suite_cap`
(default 8G, a quarter of the RAM where that is less) in standard.toml, never guessed (a scope of its own
leaves the session's cap, so its own is the one that holds). An argument with a `$` in it needs
`--expand-environment=no` as well: systemd-run fills it in by itself. One copy is measured first
(`/usr/bin/time -f "peak RSS %M KB"`, a data run on a small input), then two at once; all copies together
fit into MemAvailable with swap counted as nothing, and none is added while `/proc/pressure/memory` shows
`full` above a few percent. Output goes to a disk, never to a tmpfs. Where there is no systemd (macOS,
FreeBSD, Windows outside WSL) no cap can be set: a run measures and states its peak instead
(`/usr/bin/time -l` on macOS and FreeBSD). A kill at the cap fails the step, never a retry; a run that
ends silent is looked up in `journalctl _TRANSPORT=kernel --since <start> -g oom-kill:` before it runs
again, and an `oom-kill:` in the session's own scope stops the step and gets a POSTMORTEM entry; data too
large spills to a disk, never a tmpfs. `docs-check` notes every kill of the last day in which the whole
machine ran out of memory.

Time and disk: a test suite's time is measured as a whole each time a part is added, and recorded with its
disk footprint. A command that can wait for a mirror or a download has a time limit near what it should
take. A run that leaves files (container images, VM disks, build output, caches, downloads, dumps) has its
footprint measured with `du -x -s -B1` (`podman unshare du` for rootless containers, never a tool's own size
report alone) before and after the change that adds it; what a run replaces it removes in the same change,
and a check fails when the leftovers grow. A leak found is removed if this session made it. Else, under
`[leftovers] report_over` (standard.toml, default 1G) it is not mentioned; over it (`docs-check` adds up all
scratchpads idle for a day), the report names its path and size, and unless a project rule clears it (a
build directory with a budget) the owner gets the command in chat that turn and an `H-n`. Free space below
`[disk_free] note_below`, /tmp in memory past `[tmpfs] note_over` (both noted by `docs-check`), this
session's scratchpad over `[tmpfs] scratchpad_over`, or "No space left on device" is said at once. A
POSTMORTEM or journal line is never how the owner learns of space a project holds, and the fix for a leak is
not done while the leaked bytes remain. A flag copied from elsewhere has its cost checked on this host and
its reason in a comment beside it.

## Why
A run that leaks is fixed only when its bytes are gone, and a probe without a cap can take the
whole machine, with the human's desktop in it.

## What happened
- 2026-11-11: a suite grew to 146 sleeps and 9 minutes a release.
- 2026-11-26: a container test runner left 83 replaced images, 115 GiB of the owner's NVMe over five
  weeks; the session read 85 GB from the tool's own report, which did not see the copies.
- 2026-12-05: an uncapped probe reached 32.5 GB on a 92 GB machine, was killed by the kernel, and
  was started again unread.
- 2026-12-15: a wrapper capping every shell call was measured (about 3 ms a call; a scope started
  from inside leaves it), and the human asked whether the memory rules had grown "a bit crazily
  pedantic". One cap around the whole session replaced it and the per-probe measuring step.
- 2026-12-16: the kit's suite was measured on five systems, and on those without systemd no memory cap can be set;
  a run there measures its peak and states it.
- 2026-12-23: an agent ran one small test 60 times, 12 at once, in a session without a cap. The machine stood still for
  seven minutes and two other projects' builds broke. The rule said "a suite", and a small test did not feel like one.
- 2026-12-23: on the same machine 34 GB of memory lay in `/tmp`, much of it left by sessions that had ended. No process
  monitor shows that, and the check compared it with the size of `/tmp`, itself half the memory.
- 2026-12-24: the human ruled that a cap stays optional and is worked out for each machine.
- 2026-12-25: a download from a mirror that had stalled ran with a limit of ten minutes, and nobody looked until it ended.

## How it is checked
`docs-check` notes low free space (`[disk_free] note_below`), /tmp in memory past `[tmpfs]
note_over` (a percent of the machine's memory), scratchpads idle for a day past `[leftovers] report_over`, and every
out-of-memory kill of the machine in the last day, with what /tmp holds then. `make memory-cap` prints a cap.

## Feedback so far
Helped in 28 projects, hurt in 6, never applied in 15 (2026-12-08).
