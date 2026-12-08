# Rule 35: a run has a budget in time, disk and memory, and all three are measured

**Time.** A test suite's time is measured as a whole each time a part is added, and recorded.

**Disk.** A run that leaves files (container images, VM disks, build output, caches, downloads,
dumps) has its footprint measured before and after the change that adds it, with a tool that sees
all of it: `du -x -s -B1`, or `podman unshare du` for rootless containers, never a tool's own size
report alone. What a run replaces, it removes in the same change, and a check fails when the
leftovers grow. A leftover over `[leftovers] report_over` (default 1G) is reported with its path,
its size and the command to remove it.

**Memory.** A process that can grow with its input (a probe, a batch run, a suite, a build) runs
inside a cap from its first run: `systemd-run --user --scope --quiet -p MemoryMax=<cap> -p
MemorySwapMax=0 <cmd>`, the cap from `[memory] probe_cap` (2G) or `suite_cap` (8G). Peak RSS is
measured on a small input first and its growth explained. A run that ends silent is looked up in
the kernel log (`journalctl _TRANSPORT=kernel -g oom-kill:`) before it runs again; data too large
spills to a disk, never to a tmpfs.

## Why
A run that leaks is fixed only when its bytes are gone, and a probe without a cap can take the
whole machine, with the human's desktop in it.

## What happened
- 2026-11-11: a suite grew to 146 sleeps and 9 minutes a release.
- 2026-11-26: a container test runner left 83 replaced images, 115 GiB of the owner's NVMe over five
  weeks; the session read 85 GB from the tool's own report, which did not see the copies.
- 2026-12-05: an uncapped probe reached 32.5 GB on a 92 GB machine, was killed by the kernel, and
  was started again unread.

## How it is checked
`docs-check` notes low free space (`[disk_free] note_below`), /tmp in memory past `[tmpfs]
note_over`, and every out-of-memory kill of the machine in the last day.

## Feedback so far
Helped in 28 projects, hurt in 6, never applied in 15 (2026-12-08).
