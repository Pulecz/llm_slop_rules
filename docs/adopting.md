# Adopting the rules

What the [README](../README.md) leaves out: the way by hand, the files, the settings, and many projects at once. The easy way is
the questionnaire, which asks you and does all of this ([README, "Start"](../README.md#start)).

## By hand
```sh
git clone https://github.com/Pulecz/llm_slop_rules.git   # beside your projects
cd llm_slop_rules
git init /path/to/project                            # a new project; an existing repo skips this
make adopt DEST=/path/to/project PROFILE=light       # light: nothing to fill in, commit and go on
make adopt DEST=/path/to/project                     # full: all 44 rules
make adopt DEST=/path/to/project RULES="2 4 16"      # only the rules you choose (their numbers: README, "The rules")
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

A project with its own Makefile gets `include standard.mk` (adopt prints the line; it goes above
the first `$(shell ...)`, and your first target stays the default); a justfile project gets `standard.just` and
`import 'standard.just'`. With `MERGE=1`, move the stamp line and the rule blocks you take from
`CLAUDE.md.standard` into your own `CLAUDE.md`, merge the other `<name>.standard` files the same way,
then delete them; nothing checks that they are gone. `CLAUDE.md` says bare `make` prints `help`: if
your Makefile's first target builds, add a `help` target first or delete that line.

To upgrade, `git pull --tags` in this clone, then `make upgrade DEST=...`: it refuses a tooling file
you edited, and one it cannot verify unless `FORCE=1`. For light that is all. `PROFILE=light` or
`PROFILE=code` with it switches the project to light or to full.

## What adopt writes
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

## Requirements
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

## Settings
`standard.toml` in the project holds every setting at its default, commented out: prose width,
typography, skipped paths, the files that keep their unicode, the fork base, the close block, the
space notes, the adopted rules. `~/.config/llm_slop_rules/config.toml` is a global copy for what
holds across your projects (the audit tool's path among them); the project's file wins over it,
and it over the default. The audit tool is fuguhiki (https://github.com/Pulecz/fuguhiki), a repo of its own; its
setting is called `[auditer]`, its first name. Without
it the pre-commit hook says it skipped the fast pass, and nothing else depends on it. A wrong key or
value stops `make docs-check`; `make settings` prints what differs from the defaults and where each
value came from.

## Profiles
`PROFILE=light` writes `CLAUDE.md` (the block first, your own lines below it), two tables at the end of
`DESIGN.md`, `TASKS.md`, `TODO_human.md`, a short form for journal pages, `standard.toml`, the checks and
their hook, and `.claude/settings.json`, which refuses `pkill`, `killall` and a deleting `rsync` and asks
before a push: a guard against a slip, no security boundary. A file you have already is kept. `make start`
prints where the project stands, in both versions.

`PROFILE=code` (the default) is a software project: spikes, tests, a test command in `CLAUDE.md`.
`PROFILE=research` is a document repo: no `spikes/`, the prose width off, and the rules that hold
for code only (3, 31, 38, 40) left out.

## Choosing rules
`RULES="..."` keeps the chosen rules' text in `CLAUDE.md` and writes them to `[rules] adopted` in
`standard.toml`; `docs-check` then runs only their checks (the stamp, the placeholders, the
settings and the width belong to no rule and always run). To take a rule later, add its number
to `[rules] adopted` and copy its page's text above `## Why` into `CLAUDE.md` as a `- **Rule N:
title.**` bullet between `<!-- rule:N -->` and `<!-- /rule -->`, as the others sit. Some rules lean
on others: rule 5's check reads the `Tier:` line of rule 15, which rule 10's body carries, and rule
28 cites the close block of rule 18. Left out alone, their references stay in `CLAUDE.md`, and
without rule 15 rule 5's check never fires.

## Adopting in a FORK
Set `[code] fork_base` in `standard.toml` to the upstream tag or commit you forked from: the code
checks then read only what changed since it, so upstream's own files are not yours to fix.

## Making a project public
`release/` is optional, for the day a project leaves your machine: a how-to, the files a public
project carries, and three tools, `release-check` among them (what must not go out, or is missing).
Start at `release/README.md`. A project that stays private needs none of it, and `make adopt` does
not copy it.

## Many projects
`PLAYGROUND` is the folder that holds your projects (default `~/playground`). `make status` lists
every repo under it with its version, whether its tooling is the released one, and the repos due
to adopt (below). It also counts Claude Code's scratch folders (`/tmp/claude-<uid>`) and prints the
command that clears the idle ones, never a live session's. `make handoff DRY=1` lists what it would
write; `make handoff` writes a `standard_handoff.md` into each repo behind or due, which that repo's
next session applies first
(rule 23). `make feedback` prints every project's `## Standard feedback` journal section.

## Who adopts, and when
A repo with no stamp is due once it has a `DESIGN.md` or 50 of your prompts with code in its tree;
`make handoff` writes it an adoption handoff, and a repo behind gets an upgrade handoff.

For Claude Code: `contrib/claude-code/move-project/` moves a project folder with its Claude Code history.
