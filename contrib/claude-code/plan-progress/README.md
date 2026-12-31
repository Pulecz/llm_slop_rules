# plan-progress

A Claude Code mod (plugin of function hooks) that draws a band above the prompt with the progress of the session's plan:

```
plan 3/7 [filled and empty cells] now: 4. copy to contrib (~20 min, 7 in) [plan.md]   [ Hide ]
plan 5/8 [filled and empty cells] 1 waiting: 4. copy to contrib | now: 7. the docs (~10 min, 2 in) [plan.md]   [ Hide ]
```

and an entry under the prompt, with a plan and without one:

```
plan 3/7 | 235k, 37% until auto-compact | 5h 12% | 7d 30%
```

That is: how many tokens the conversation holds, which Claude Code reads again with every call; how far it is from the point
where Claude Code compacts it; and how much of the five hours' and the week's limit is used. `/plan-progress numbers` turns
the numbers off and on, for new sessions too.

Source: the `- [ ] step (~N min)` / `- [x] step` lines of the plan file (llm_slop_rules rules 18 and 26; the session
ticks them as steps are done). "now" is the first open step after the last ticked one, or the first open one when none is left
after it; a step marked `- [>]` wins over both, for work out of order. Open steps the work went past are counted as waiting
and the first of them is named (0.11.0). The tail shows the current step's estimate and the minutes since the last tick
(0.5.0); a step without `(~N min)` is named in the system-prompt line so the session adds one. Which plan file: the one the
plan-mode exit notice names, remembered per project root in the plugin store together with the session id, so a resumed or
compacted session finds it again and a `/clear` or a new session in the same directory starts blank (0.4.0; 0.3.x keyed by
root alone and showed the previous session's plan); the band ends with the file's name. No plan exit in this session yet, or
no checklist: no band. After a `git commit` through Bash whose plan count has not moved since the previous commit, the tool
result carries one context line the model reads and the owner never sees: "plan-progress: plan 0/5 in <file> has not moved
since the previous commit; tick `- [x]` ...". A session that ticks after each commit never sees it. (0.2.x guessed the newest
file under `~/.claude/plans`, which with several sessions open was another project's plan.) `/plan-progress` hides or shows the
band and prints the line. While a checklist is known, one session-scoped line in the system prompt names the mod and the file,
so the session knows to tick the boxes there.

Each tick closes a step (0.6.0): its work is the time since the tick before it minus the owner's wait, which is the time
between a turn's end and the next prompt plus every question and plan-approval dialog; Bash time counts as host time. The
model reads one line after the tick ("that step took 1.2 min of work against ~15 (0.08x) and 2.0 min waiting on the owner;
this plan so far 0.07x"), and one record (model, estimate, work, wait, host, time; no step text) goes to the plugin store,
which llm_slop_rules's `tools/research/plan_timing.py --from-mod` reads. The band re-reads the file at session start,
at the plan-mode exit notice, after every `Edit`, `Write` or `Bash` tool call, at the end of a turn and on either command;
nothing else refreshes it, so a tick made by any other means shows at the next tool call (0.3.1: five repos saw a band stuck
at its start count for a whole turn after `sed -i` ticks).

0.7.0. A step's estimate is the first `(~N min` anywhere in its item: the checkbox line, the lines wrapped under it and its
sub-bullets (up to a blank line or the next checkbox), with any note after the minutes (`(~5 min, grown scope)` reads as 5;
0.6.0 read only `(~N min)` on the checkbox line, and three plans of 2026-10-20 got "no estimate on it"). The plan-approval
notice restarts the current step's clock, so the drafting before it and the dialog are not step 1's work (0.6.0 charged them:
an adopter measured 3.5 min against 0.8 by its own stamps). Until the first tick, the system-prompt line adds the plan's
estimates against the fleet median the standard's `templates/CLAUDE.md` carries, measured over the owner's plans by
`tools/research/plan_timing.py` and rerun at each release ("Estimates total 80 min over 4 of 4 steps; the measured fleet
median (0.14 of an estimate) puts the work at about 11 min"). At session start the mod reads the root `CLAUDE.md` stamp and
the standard's `VERSION`; a repo stamped older gets its own system-prompt line, plan or not, saying the current README rules
apply (a session in a repo stamped 1.0.0 had planned under the old rules). The standard's checkout is the `standardDir`
option, by default `llm_slop_rules` beside the project root. Tick each step before the next step's commit: the time
goes to the step whose tick moves, so a late tick inflates it.

0.8.0. An unearned tick is refused before it runs: an `Edit` or `Write` of the plan file that ticks two or more steps at once,
that follows the previous tick with no other tool call between, or that comes under a minute into the step's work. The refusal
quotes the step's `done when` (or the whole step) and says how to tick. A step done already, its work gone in with another,
gets `(early: <why>)` on its ticked line, which passes. The handoff asked to refuse "a second tick in one turn"; an unattended
plan runs in one turn, so the call count stands for it. A tick by `sed -i` through Bash is seen only after it ran and is never
refused: tick with Edit (rule 26).

0.13.5. The programs of the standard lie below the folder that was asked about, so everything in it is asked: the first file
or folder that somebody else can write to is named, and the standard is not used until it is shut. What git keeps under
`objects` is left out. On macOS an access list that lets somebody in is seen too.

0.13.4. The question whose a folder beside the project is goes by the real path, as in the standard's other three places. A
group of your own name counts as somebody else when somebody else is in it, and so does an access list that lets others write.

0.13.3. Two gaps in 0.13.2, found by the next review. A plan written over a link with another name had no guard; before each
`Write` and `Edit` `test -ef` is asked now, whatever the name is. A folder beside the project is taken for the standard only
when nobody else can write to it, a group included, or put another in its place from a folder above.

0.13.2. Three gaps in 0.13.1, found by the next review. A `Read` counts by what came back: Claude Code gives the first page of a
long file, and the rest counted as read. Pages read one after the other count together, and a session with a part missing is
told where to go on. A plan whose path was written in another way (over a link, with `..`) had no guard; `test -ef` is asked
now. A folder beside the project that is a link, or that everybody can write to, is not taken for the standard.

0.13.1. What somebody else writes into the plan is safe in every way the review of 0.13.0 found. After an `Edit` or a `Write`
the mod remembers what the session wrote, not what the disk holds then: an owner's line counted as read after the next tick,
and a later `Write` went over it. Only a `Read` of the whole file clears such a line; until then a `Write` is refused, in the
mod's own words. The second try compares the disk with that text before the mod's `Read` and behind it. A shell command that
only reads the plan (`cat`, `grep`, `sed -n`, and `>` into another file) is no change of the session's. Against it: a
`Write` that would have gone through costs one `Read` now and then. Only the plan's own path is written a second time, not
another file of that name, and a folder beside the project is taken for the standard only when it belongs to the user.

0.13.0. A plan is written the first time, and an old one is not shown for approval. A session that changes its plan with a
shell command makes Claude Code refuse the next `Write` of it about every second time ("File has been modified since read").
Counted on one PC, that was 81 plans, and 20 times the approval was asked for in the same message, so the owner read the old
plan. Now the mod reads the file itself and sends the same `Write` again (spike S4). It does so only when nobody but the
session has changed the plan since the session last read or wrote it: what somebody else put there is for the session to read
first. `ExitPlanMode` is refused, with the way out in the text, after a write of the plan that failed, when all of its steps
are done, and once when the plan is what it was before planning began or what the owner said no to. The numbers come from
Claude Code: what it does not say is left out, and with auto-compact off the entry reads `235k of 1M`. The point where it
compacts is asked for at the first call and after each turn, since Claude Code works it out from the whole conversation.

0.12.0. Three lines for rule 26's two minutes, each after a Bash call, for the model alone: work past twice the step's estimate
(once a step: name what the plan does not ask for, and drop it); a command that starts a container or a VM, or fetches an
image for one, while no step of the plan speaks of any (once a step); and ten minutes on a step without an estimate, again
every ten. None stops a command. A build file that starts a container inside is not seen. A session had made up a check in a
fresh system, repaired it when it hung, and spent 50 minutes on a step with no estimate. The letter that reported it wanted the
last line at every call: that is a few hundred tokens a call for as long as the step lasts. The mod's git calls also fetch
nothing that a partial clone lacks and answer for this repo alone, whatever git's own variables name (auditer's review).

0.11.0. "now" was the first open step of the file, whatever was ticked after it: a refused step that stayed open was shown for
90 minutes while seven later ones were done, and each of them was charged all the time since it came up, 190.9 minutes
recorded for 80 of work. The clock now starts again at each tick, so the records add up to the time that passed; they carry
`form: 2`, and `plan_timing.py --from-mod` leaves the older ones out (the fleet median is not made from these records but from
the transcripts, tick to tick). The mod no longer speaks of a waiting `standard_handoff.md`, which the repo's own `CLAUDE.md`
does, and asks git for the last commit only: `git status` starts filters a repo's settings name.

0.10.0. The mod's own git calls all switch off the programs a repo's settings can name.

0.9.0. A session in a repo with the standard that runs without a memory cap is told so in one line (rule 35); a session in a
cap, or on a system without cgroups, reads nothing.

`/plan-checkpoint` writes a `## Checkpoint (<date>)` block under the plan's title: done N of M, the current step, the last
commit, the steps done. It is what a session needs after a compaction, so the re-read is the plan file (about a hundred lines)
and not DESIGN and the journal. `/plan-checkpoint compact` writes the block and then compacts the conversation with
instructions to keep the block and drop tool outputs. The compact form costs one request over the whole conversation; run it
after a step is done, never mid-step. Neither form runs by itself. (The name is not `/checkpoint`: that is a built-in alias of
`/rewind`.)

Load for one session:

```
claude --plugin-dir /path/to/llm_slop_rules/contrib/claude-code/plan-progress
```

Every session: add that path to `CLAUDE_CODE_PLUGIN_DIRS` in the `env` block of `~/.claude/settings.json`. Checks: `claude
plugin validate .` and `claude plugin test .` in this folder. Licence: GPL-3.0-or-later (`LICENSE` at the repository root).
