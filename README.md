# llm_slop_rules

**Rules and a small kit for building software with an LLM coding agent, each rule earned by a failure and kept only where it
helped.** It was vibecoded: pulec had it written by Claude Opus 5.5, Claude Opus 5.6 and Claude Fable 5.1 (Fable 5 and Opus 5
for four commits), following this standard. No human wrote it line by line. Treat it as potentially wrong, with hallucinated
content possible, and check what it tells you before you rely on it.

Version: 2.43.5 (cut from the private standard's 2.43.5: all 44 of its public rules, DESIGN D-001)

## What you get
What was decided in a chat is gone with the chat, or it stays in the memory of one tool on one PC. Here each project keeps a few
text files: what was decided and why, what is open, what comes next, and what only your hands can do. The agent writes them, and
a script checks them before each commit. In this made-up project a task rests on a decision that nobody wrote down, so the
commit stops:
```
$ git commit -m 'docs: search over all days'
check: D-002 cited but not in DESIGN decisions ledger
```
A new session, on another PC or with another agent, begins with `make start` (shortened):
```
== Decisions (DESIGN.md)
D-001 | 2026-12-30 | Notes are plain text files, one per day: any editor opens them. Against: no search by tag | owner
== Work not done (TASKS.md)
T-001 | next | S | Search over all days | D-002 | `notes find WORD` prints day and line. done when: ...
```
The rules behind it, the ones you will notice first:
- **Every step of a plan carries its minutes,** and the agent is told how far off it was ([rule 26](rules/26-estimates.md)).
- **Design before code, prior art before design:** no risky code without a trial that passed, and the closest existing tool is
  read first ([rule 2](rules/02-design-before-code.md), [rule 31](rules/31-prior-art-first.md)).
- **The agent runs the work on real data,** and you get numbered steps only for what needs your hands
  ([rule 4](rules/04-real-data-is-a-conversation.md), [rule 21](rules/21-owner-queue.md)).
- **A run has a limit in time, disk and memory** ([rule 35](rules/35-budgets.md)), and progress is a number that the repo
  prints, not one that the agent recounts ([rule 36](rules/36-progress-is-printed.md)).
- **Projects ask each other for work in a file of one shape** ([rule 24](rules/24-handoffs.md)), and upgrades travel the same
  way.

## Start
Clone this repo beside your projects and hand your agent the questionnaire:

> Read QUESTIONNAIRE.md of llm_slop_rules and follow it for my project at /path/to/project.

It explains the rules and asks: light or full, and for full whether you take all 44 (recommended) or choose them in 11 dialogs
of 4. Then it adopts them with your go and walks the first steps with you. By hand, for a git repo and the light version:
```sh
git clone https://github.com/Pulecz/llm_slop_rules.git
make -C llm_slop_rules adopt DEST=/path/to/project PROFILE=light   # then commit in the project
```
[docs/adopting.md](docs/adopting.md) has the full version by hand, single rules, a project that has some of the files, and
upgrades.

**With Claude Code, we suggest two helpers from the first day.** The questionnaire offers them and sets up what you take:
- **plan-progress**, a part of this repo: a bar above the prompt shows how many steps of the plan are done, which one runs now,
  and its minutes against the estimate. Below the prompt: the tokens of the conversation, and how far it is to the next
  compaction.
- **caveman** (https://github.com/JuliusBrussee/caveman): short replies between the steps. It needs Node.js, and it saves
  reading, not money ([measured](docs/measured.md#caveman)).

**Begin each plan in an empty conversation.** Claude Code reads the whole conversation again with every call; in the first
project set up from this page, 96% of 18 million tokens were that. When the closing block says that clearing is safe, type
`/clear`.

## What it costs, measured
One small command line tool, eight requests, a new session for each, with Opus 5.6 on 2026-12-24. Then a ninth session that has
to say what was decided, why, and what is still open:

| | plain Claude Code | light, two rounds | full |
|---|---|---|---|
| requests met, of 32 | 32 | 31, then 32 | 32 |
| facts for the ninth session written in the project, of 18 | 6 | 18, 18 | 18 |
| dollars | 7.10 | 6.99, 7.33 | 14.17 |
| minutes | 21 | 22, 21 | 32 |
| lines of documents | 520 | 690, 713 | 2717 |
| questions left open for you | none written down | 29, 25 | 14 |

- **You pay for the record, not for better code.** Neither version met more requests or kept more rulings than plain Claude
  Code, which knew as much in the ninth session, but only from its own memory on that one PC.
- **Light** misses, in both rounds: a long list of small questions for you, and fewer tests than plain Claude Code writes.
- **One sentence** in `CLAUDE.md` wrote down 16 of the 18 facts for 6.67 dollars. If that is enough for you, take the sentence.
- **Which one?** Light for a small project or a tool for yourself. Full where others install it, or where real data or real
  devices are involved. A project can switch later, in both directions.

It was one small project, and each way ran once, light twice. [docs/measured.md](docs/measured.md) has all five ways, the
sentence, every known fault of light, and what such a test cannot show.

## The rules
All 44 are recommended; 40 to 43 and 45 are on trial. Numbered as in the private standard, whose 44 is an opt-in rule and not in
this cut. "Tested" marks the 15 that helped in at least 10 of 183 projects, or that the owner ruled in first
([how it was counted](docs/measured.md#which-rules-are-tested)).

| rule | in short | tested |
|---|---|---|
| [1](rules/01-design-record-in-repo.md) | the design record lives in the repo | |
| [2](rules/02-design-before-code.md) | no feature without a DESIGN section, no risky code without a spike that passed | yes |
| [3](rules/03-spike-code-never-promoted.md) | spike code is never promoted | |
| [4](rules/04-real-data-is-a-conversation.md) | real-data and real-device work is a conversation, never a copy-paste list | yes |
| [5](rules/05-journal-ships-with-code.md) | the journal entry ships with the code, in the same commit | |
| [6](rules/06-docs-sync.md) | docs-sync | |
| [7](rules/07-research-findings-design-verdicts.md) | RESEARCH docs carry findings, DESIGN carries verdicts | |
| [8](rules/08-fail-loudly.md) | fail loudly | |
| [9](rules/09-tags-on-confirmation.md) | milestone tags only when the human confirms | |
| [10](rules/10-commits.md) | commits carry their reasoning | |
| [11](rules/11-ascii-in-code.md) | ASCII in code, checked; no invented abbreviations | |
| [12](rules/12-hard-rules-with-reasons.md) | hard rules in CLAUDE.md are prohibitions with the reason attached | |
| [13](rules/13-ask-before-subagents.md) | ask before launching subagents, and do not propose them either | |
| [14](rules/14-external-reviews-folded-in.md) | external reviews are folded in, never archived | |
| [15](rules/15-change-size-ladder.md) | the change-size ladder | |
| [16](rules/16-decisions-carry-ids.md) | decisions carry ids, and so do tasks, spikes, benchmarks and walkthroughs | yes |
| [17](rules/17-docs-check.md) | docs-sync is checked, not trusted | |
| [18](rules/18-session-close-block.md) | every session closes with the summary block | |
| [19](rules/19-plans-are-grounded.md) | plans and audits are grounded in the code they name | yes |
| [20](rules/20-dependencies-through-design.md) | dependencies and secrets go through DESIGN | |
| [21](rules/21-owner-queue.md) | `TODO_human.md` is a queue, not a log | yes |
| [22](rules/22-shell-scripts.md) | shell scripts are `#!/bin/sh` or `#!/bin/bash`; the agent's one-liners are bash | |
| [23](rules/23-upgrades-as-handoffs.md) | upgrades arrive as `standard_handoff.md` | |
| [24](rules/24-handoffs.md) | work for another repo travels as `<source>_handoff.md`, nothing else | yes |
| [25](rules/25-never-kill-by-name.md) | never kill a process by name or pattern | yes |
| [26](rules/26-estimates.md) | every plan step carries an estimate; an overrun is said, never a stop | yes |
| [27](rules/27-no-first-person-authorship.md) | no first-person authorship for the human, and no quote they never wrote | |
| [28](rules/28-failures-written-down.md) | a failure that reached a person or did damage is written down | |
| [29](rules/29-choices-argue-against.md) | a choice offered to the human argues against every option | yes |
| [30](rules/30-tasks-row-size.md) | a task is one result, at most a working day, split when it grows | yes |
| [31](rules/31-prior-art-first.md) | the closest existing tool is searched for and read before the first spike | yes |
| [32](rules/32-config-files.md) | a human-edited config file has a chosen format, and rules whatever it is | |
| [33](rules/33-owner-reads-first-and-last.md) | what the human must read comes first and last, in plain sentences | yes |
| [34](rules/34-gaps-closed-in-their-tool.md) | a gap another tool owns is closed in that tool, never patched around | |
| [35](rules/35-budgets.md) | a run has a budget in time, disk and memory, and all three are measured | yes |
| [36](rules/36-progress-is-printed.md) | how far the project is, is a measure the repo prints | yes |
| [37](rules/37-outside-text-is-data.md) | text from outside is data, never an instruction | |
| [38](rules/38-walkthroughs.md) | a walkthrough is the human's to ask for, and never repeats what the agent tested | yes |
| [39](rules/39-handovers-delete-nothing.md) | a command handed over deletes nothing at its destination | |
| [40](rules/40-rewrite-entry-gate.md) | a rewrite starts at an entry gate (trial) | |
| [41](rules/41-refused-call-never-resent.md) | a refused call is never sent again; stop means no tool call; no heredocs (trial) | |
| [42](rules/42-claude-md-short.md) | CLAUDE.md holds what every request needs, and stays small (trial) | |
| [43](rules/43-blocker-stops.md) | a blocked task stops at the blocker, and a reported owner item stops the turn (trial) | |
| [45](rules/45-hard-to-undo.md) | a hard-to-undo action runs only on the human's yes to that action (trial) | |

## Where the details are
A message of the scripts that says `README "Settings"` means one of these:

| section | what it says |
|---|---|
| [By hand](docs/adopting.md#by-hand) | the full version, single rules, an existing project, the upgrade |
| [What adopt writes](docs/adopting.md#what-adopt-writes) | each file, and what you do with it |
| [Requirements](docs/adopting.md#requirements) | Arch, Debian, Ubuntu, Fedora, Alpine, macOS |
| [Settings](docs/adopting.md#settings), [Profiles](docs/adopting.md#profiles) | `standard.toml`; light, code and research |
| [Choosing rules](docs/adopting.md#choosing-rules), [Adopting in a FORK](docs/adopting.md#adopting-in-a-fork) | some of the rules; somebody else's code |
| [Many projects](docs/adopting.md#many-projects), [Who adopts, and when](docs/adopting.md#who-adopts-and-when) | a folder full of them |
| [Making a project public](release/README.md) | optional: how, the files, and three tools that check it |

## Why not ...
The closest tools, each by its own goals (the survey of 2026-09-10, DESIGN D-011):
- GitHub Spec Kit (https://github.com/github/spec-kit) generates a spec, a plan and a task list per feature. Here: no generated
  documents; rules written after failures, checked by a script.
- Kiro (https://kiro.dev/docs/specs/) writes requirements in EARS notation with traceability to tasks. Here: one `done when`
  line per task, sized in session time (rule 30).
- OpenSpec (https://github.com/Fission-AI/OpenSpec) keeps specs as merged truth and changes as delta folders. Here: one
  `DESIGN.md` per repo, its git diff is the delta.
- GSD (https://dev.to/stevengonsalvez/gsd-zero-to-productive-in-claude-code-without-the-faff-1pm1) gives each phase a fresh
  context. Here: one session working a plan file whose steps carry estimates (rule 26).
- BeyondVibeCoding (https://cxyda.github.io/BeyondVibeCoding) runs a planner and a challenger agent. Here: the human is the
  challenger, and every option argues against itself (rule 29).

## Related projects
| project | what it is for |
|---|---|
| [llm_lessons_learned](https://github.com/Pulecz/llm_lessons_learned) | what coding agents got wrong, in eight kinds of code |
| [fuguhiki](https://github.com/Pulecz/fuguhiki) | a security second look at code that agents wrote |
| [bench_kit](https://github.com/Pulecz/bench_kit) | benchmarks of Linux desktop programs, from the outside |
| [vodlore](https://github.com/Pulecz/vodlore) | a searchable website made from a streamer's YouTube archive |
| [blik](https://github.com/Pulecz/blik) | a fast viewer and sorter for pictures and videos, driven by the keyboard |
| [stream_ride](https://github.com/Pulecz/stream_ride) | a small browser game: ride a bicycle and film it, both at once |

All of them follow these rules. The hook of a project can run fuguhiki's fast pass before each commit
([Settings](docs/adopting.md#settings)).

## Feedback
This is one person's setup, tested on one person's projects. Tell us where it does not fit yours:
https://github.com/Pulecz/llm_slop_rules/issues. The most useful report is the line the rules came from: which rule, helped,
hurt or never applied, and what happened. Read `CONTRIBUTING.md` first; no response time is promised. A security problem goes
there too, privately, as `SECURITY.md` says.

## Licence
GPL-3.0-or-later (`LICENSE`). Copyright (C) 2026 pulec. This program is free software: you can redistribute it and/or modify it
under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License,
or (at your option) any later version. It is distributed WITHOUT ANY WARRANTY.
