# llm_slop_rules

**Rules and a small kit for building software with an LLM coding agent, each rule earned by a
failure and kept only where it helped.** It was vibecoded: pulec had it written by Claude Opus 5.5,
Claude Opus 5.6 and Claude Fable 5.1 (Fable 5 and Opus 5 for four commits), following this standard.
No human wrote it line by line. Treat it as potentially wrong, with hallucinated content possible, and check what
it tells you before you rely on it.

Version: 2.43.2 (cut from the private standard's 2.43.2: all 44 of its public rules, DESIGN D-001)

## What is different here
- **Estimates are checked against the clock.** Every plan step carries `(~N min)`; a Claude Code
  mod draws `done N of M` from the plan file and tells the agent how far off it was. Across 1,349
  steps of Opus 5.6, a step took a median 0.38 of its estimate; over all models before it, 0.14
  ([rule 26](rules/26-estimates.md)).
- **Everything has an id the checks can follow.** Decisions `D-nnn`, tasks `T-nnn`, the human's
  queue `H-n`, spikes `Sn`, benchmarks `B-n`, walkthroughs `W-n`; `docs-check` fails a cited id
  with no row ([rule 16](rules/16-decisions-carry-ids.md)).
- **Design before code, prior art before design.** No feature without a DESIGN section, no risky
  code without a spike that passed against the real thing, and the closest existing tool read
  first ([rule 2](rules/02-design-before-code.md), [rule 31](rules/31-prior-art-first.md)).
- **The agent runs the real-data work and hands the human only what needs hands**, as numbered
  steps printed in chat ([rule 4](rules/04-real-data-is-a-conversation.md)).
- **Runs have budgets in time, disk and memory**, measured, with memory caps from the first run
  ([rule 35](rules/35-budgets.md)).
- **Progress is a number the repo prints** (`make progress`), not one the agent recounts
  ([rule 36](rules/36-progress-is-printed.md)).
- **Repos ask each other for work in one file shape**, applied first by the receiver
  ([rule 24](rules/24-handoffs.md)), and upgrades of the standard travel the same way
  ([rule 23](rules/23-upgrades-as-handoffs.md)).

## What it costs, measured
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

## Start
The way we recommend: clone this repo beside your projects and hand your agent the questionnaire.

> Read QUESTIONNAIRE.md of llm_slop_rules and follow it for my project at /path/to/project.

It explains the rules and asks: light or full, and for full whether you take all 44 (recommended) or
choose them in 11 dialogs of 4. Then it adopts them with your go and walks the first steps with you.

**With Claude Code, we suggest two helpers from the first day.** The questionnaire offers them and sets up what you take:
- **plan-progress**, a part of this repo: a bar above the prompt shows how many steps of the plan are done, which one runs now,
  and its minutes against the estimate. Below the prompt: the tokens of the conversation, and how far it is to the next
  compaction.
- **caveman** (https://github.com/JuliusBrussee/caveman): short replies between the steps. It needs Node.js.

**Begin each plan in an empty conversation.** Claude Code reads the whole conversation again with every call. In the first
project set up from this page, 96% of 18 million tokens were that. When the closing block says that clearing is safe,
everything is in your files: type `/clear`, and the next session begins with them.

### By hand
```sh
git clone https://github.com/Pulecz/llm_slop_rules.git   # beside your projects
cd llm_slop_rules
git init /path/to/project                            # a new project; an existing repo skips this
make adopt DEST=/path/to/project PROFILE=light       # light: nothing to fill in, commit and go on
make adopt DEST=/path/to/project                     # full: all 44 rules
make adopt DEST=/path/to/project RULES="2 4 16"      # only the rules you choose (numbers below)
make adopt DEST=/path/to/project MERGE=1             # a project that already has some of the files:
                                                     # <name>.standard beside each, to merge by hand
make adopt DEST=/path/to/project ONLY=tooling        # the checks only, no documents
```
Then, in the project (light needs only step 1 and a commit; its hook is already in):
1. Give git an identity if it has none: `git config user.name` and `git config user.email`.
2. Fill or delete the placeholders: `make docs-check` lists each one left, by file and line, and
   stays red until they are gone.
3. `make hook` installs the pre-commit hook (docs-check, and the audit fast pass when configured)
   and the commit-msg hook (the commit body of rule 10).
4. Write journal entry 0000 (`docs/journal/0000-<slug>.md` from `docs/journal/TEMPLATE.md`, and
   its row in `JOURNAL.md`) and make the first commit with it.

A project with its own Makefile gets `include standard.mk` (adopt prints the line; anywhere in the
file, its first target stays the default); a justfile project gets `standard.just` and
`import 'standard.just'`. With `MERGE=1`, move the stamp line and the rule blocks you take from
`CLAUDE.md.standard` into your own `CLAUDE.md`, merge the other `<name>.standard` files the same way,
then delete them; nothing checks that they are gone. `CLAUDE.md` says bare `make` prints `help`: if
your Makefile's first target builds, add a `help` target first or delete that line.

To upgrade, `git pull --tags` in this clone, then `make upgrade DEST=...`: it refuses a tooling file
you edited, and one it cannot verify unless `FORCE=1`. For light that is all. `PROFILE=light` or
`PROFILE=code` with it switches the project to light or to full.

### What adopt writes
| file | what it is for | what you do |
|---|---|---|
| `CLAUDE.md` | what your agent reads with every request, kept small in bytes: one line per rule (rule 42), stamped `Standard: llm_slop_rules vX.Y.Z` | fill the `<...>` lines: project, status, self-test questions, test command (before any code: the one you will use, such as `make test`) |
| `docs/rules.md` | the full text of each rule you adopted, read before the work it names, never imported into `CLAUDE.md` | nothing; `make upgrade` rewrites it and refuses an edited copy (a sum on its last line) |
| `DESIGN.md` | why the project exists, its constraints, the decisions ledger (`D-nnn`) | sections 1 to 3 with your agent; `TO FILL` may stay |
| `TASKS.md` | the agent's work, one row per result (`T-nnn`) | the first real row in place of the empty one |
| `TODO_human.md` | your queue: only what your hands must do (`H-n`) | delete the two example items, steps and all |
| `JOURNAL.md`, `docs/journal/TEMPLATE.md` | the journal's index and its entry template | entry 0000 with the first commit, its row in place of the template's |
| `POSTMORTEM.md` | failures that reached a person or did damage | the title; the entry formats stay |
| `spikes/README.md` | prototypes that must pass before risky code (not with `PROFILE=research`) | nothing until the first spike |
| `standard.toml` | the kit's settings, each at its default, commented out | nothing, or uncomment what you change |
| `standard.mk` or `standard.just`, `scripts/check-standard.sh`, `scripts/commit-msg.sh` | the checks and their targets | nothing; `make upgrade` refreshes them |
| `Makefile` | written only where there is no Makefile or justfile; bare `make` prints `help` | nothing |

### Requirements
Adopting and the checks: POSIX sh, GNU make, git, awk and the usual userland (`cmp`, `diff` and
`column` among them). Python 3 as the `python` command for the plan timing tool and the prompt
counts of `make status`; systemd for the memory caps of rule 35, which elsewhere measures a run's
peak instead. Working on the kit itself (`make check`, `make selftest`): also shellcheck, just and
Python. The suite passes on each supported system (DESIGN D-009, D-029):
- Arch Linux: `pacman -S git make python shellcheck just`, or the AUR's `shellcheck-bin`, the same
  shellcheck without the haskell libraries.
- Debian and Ubuntu: `apt install git make python3 python-is-python3 bsdextrautils shellcheck just`
  (run on Debian 13, dash and mawk; Ubuntu 24.04's just is older than the one run).
- Fedora: `dnf install git make python3 diffutils util-linux ShellCheck just` (run on Fedora 45).
- Alpine: `apk add git make python3 shellcheck just cmd:column` (run on Alpine 3.24, busybox).
- macOS: the Xcode command line tools (git, make), `brew install shellcheck just python`, and
  `$(brew --prefix python)/libexec/bin` on PATH for the `python` command. The kit was fixed for
  macOS by an outside series (2.31.0) and every release runs the suite under its awk; not run on a
  Mac here.

Untested: FreeBSD (`pkg install git gmake hs-ShellCheck just` and a Python; run `gmake` or `just`,
the Makefiles being GNU make's) and Windows (inside WSL, as the Linux it installs).

### Settings
`standard.toml` in the project holds every setting at its default, commented out: prose width,
typography, skipped paths, the files that keep their unicode, the fork base, the close block, the
space notes, the adopted rules. `~/.config/llm_slop_rules/config.toml` is a global copy for what
holds across your projects (the audit tool's path among them); the project's file wins over it,
and it over the default. The audit tool, auditer, is a repo of its own (Related projects); without
it the pre-commit hook says it skipped the fast pass, and nothing else depends on it. A wrong key or
value stops `make docs-check`; `make settings` prints what differs from the defaults and where each
value came from.

### Profiles
`PROFILE=light` writes `CLAUDE.md` (the block first, your own lines below it), two tables at the end of
`DESIGN.md`, `TASKS.md`, `TODO_human.md`, a short form for journal pages, `standard.toml`, the checks and
their hook, and `.claude/settings.json`, which refuses `pkill`, `killall` and a deleting `rsync` and asks
before a push: a guard against a slip, no security boundary. A file you have already is kept. `make start`
prints where the project stands, in both versions.

`PROFILE=code` (the default) is a software project: spikes, tests, a test command in `CLAUDE.md`.
`PROFILE=research` is a document repo: no `spikes/`, the prose width off, and the rules that hold
for code only (3, 31, 38, 40) left out.

### Choosing rules
`RULES="..."` keeps the chosen rules' text in `CLAUDE.md` and writes them to `[rules] adopted` in
`standard.toml`; `docs-check` then runs only their checks (the stamp, the placeholders, the
settings and the width belong to no rule and always run). To take a rule later, add its number
to `[rules] adopted` and copy its page's text above `## Why` into `CLAUDE.md` as a `- **Rule N:
title.**` bullet between `<!-- rule:N -->` and `<!-- /rule -->`, as the others sit. Some rules lean
on others: rule 5's check reads the `Tier:` line of rule 15, which rule 10's body carries, and rule
28 cites the close block of rule 18. Left out alone, their references stay in `CLAUDE.md`, and
without rule 15 rule 5's check never fires.

### Adopting in a FORK
Set `[code] fork_base` in `standard.toml` to the upstream tag or commit you forked from: the code
checks then read only what changed since it, so upstream's own files are not yours to fix.

### Making a project public
`release/` is optional, for the day a project leaves your machine: a how-to, the files a public
project carries, and three tools, `release-check` among them (what must not go out, or is missing).
Start at `release/README.md`. A project that stays private needs none of it, and `make adopt` does
not copy it.

### Many projects
`PLAYGROUND` is the folder that holds your projects (default `~/playground`). `make status` lists
every repo under it with its version, whether its tooling is the released one, and the repos due
to adopt (below). It also counts Claude Code's scratch folders (`/tmp/claude-<uid>`) and prints the
command that clears the idle ones, never a live session's. `make handoff DRY=1` lists what it would
write; `make handoff` writes a `standard_handoff.md` into each repo behind or due, which that repo's
next session applies first
(rule 23). `make feedback` prints every project's `## Standard feedback` journal section.

### Who adopts, and when
A repo with no stamp is due once it has a `DESIGN.md` or 50 of your prompts with code in its tree;
`make handoff` writes it an adoption handoff, and a repo behind gets an upgrade handoff.

For Claude Code: `contrib/claude-code/move-project/` moves a project folder with its Claude Code history.

## The rules
All 44 are recommended; 40 to 43 and 45 are on trial. Numbered as in the private standard, whose 44
is an opt-in rule and not in this cut. "Tested" marks the 15 that helped in at least 10 of the 183
projects that wrote a `## Standard feedback` section and helped at least as often as they hurt, or
that the owner ruled in first (21, 38); the other 24 are in on the owner's ruling that all are
recommended, with fewer reports so far (D-013); 40 is on trial until the projects rewriting under it
report, 41, 42, 43 and 45 until the next feedback round (D-020, D-022, D-026, D-030). Each page gives
its counts.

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

## Feedback wanted
This is one person's setup, tested on one person's projects. Tell us where it does not fit yours:
https://github.com/Pulecz/llm_slop_rules/issues. The most useful report is the line
the rules came from: which rule, helped, hurt or never applied, and what happened. Read
`CONTRIBUTING.md` first; no response time is promised. A security problem goes there too, privately, as
`SECURITY.md` says.

## Why not ...
The closest tools, each by its own goals (the survey of 2026-09-10, DESIGN D-011):
- GitHub Spec Kit (https://github.com/github/spec-kit) generates a spec, a plan and a task list per
  feature. Here: no generated documents; rules written after failures, checked by a script.
- Kiro (https://kiro.dev/docs/specs/) writes requirements in EARS notation with traceability to
  tasks. Here: one `done when` line per task, sized in session time (rule 30).
- OpenSpec (https://github.com/Fission-AI/OpenSpec) keeps specs as merged truth and changes as
  delta folders. Here: one `DESIGN.md` per repo, its git diff is the delta.
- GSD (https://dev.to/stevengonsalvez/gsd-zero-to-productive-in-claude-code-without-the-faff-1pm1)
  gives each phase a fresh context. Here: one session working a plan file whose steps carry
  estimates (rule 26).
- BeyondVibeCoding (https://cxyda.github.io/BeyondVibeCoding) runs a planner and a challenger
  agent. Here: the human is the challenger, and every option argues against itself (rule 29).

## Related projects
- auditer, published as fuguhiki (https://github.com/Pulecz/fuguhiki): the security audit the pre-commit
  hook runs as a fast pass when configured.
- bench_kit (https://github.com/Pulecz/bench_kit): benchmarks run for other repos, the `B-n` of rule 16.
- llm_lessons_learned (https://github.com/Pulecz/llm_lessons_learned): what agents got wrong per language (Python, Rust,
  Go, shell, web, terminal and desktop interfaces, Godot), each as a rule with its reason and code.
- To be released: reeve (a dashboard of many repos).
- caveman (https://github.com/JuliusBrussee/caveman), terse replies for the agent. We use it for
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

## Licence
GPL-3.0-or-later (`LICENSE`). Copyright (C) 2026 pulec. This program is free software: you can
redistribute it and/or modify it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or (at your option) any later
version. It is distributed WITHOUT ANY WARRANTY.
