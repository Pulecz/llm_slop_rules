# Rule 2: no feature without a DESIGN section, no risky code without a spike that passed

A feature (tier 2, rule 15) starts with its section in `DESIGN.md`.

Risky work (tier 3: a new subsystem, a path through real data, a claim about speed or hardware, anything
the risk register names) starts with a spike, a throwaway prototype run against the real thing, whose
verdict is PASS; no tier 3 code without one. "Tests pass" is not done; "the real device or the real data
changed state as designed" is done. The risk register in `DESIGN.md` names each risk, its spike (`S1`,
`S2`, ...) and what it blocks, a milestone id or `-`. `spikes/README.md` lists the spikes; a spike that ran
has `RUN.md` (what was run) and `RESULTS.md`, which opens with its verdict (`docs-check` fails one
without).

## Why
An agent's definition of done is the test suite it wrote. A suite can pass for weeks while the
thing it stands for has never worked once.

## What happened
- 2026-09-03: a project closed every sprint on "tests pass"; no real device had changed state.
- 2026-09-22: a game prototype was built to full breadth before anyone played one whole run of
  its core loop.
- 2026-10-06, across the adopters: 131 spikes named, 76 never run, 25 run without a verdict.

## How it is checked
`docs-check` checks 6 and 7: every spike in the risk register is in `spikes/README.md`, a started
spike has `RUN.md`, and a spike that ran has a filled verdict.

## Feedback so far
Helped in 17 projects, hurt in 3, never applied in 20 (2026-12-08).
