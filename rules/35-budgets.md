# Rule 35: a run has a budget in time, disk and memory, and all three are measured

Memory: the owner starts the session inside one memory cap (`systemd-run --user --scope --quiet -p
MemoryMax=<session cap> -p MemorySwapMax=0 claude`); every command the session runs inherits it, so an
ad-hoc command needs no cap of its own and a runaway dies inside the session, never in the desktop. Without
that cap, a command that can grow with its input carries its own. A data run, a suite, a build, a benchmark
or a container states its own cap either way: `systemd-run --user --scope --quiet -p MemoryMax=<cap> -p
MemorySwapMax=0 <cmd>`, the cap from `[memory] probe_cap` (default 2G) or `suite_cap` (default 8G) in
standard.toml, never guessed (a scope of its own leaves the session's cap, so its own is the one that
holds); a data run measures peak RSS (`/usr/bin/time -f "peak RSS %M KB"`) on a small input before the full
one. Where there is no systemd (macOS, FreeBSD, Windows outside WSL) no cap can be set: a run measures and
states its peak instead (`/usr/bin/time -l` on macOS and FreeBSD). A kill at the cap fails the step, never a
retry; a run that ends silent is looked up in `journalctl _TRANSPORT=kernel --since <start> -g oom-kill:`
before it runs again, and an `oom-kill:` in the session's own scope stops the step and gets a POSTMORTEM
entry; data too large spills to a disk, never a tmpfs.
`docs-check` notes every kill of the last day in which the whole machine ran out of memory.

Time and disk: a test suite's time is measured as a whole each time a part is added, and recorded with its
disk footprint. A run that leaves files (container images, VM disks, build output, caches, downloads, dumps)
has its footprint measured with `du -x -s -B1` (`podman unshare du` for rootless containers, never a tool's
own size report alone) before and after the change that adds it; what a run replaces it removes in the same
change, and a check fails when the leftovers grow. A leak found is removed if this session made it. Else,
under `[leftovers] report_over` (standard.toml, default 1G) it is not mentioned; over it, the report names
its path and size, and unless a project rule clears it (a build directory with a budget) the owner gets the
command in chat that turn and an `H-n`. Free space below `[disk_free] note_below`, /tmp in memory past
`[tmpfs] note_over` (both noted by `docs-check`), this session's scratchpad over `[tmpfs] scratchpad_over`,
or "No space left on device" is said at once. A POSTMORTEM or journal line is never how the owner learns of
space a project holds, and the fix for a leak is not done while the leaked bytes remain. A flag copied from
elsewhere has its cost checked on this host and its reason in a comment beside it.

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

## How it is checked
`docs-check` notes low free space (`[disk_free] note_below`), /tmp in memory past `[tmpfs]
note_over`, and every out-of-memory kill of the machine in the last day.

## Feedback so far
Helped in 28 projects, hurt in 6, never applied in 15 (2026-12-08).
