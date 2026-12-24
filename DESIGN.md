# llm_slop_rules (public) - Design

Living design record and decision ledger of the public cut. The rules themselves are in `rules/`;
this file says why the repo is the way it is. `README.md` never claims more than this file backs.

Status legend: DECIDED (D-nnn, date), UNDECIDED (open question named), REJECTED (reason).

## 1. Why this exists, honestly
An LLM coding agent forgets between sessions, guesses where it should look, and reports progress
it has not measured. Most rule sets for agents are written ahead of use. This one was earned: each
rule here was written after a failure in one of the owner's projects; 15 are kept because the
projects' own journals said they helped, the other 24 on the owner's ruling while reports are
still few (D-002, D-013). The closest tools, by their own goals:

| tool | its goal | what this standard does instead | evidence |
|---|---|---|---|
| GitHub Spec Kit | a spec, plan and task list generated per feature | rules earned by failures, checked by a script; decisions as ids in one file | https://github.com/github/spec-kit, D-011 |
| Kiro | requirements in EARS notation, design, tasks with traceability | a `done when` line per task, sized in session time | https://kiro.dev/docs/specs/, D-011 |
| OpenSpec | specs as merged truth, change folders with delta specs | one DESIGN.md per repo; the delta is its git diff | https://github.com/Fission-AI/OpenSpec, D-011 |
| GSD | a fresh context per phase | one session with a plan file whose steps carry estimates checked against measured time | https://dev.to/stevengonsalvez/gsd-zero-to-productive-in-claude-code-without-the-faff-1pm1, D-011 |
| BeyondVibeCoding | ADRs, a planner and challenger debate, automated gates | decision ids (rule 16) and grounded plans (rule 19); the owner is the challenger | https://cxyda.github.io/BeyondVibeCoding, D-011 |

