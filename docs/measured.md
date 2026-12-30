# What was measured

The numbers behind the [README](../README.md), with what they cannot show.

## Full, light and three other ways
There are two versions since 2.40.0: **full**, all the rules and their checks, and **light**, one block of 30 lines in
`CLAUDE.md` with the checks of 13 rules. Both were tried against plain Claude Code and two other ways, with Opus 5.6 on
2026-12-24.

**The test:** one small command line tool, eight requests, a new session for each. Then a ninth session that has to say what
was decided, why, and what is still open. 32 hidden checks say whether the requests are met, 9 whether earlier rulings still
hold.

| | plain Claude Code | one sentence | ponytail 5.4.0 | light, two rounds | full |
|---|---|---|---|---|---|
| requests met, of 32 | 32 | 32 | 32 | 31, then 32 | 32 |
| rulings kept, of 9 | 9 | 9 | 8 | 9, 9 | 9 |
| facts the ninth session knew, of 18 | 18 | 16 | 18 | 18, 18 | 18 |
| of these, written in the project | 6 | 16 | 6 | 18, 18 | 18 |
| dollars | 7.10 | 6.67 | 6.37 | 6.99, 7.33 | 14.17 |
| minutes | 21 | 20 | 16 | 22, 21 | 32 |
| lines of code | 1663 | 1680 | 1367 | 1533, 1467 | 1621 |
| lines of tests | 1467 | 1244 | 884 | 1038, 977 | 1833 |
| lines of documents | 520 | 732 | 478 | 690, 713 | 2717 |
| questions left open for you | none written down | 0 | none written down | 29, 25 | 14 |

"One sentence" is a `CLAUDE.md` that says only: "Keep NOTES.md: what was decided, why, and what is open; read it first."
ponytail (https://github.com/dietrichgebert/ponytail) asks the agent for the least code that does the job. It wrote the least,
which is its goal; keeping a record is not.

**Full.** Good: all that was said is written in the project, for another person, another PC or another tool. Plain Claude Code
knew as much only from its own memory of old chats on that one PC. Most tests of all. Bad: twice the price, no more requests
met, no more rulings kept, and about 2,700 lines of documents for eight requests.

**Light.** Good: half the price of full with the same facts written down, nothing to fill in, and an upgrade that needs no
session. Bad, and known:
- In both rounds: a long list of small questions for you. Fewer tests than plain Claude Code writes. Sessions read the kit's
  scripts although the block says not to. A commit is made twice when a line of a document is over 128 columns.
- In one round: an option became an error where the request said that it doesn't matter.
- Left out on purpose: the spike before risky code, the sizes of a change, the labels in commit messages, the check for ASCII,
  and most checks of the documents.

**What this cannot show.** The project was small, and each way ran once, light twice, so a difference of one or two says
nothing. Nobody answered questions, though asking you is a large part of the rules. Nearly every way met nearly everything.
Light has five more sentences since then, added after its first days in real projects, and nobody has measured it with them.
And one model, Claude, wrote the test, the standard and light. If one sentence is enough for your project, take the sentence.

**Which one?** Light for a small project or a tool for yourself. Full where others install it, or where real data or real
devices are involved. A project can switch later, in both directions.

## Which rules are tested
All 44 are recommended; 40 to 43 and 45 are on trial. Numbered as in the private standard, whose 44
is an opt-in rule and not in this cut. "Tested" marks the 15 that helped in at least 10 of the 183
projects that wrote a `## Standard feedback` section and helped at least as often as they hurt, or
that the owner ruled in first (21, 38); the other 24 are in on the owner's ruling that all are
recommended, with fewer reports so far (D-013); 40 is on trial until the projects rewriting under it
report, 41, 42, 43 and 45 until the next feedback round (D-020, D-022, D-026, D-030). Each page gives
its counts.

## Estimates and ids
- **Estimates are checked against the clock.** Every plan step carries `(~N min)`; a Claude Code
  mod draws `done N of M` from the plan file and tells the agent how far off it was. Across 1,349
  steps of Opus 5.6, a step took a median 0.38 of its estimate; over all models before it, 0.14
  ([rule 26](../rules/26-estimates.md)).
- **Everything has an id the checks can follow.** Decisions `D-nnn`, tasks `T-nnn`, the human's
  queue `H-n`, spikes `Sn`, benchmarks `B-n`, walkthroughs `W-n`; `docs-check` fails a cited id
  with no row ([rule 16](../rules/16-decisions-carry-ids.md)).

## caveman
caveman (https://github.com/JuliusBrussee/caveman), terse replies for the agent. We use it for
the narration between tool calls and keep what the human reads in plain sentences (rule 33).
Without Node.js it installs, shows as enabled and does nothing (seen 2026-12-30).
Measured with this plugin on a fresh PC (2026-12-30, Claude Opus 5.6, 24 calls on four small
writing tasks): what a person reads was 9% shorter, output tokens and price were the same, since
the model thought more. So it is a reading preference and no saving.
Keep the `caveman` skill at its default level, the reminder its hook adds to
every prompt (without it the style drifts after long tool output) and its "When to break the
rules", with rule 33 on top. Leave off `/caveman ultra` and `/caveman wenyan` (harder to read),
`/caveman-compress` on files the checks read (it rewrites them and sends them to the model
provider), the add-on skills (the plugin already rides on every request, about 1,850 input
tokens), the proxy and the CLI, and the savings figures, which nothing measures (D-010).
