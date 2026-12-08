# Rule 26: every plan step carries an estimate in minutes, and an overrun is said, never a stop

A plan of more than a few commits is written as `- [ ] step (~N min)` lines in the plan file,
ticked `- [x]` as each is done. Every few commits the agent prints `done N of M, now: <step> (~X
min, Y in)`. The estimate is the agent's own work; time waiting on the human is reported apart. A
step off by more than twice its estimate, either way, is one clause of that line: over, what grew
and the new estimate; under, the ratio, the rest re-estimated. The work goes on either way: the
human stops a plan, the agent never does.

The plan's approval covers its steps and no more. Questions are settled before approval; a step
that will yield more steps says how many and how long, and hands the list back for a yes. Mid-plan
only a serious question is asked, one without which a step cannot reach its outcome. Scope that
grows, a problem found or a choice left open goes into the end summary for the next plan, never
into this one, and nothing is asked at the plan's end.

## Why
Without estimates the human learns the size of the work only by asking, and a plan approved as
five steps can quietly become forty-five.

## What happened
- 2026-10-11: four "small tasks" ran two hours with no estimate or check-in ("small tasks means
  few minutes per task, not hours"); then the session read the complaint as a stop.
- 2026-10-15: over 558 estimated steps, the median step took 0.076 of its estimate.
- 2026-11-22: a research plan approved as 5 steps grew to 45 ("I approved much SMALLER PLAN").
- 2026-12-03: a 5-step plan asked three questions mid-run while an independent step waited.
- Calibration across 10,681 steps (2026-12-08): a step takes a median 0.14 of its estimate, a step
  dominated by host commands 0.26. `tools/research/plan_timing.py` measures your own transcripts.

## How it is checked
The plan-progress mod (`contrib/claude-code/plan-progress/`) draws `done N of M` from the plan
file, measures each step's work and wait, and tells the agent its ratio after each tick.

## Feedback so far
Helped in 33 projects, hurt in 14, never applied in 11 (2026-12-08).