Searches: the web and GitHub for spec-driven development and workflow frameworks for coding agents
(2026-09-10, the private standard's survey; its sources are the links in the table).

## 2. Place in the ecosystem, non-goals
For one person working with a coding agent across many repos, on their own machine. It is not a
framework, a hosted service, a prompt library or a team process; it does not generate specs. The
complexity budget goes to checks that run in under a second on every commit.

## 3. Owner constraints
One owner, one workstation (Arch Linux), Claude Code as the agent. The rules were tested across
the owner's projects only (183 of them with journal feedback on 2026-12-08); no other setup has
been tried, which is why feedback is asked for (D-007).

## 4. Design principles
1. A rule exists because something went wrong; its page says what. Reason: invented rules were
   the ones the projects reported as hurting.
2. A rule that can be checked is checked by `docs-check`; one that cannot says so on its page.
   Reason: a rule only trusted was the one that drifted.
3. Nothing here is edited twice: the kit comes from the private standard (D-004).

## Decisions ledger (LIVING, append only)
| id | date | decision (one line) | section | from |
|----|------|---------------------|---------|------|
| D-001 | 2026-12-08 | This repo is a fresh cut of the private standard: its history starts here, and the private repo with its history stays private | 1 | owner 2026-12-08: "full new repo ... where we put only the tested rules, and we are careful about all the commits there" |
| D-002 | 2026-12-08 | A rule is in when it helped in at least 10 projects' `## Standard feedback` and helped at least as often as it hurt; rules 21 (H-n) and 38 (W-n) are in by the owner's ruling; the other 24 wait for the owner. Superseded by D-013 | 1 | owner 2026-12-08: "H- and W- are well tested already" |
| D-003 | 2026-12-08 | Rule numbers are the private standard's, gaps kept: a rule validated later keeps its number, and adopters' citations hold | 1 | producer's call, plan approved 2026-12-08 |
| D-004 | 2026-12-08 | The kit (Makefile, VERSION, templates/, tools/, contrib/) is copied by the private standard's `tools/public-sync.py` from a committed revision and never edited here; this repo's version is the one it was cut from | 4 | producer's call, plan approved 2026-12-08 |
| D-005 | 2026-12-08 | Every commit passes local hooks: `make check`, then public_release_standard's release-check, private-data and identity classes, on the commit about to be made | 1 | owner 2026-12-08: "yes makes sense" |
| D-006 | 2026-12-08 | Named projects: only public ones or ones released with this repo (auditer, public_release_standard; to be released: bench_kit, reeve, a repo of lessons learned, caveman_fork); the projects behind the counts are never named | 1 | owner 2026-12-08: "we could only name the project that will be released" |
| D-007 | 2026-12-08 | Feedback comes through the issue form of the repo's zabagit page; each report is read and folded into the rule it names | 3 | owner 2026-12-08: "hungry to learn and accept any feedback from the new users" |
| D-008 | 2026-12-08 | GPL-3.0-or-later; SECURITY.md is public_release_standard's public variant: the kit reads only its user's own files and touches no network | 1 | public_release_standard D-016, D-022 |
| D-009 | 2026-12-08 | Supported: Arch Linux; the kit needs POSIX sh, make, git and awk, Python for the plan timing tool, systemd for the memory caps of rule 35 | 2 | public_release_standard D-005 |
| D-010 | 2026-12-08 | The README links caveman upstream, never the owner's fork, and recommends its terse replies for narration only, with the private standard's measurements | 1 | owner 2026-12-08: "link ... the upstream, not the fork ... using some features of caveman not 100% of it" |
| D-011 | 2026-12-08 | The comparison in section 1 and the README's "Why not" come from the private standard's survey of 2026-09-10 and name each tool by its own goals | 1 | public_release_standard D-050 |
| D-012 | 2026-12-08 | This repo runs `docs-check` on itself with its own `standard.toml`, which skips `tools/selftest.sh` and `templates/check-standard.sh`: the selftest plants every form the checks must catch (a `pkill` line among them) and the check spells out the forms it looks for | 4 | producer's call: `make check` failed on both under check 11 |
| D-013 | 2026-12-08 | All 39 rules are public, each recommended; the 15 of D-002's bar are marked tested, the other 24 are listed for the owner to verify | 1 | owner 2026-12-08: "All 39 are recommended, but you should still give me list of rules you didn't put in in the first place as verified" |
| D-014 | 2026-12-08 | Published as llm_slop_rules; the stamp adopters get and the settings folder say it; the kit accepts the private standard's stamp and settings path too | 1 | owner 2026-12-08: "llm_slop_rules is only name for the new repo" |
| D-015 | 2026-12-08 | `QUESTIONNAIRE.md` adopts: the agent explains the rules first, offers all 39 first, else questions of four rules, and runs `make adopt RULES=` on the human's go | 4 | owner 2026-12-08: "the repo should post questions and explanations ... even if it's 40 rules and it's 10 modals" |
| D-016 | 2026-12-08 | The CLAUDE.md template is built from the rule pages, each rule between `<!-- rule:N -->` markers that `make adopt RULES=` reads; a private rule changed since its page stops the sync | 4 | owner 2026-12-08 |
| D-017 | 2026-12-08 | The fleet tools ship (`make status`, `handoff`, `feedback` over `PLAYGROUND`): rule 23's upgrades need them; `names-check.sh` with them, a pass where no label map is set up | 4 | producer's call, plan approved 2026-12-08 |
| D-018 | 2026-12-08 | Rule 40 (a rewrite starts at an entry gate) is public and on trial, from the private standard's rewrite layer folded in; the counts of D-013 become 40 rules, 24 to verify plus 40 on trial | 1 | owner 2026-12-08: "process anything from [the rewrite layer] and retire it" |
| D-019 | 2026-12-08 | The history is cut again as one root commit before the first push: the first root (the 2.26.0 cut) named two private projects, and nothing had been published, so nobody's clone breaks | 1 | owner's plan of 2026-12-08, the first root found by the gate's name rule |
| D-020 | 2026-12-08 | Rule 41 (a refused call is never sent again; stop means no tool call) is public and on trial, from the owner's ruling on the private standard's research into held calls; rule 26 names the steps the harness can hold; the counts become 41 rules, 40 and 41 on trial | 1 | owner 2026-12-08: "I guess all good", on its PROPOSED 8a to 8e |
| D-021 | 2026-12-08 | A second stranger's run of 2.27.1 found 19 defects: the doc and kit ones are fixed in 2.28.0; three that need a new feature (adopt warning when a kept rule leans on one left out, adopt noting an existing Makefile whose default is not `help`, a check that journal 0000 exists) wait for the private standard's next plan | 2 | producer's call, plan approved 2026-12-08 |
| D-022 | 2026-12-08 | Rule 42 (CLAUDE.md holds what every request needs, in 120 lines or fewer) is public and on trial; the kit's CLAUDE.md names each rule in one line and an adopter's `docs/rules.md` holds the texts, from the owner's walk of 2.28.1 (a CLAUDE.md of 458 lines) | 2 | the owner's ruling, 2026-12-08 ("OF COURSE BOTH") |
| D-023 | 2026-12-08 | Rule 42 measures CLAUDE.md in bytes (a note over `[docs] claude_bytes`, 12000, a fail over twice that) and exempts it from the prose width, amending D-022; rule 41 adds that a shell command carries no heredoc. Both from adopters' handoffs to the private standard, ruled there | 2 | the private standard's 2.30.0; the owner: "less claude.md is fine, even if it's longer lines", "too much use of heredocs" |
| D-024 | 2026-12-15 | The kit runs on macOS's userland as on Linux: no GNU-only call in its scripts and Makefiles (a selftest case lists them), its awk programs parse under the one-true-awk (a selftest case runs under one where the host has it); from an outside contributor's patch series to the private standard, ported there | 2 | the private standard's 2.31.0 (its D-020, D-021); the owner: "Port fixes, 2.31.0" |
| D-025 | 2026-12-15 | A rule's binding text is its block in `templates/rules.md`, the same file as the private standard's with this repo's name; each page's title and text above `## Why` are written from the block at every cut, the Why and below kept as written here. A handoff is removed with `make handoff-done FILE= SHA=`, which keeps it if its sha256 changed since the read it was applied from (rule 24) | 2 | the private standard's 2.32.0 (its D-022, D-023); the owner: "Merge them both.", "Private wins", "Same file" |
| D-026 | 2026-12-15 | Rule 43 goes in on trial until the next feedback round, with a page written here. The kit reads `[checks] not_ids` and `[rules] opt_in`; the private standard's opt-in rules stay out of this cut, so here the second setting lists nothing. The upgrade handoff cuts a step with nothing to do in the receiving repo to one line saying why, and names the CHANGELOG by path | 2 | the private standard's 2.33.0 (its D-024, D-025, T-029); the owner: "New rule 43", "EVERYTHING" |
| D-027 | 2026-12-15 | Rule 35's memory cap is one scope around the whole session, started by the human, and only a data run measures its peak on a small input first; rule 43 hands a blocker over as a question with the line quoted and what the session knows of the human; rule 40's hub is the most-touched file; a handoff may carry an `Urgency:` line. The pages' What happened gain the dated lines | 2 | the private standard's 2.34.0 (its D-026, T-003); the owner: "Aren't we going a bit crazily pedantic with the memory caps and the strictness?", "CO-OPERATION IS IMPORTANT." |
| D-028 | 2026-12-16 | D-006's list of projects to be released no longer holds the owner's caveman fork: it stays private for good. The README links caveman upstream alone (D-010) and says in two sentences what to keep of it and what to leave off, in upstream's names (v5.1.0) | 1 | owner 2026-12-16: "it's too much to keep it updated for needs of public, it's fine for me only"; "Two sentences in README" |
| D-029 | 2026-12-16 | Amends D-009: supported are Arch, Debian and Ubuntu, Fedora and Alpine (the suite run in containers of each, the three at once) and macOS (the 2.31.0 outside series; the suite under its awk every release); FreeBSD (with `gmake` or `just`) and Windows (inside WSL) are named untested. The kit calls `python`, and the README says per system how to get it and the other tools. Rule 35's caps are systemd's: elsewhere a run measures and states its peak | 2 | the private standard's T-035 (its D-029); owner 2026-12-16: "That brings question how to handle shellcheck and other dependencies on other linux distributions, freebsd, mac and Windows.", then "Tested Linux + macOS", "Cap on Linux, measure elsewhere" |
| D-030 | 2026-12-22 | Rule 45 (a hard-to-undo action runs only on the human's yes to that action) goes in on trial, with a page written here; the counts become 44 rules, 40 to 43 and 45 on trial, 44 staying private (D-026). An approved plan is the yes only where the action is a step of its own naming the target. Rule 38 is rewritten: a walkthrough only when the human asks. The README's table and `QUESTIONNAIRE.md` name every rule, and the sync checks it | 2 | the private standard's 2.35.0 (its D-030, D-032 to D-035); the owner: "Only as its own plan step", "Rewrite it" |
| D-031 | 2026-12-22 | The release rules this repo follows are no repo of their own: what a reader needs of them is the optional folder `release/`, written by a script of the owner's private repo, never edited here and copied by no `make adopt`. Where a row above names public_release_standard, a reader finds it there: D-005's check is `release/scripts/release-check`; D-006's projects released with this repo are auditer (published as fuguhiki) and bench_kit. No AUR package: documents and a small kit cloned beside the projects that use it. Against: the folder is a copy, and goes stale unless the script runs again | 2 | owner 2026-12-22: "Optional folder, with tools", "No package" |
| D-032 | 2026-12-22 | Rule 45: starting another agent session, and a run that needs the PC free, need the human's yes when they start; a plan that lists them is not enough. This narrows D-030's plan step for these two | 1 | the private standard's 2.36.0; owner 2026-12-22: "unless explicitely allowed, when it's offered", "Runs that need the PC free" |
| D-033 | 2026-12-22 | This repo's home is zabagit, and GitHub gets a mirror of it (amends D-007's one channel: what is opened on the mirror is read and copied by hand). `release/` now has its source in the private standard, no longer in a repo of its own, and the sync copies it by a fixed list (amends D-031). The lessons learned per language are one repo, llm_lessons_learned, linked before it is up. Against: a mirror that lags shows old rules, and a link to a repo not yet there fails until it is | 2 | the private standard's D-040, D-041; owner 2026-12-22: "public zabagit with github mirror" |
| D-034 | 2026-12-23 | Rule 45: another agent session is asked for before the plan begins, as a question of its own that quotes the command; that yes holds for that command (amends D-032, which asked when it started). A prompt in the middle of a plan waited over 8 hours with nobody there. Against: the human says yes hours before the start, when the state of the PC then is unknown; a run that needs the PC free still asks when it starts | 2 | owner 2026-12-23 |
| D-035 | 2026-12-23 | `release/`'s `release-check` is a program in Rust with two crates, `regex` and `toml` (both MIT or Apache-2.0), built from its source at the first run; no built program is in the repo, since nobody can review one. It was some 20 awk programs inside a shell script, which took 21 minutes and 6 GB of memory for a history of 3.8 GB; now 15 seconds and 140 MB. Against: who uses the release tools needs `cargo` and, once, the network; without it the script says so and stops | 2 | owner 2026-12-23: "that awk is mess", "Rust it is" |
| D-036 | 2026-12-24 | `scrub-history` is a part of the `release-check` program, and its awk file is gone: both look for the same private words, and one program finds them the same way. A history of 1,832 commits took 24 minutes and takes 88 seconds, with the same commit ids. Against: one program can now rewrite a history as well as read it; it does so only under its own name, into a new folder, never in your repository | 2 | owner 2026-12-24: "Rewrite it now" |

## Open questions ledger (LIVING)
- Q-1: does the kit work for a stranger who starts from the README alone? OPEN until the first
  feedback round (D-007).
