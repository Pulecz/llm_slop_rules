# Rule 26: every plan step carries an estimate in minutes, and an overrun is said, never a stop

A plan with more than a few commits is written as `- [ ] step (~N min)` lines in the plan file when it is
approved, the estimate on the step's first line and alone in its parentheses (a note goes after them; the
plan-progress mod reads it only there), ticked `- [x]` as steps are done, with `done N of M, now: <step>
(~X min, Y in)` in chat every few commits; the plan-progress mod draws its band from those lines, measures
each step's work and wait, and tells the session its ratio after the tick. A task the owner calls small
means minutes. Estimate the session's own work; owner wait is measured and reported apart, never folded
in. Calibration: the line of rule 26 in CLAUDE.md, refreshed at each release.
A step off by more than twice its estimate, either way, is one clause of the progress line (over: what grew
and the new estimate; under: the ratio, the rest re-estimated), never a separate message; keep working: the
owner stops a plan, the session never does, and a complaint about time is a demand for estimates and
reports. Approval covers the steps written: a step that yields more steps or a question sitting states
their count and time on its line, hands the list back when it runs, and none of them runs before the
owner's yes. Questions are settled before approval: every unclear point of every step is asked, and a yes
a step will need (a browser or device run, a system action, a release) is written into the plan. The start
of another agent session is asked before approval too (rule 45). A run that needs the PC free asks at its
start and is marked as one that will; the steps that do not depend on it go on while the question waits. A
step Claude Code can hold or refuse (an edit to its own mods, hooks or settings; a write outside the repo;
a history rewrite; a subagent) is named with what happens then; a hold never stops the plan, and the held
action goes to the end summary with its command. A choice that changes what a user sees, types or receives
(a message, a command, a default, an output) is asked before approval, with a recommendation; a rule the
owner states for the program is restated in plain words and confirmed before its edge cases are planned. A
choice made while building that keeps a step's stated outcome and that no user sees is the session's call,
logged with its reason, never asked. Mid-plan only a serious question is asked (a step cannot reach its
outcome; a change the owner could not see to a key, a default, a file the program writes or a documented
behaviour), said to be a planning miss: at once when its answer could change what the other steps build,
else after the steps that do not depend on it. Nothing is asked at the plan's end: grown scope, a problem
found or a choice left open is never added by the session; it goes into the end summary, and the next
session's planning asks it. No answer adds a step; the work it implies is a TASKS row for the next plan. A
defect a written step's own test finds is that step's work, not grown scope. A ruling on cost, size,
cadence or measurement says what to record, never when to stop: work the owner asked for is never pushed to
"a fresh session"; the measurement is the deltas around the work, "continue" means in this session, and a
worry about context cost is one line in the reply at most. The session-close block, and the report above
it, are not plan steps (the checklist covers the work, they tell it); no tool call follows them, so a plan
that carries the report anyway ticks it before the report is written. Tick with the Edit tool, never a
shell edit the harness's file tracking cannot see; the plan-approval call goes after a confirmed successful
plan write, never in the same parallel batch.

## Why
Without estimates the human learns the size of the work only by asking, and a plan approved as
five steps can quietly become forty-five.

## What happened
- 2026-10-11: four "small tasks" ran two hours with no estimate or check-in ("small tasks means
  few minutes per task, not hours"); then the session read the complaint as a stop.
- 2026-10-15: over 558 estimated steps, the median step took 0.076 of its estimate.
- 2026-11-22: a research plan approved as 5 steps grew to 45 ("I approved much SMALLER PLAN").
- 2026-12-03: a 5-step plan asked three questions mid-run while an independent step waited.
- 2026-12-08: a plan did not name its steps the harness would hold (edits to its own extensions, a
  history rewrite, a subagent); the human came back to a plan stopped short ("that decision should
  have come in the plan"). Edits to the harness's own extensions went unjudged by its auto mode in
  43% of cases, against 0.1% of other calls.
- 2026-12-09: choices users would see (a new behavior and its edge rules) were taken as the session's call, and
  the owner's rule was built on before it was restated.
- 2026-12-22: a plan listed an unattended session and a two-hour measurement among its steps; nobody could say at
  approval when they would start. Such a step was then marked as one that will ask (rule 45).
- 2026-12-22: a prompt in the middle of an approved plan waited over 8 hours, since nobody was there. The question
  about another session comes before approval now.
- 2026-12-25: everything a release needed had passed, and the session pulled a system image to type the guide on an empty
  system, which no step named and nobody had asked for. A mirror stalled, it built two images of its own, the second run
  hung: 50 minutes, and nothing found. This rule had forbidden it already, so it has a number now, two minutes.
- Calibration across 10,716 steps (2026-12-08): a step takes a median 0.14 of its estimate, a step
  dominated by host commands 0.26. `tools/research/plan_timing.py` measures your own transcripts.

## How it is checked
The plan-progress mod (`contrib/claude-code/plan-progress/`) draws `done N of M` from the plan
file, measures each step's work and wait, and tells the agent its ratio after each tick. It also says when a step passes
twice its estimate, when a command starts a container that no step names, and every ten minutes on a step without an
estimate.

## Feedback so far
Helped in 33 projects, hurt in 14, never applied in 11 (2026-12-08).
