# RESEARCH: <tool>

Status: LIVING inventory (findings only; verdicts live in DESIGN.md section <parity>).
Last verified: YYYY-MM-DD. Changelog: YYYY-MM-DD written.
Source: `reference/<tool>/` = shallow clone of tag <vX.Y.Z> (commit <hash>). Every
`[path:line]` below was checked against that clone. License: <license> - behaviour and
ideas only, never code (license guard).
Upstream state: maintained by <who>, release cadence <...>, last release <date>.
Identity: <one sentence: what the tool is>.

## Epistemic tags
Every non-obvious claim carries one: **[Documented]** (official docs / read from source),
**[Community]** (forum consensus / community reverse engineering), **[Anecdotal]**,
**[Speculation]**.

## Verdict legend
Per finding: `<project>: HAVE / PARTIAL / MISSING / DIFFERENT (evidence)`; comparison
`BETTER / WORSE / SAME / UNMEASURED`; if UNMEASURED, a `MEASURE:` recipe (exact command,
data set, budget); `PROPOSED: ADD <milestone> | REJECT <why> | DEFER <until> | KEEP`.
The owner rules PROPOSED lines in DESIGN; this file is never edited to record a ruling.

---

## 1. <Area> (most important first)
- Finding with citation `[src/file.c:123-140]` and tag. What it does, exactly.
- ...
  <project>: HAVE/PARTIAL/MISSING (evidence). vs: BETTER/WORSE/SAME/UNMEASURED.
  MEASURE: <recipe if unmeasured>.
  PROPOSED: ADD <slice> | REJECT <why> | DEFER | KEEP.

## 2. <Area>
...

## N. <Project>-only (what we have that the tool lacks)
Honest list; a research doc that only finds gaps in one direction is suspect.

## Measured (numbers taken on the owner's real data, with date and environment)

## Verdict summary
| # | finding | <project> status | PROPOSED | DESIGN ruling (copied, read only) |
