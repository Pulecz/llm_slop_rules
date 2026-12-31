# llm_slop_rules

![A pig looks over a ruler](docs/logo.svg)

**Rules for projects that an AI agent writes, and scripts that check them before each commit.**

Rules: **llm_slop_rules** | Security: [fuguhiki](https://github.com/Pulecz/fuguhiki) |
Known mistakes: [llm_lessons_learned](https://github.com/Pulecz/llm_lessons_learned) |
Measuring: [bench_kit](https://github.com/Pulecz/bench_kit)

Made with them: [blik](https://github.com/Pulecz/blik), a viewer for pictures and videos |
[vodlore](https://github.com/Pulecz/vodlore), a website from a streamer's videos |
[stream_ride](https://github.com/Pulecz/stream_ride), a small game

Mirror: [git.pulec.foo](https://git.pulec.foo/llm_slop_rules)

It was vibecoded: pulec had it written by Claude Opus 5.5, Claude Opus 5.6 and Claude Fable 5.1 (Fable 5 and Opus 5 for
four commits), following these same rules, llm_slop_rules. No human wrote it line by line. Treat it as potentially
wrong, with hallucinated content possible, and check what it tells you before you rely on it.

## What it does
You ask an agent for a program. A few days later nobody knows why it is built that way, because the reasons were in a
chat that is gone. With llm_slop_rules the agent writes them into the project while it works: what was decided and why,
what comes next, and what only you can do. A script checks these files before each commit and stops the commit when
something is missing. The next session, on another PC or with another agent, reads them first.

There are 44 rules. Each was written after something had gone wrong. You can take all of them, some, or a light version.

A made-up project: a commit stops, because it names a decision that nobody wrote down. Later a new session begins
(shortened):
```
$ git commit -m 'docs: search over all days'
check: D-002 cited but not in DESIGN decisions ledger

$ make start
== Decisions (DESIGN.md)
D-001 | 2026-12-30 | Notes are plain text files, one per day: any editor opens them. Against: no search by tag | owner
== Work not done (TASKS.md)
T-001 | next | S | Search over all days | D-002 | `notes find WORD` prints day and line. done when: ...
```

## Start
```sh
git clone https://github.com/Pulecz/llm_slop_rules.git   # beside your projects
```
Then tell your agent:

> Read QUESTIONNAIRE.md of llm_slop_rules and follow it for my project at /path/to/project.

It explains the rules, asks which ones you want, and sets them up after your yes. [docs/adopting.md](docs/adopting.md)
says how to do it by hand.

With Claude Code, take two helpers as well; the questionnaire offers both. **plan-progress**, a part of this repo, shows
which step of the plan runs and how long it should take. **caveman** (https://github.com/JuliusBrussee/caveman) keeps
the agent's reports short.

## What it costs
On one small tool, built on 2026-12-24 with Opus 5.6, the full version cost 14.17 dollars and Claude Code alone 7.10;
light cost about the same as Claude Code alone. All of them did what was asked. The difference is what was written down
for a later session: all of 18 facts with full and with light, 6 without. Light is for a small project or a tool for
yourself, full for what others install or where real data is involved, and you can switch later.
[docs/measured.md](docs/measured.md) has every number and the known faults of light.

## What it does not do
- **It does not make the code better.** You pay for the record of what was decided and why.
- **It is not proven for everybody.** One person uses it, in their own projects, and the test above was one small tool.
- **It is no program that runs beside you.** It is text files, a few shell scripts and a git hook.

## Why not ...
The closest tools, each by its own goals (the survey of 2026-09-10, DESIGN D-011):

| tool | what it does | here |
|---|---|---|
| [GitHub Spec Kit](https://github.com/github/spec-kit) | generates a spec, a plan and a task list per feature | no generated documents; rules written after failures, checked by a script |
| [Kiro](https://kiro.dev/docs/specs/) | writes requirements in EARS notation with traceability to tasks | one `done when` line per task, sized in session time (rule 30) |
| [OpenSpec](https://github.com/Fission-AI/OpenSpec) | keeps specs as merged truth and changes as delta folders | one `DESIGN.md` per repo, its git diff is the delta |
| [GSD](https://dev.to/stevengonsalvez/gsd-zero-to-productive-in-claude-code-without-the-faff-1pm1) | gives each phase a fresh context | one session working a plan file whose steps carry estimates (rule 26) |
| [BeyondVibeCoding](https://cxyda.github.io/BeyondVibeCoding) | runs a planner and a challenger agent | the human is the challenger, and every option argues against itself (rule 29) |

## More
- [rules/](rules/README.md): all 44 rules in a list, a page for each, and which ones are tested.
- [docs/adopting.md](docs/adopting.md): by hand, single rules, settings, upgrades, which systems. When a script says
  `README "Settings"`, it means the section of that name there.
- [release/](release/README.md): how to make such a project public, with a check that looks for private data first.
- `DESIGN.md` has the decisions behind all this, `CHANGELOG.md` what changed.

Version: 2.44.1 (cut from the private standard's 2.44.1: all 44 of its public rules, DESIGN D-001)

## Feedback
Tell us where it does not fit you: https://github.com/Pulecz/llm_slop_rules/issues. The most useful report says which
rule helped, hurt or never applied, and what happened. Read `CONTRIBUTING.md` first; no response time is promised. A
security problem goes there too, privately, as `SECURITY.md` says.

## Licence
GPL-3.0-or-later (`LICENSE`), without any warranty. Copyright (C) 2026 pulec. The logo was drawn by Recraft, a program
that makes pictures, on a paid plan that leaves the rights with its user.
