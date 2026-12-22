# Handoff: llm_slop_rules <FROM> -> <TO> (<DATE>)

Urgency: whenever
Base: <BASE> (the standard's commit this file was written from).

From `<STANDARD>`. Take its sha256 and read it from disk (no copy in context counts), apply it to
this repo, commit the result (body `Reasoning:`, `Tier: 1`, as the kit's own files count toward no
bound of rule 15), remove this file as step 15 says. Untracked on purpose; `docs-check` notes it on
every commit until it is applied, never blocks; never delete it unapplied.
Written by `make handoff` there; the standard's `CHANGELOG.md` is the full record. The
upgrade installs whatever version is current there, which may be newer than this file says;
read the CHANGELOG entries above `<TO>` too.
<!-- relabelled -->

The owner's label map gives this repo the label "<LABEL>": the CHANGELOG entries below, report
backs included, call it that and never by its name (2.21.0).
<!-- /relabelled -->

## Steps
<!-- stamped -->
1. Refresh the tooling: `make -C <STANDARD> upgrade DEST=$PWD`. It replaces `standard.mk`
   (and `standard.just` if present) and `scripts/check-standard.sh`, writes `standard.toml`
   when there is none (step 13), and bumps the `Standard:` line in `CLAUDE.md`. It refuses if
   this repo edited those files; then merge by hand against `<STANDARD>/templates/` and bump
   the line yourself. It appends a line to
   this file saying step 1 ran; if that line is already here, someone ran it before you and
   only the tooling is done: start at step 2.
2. Template text that lives in project-filled files (CLAUDE.md rules, DESIGN sections, `TODO_human.md`'s
   header, journal TEMPLATE): run the `git diff` command step 1 printed and noted at the end of this file
   (`upgrade: step 2's diff: ...`; it ends at the commit step 1 installed from, a release or not, so its hunks
   match the new `docs/rules.md`; 2.35.0) and apply the hunks that apply. Before dropping a rule line of
   `CLAUDE.md` the diff merged or removed, find its text in `docs/rules.md`: what is not there is this
   project's own, and stays.
3. If the project Makefile or justfile referenced the old `check` target, rename it to
   `docs-check`; never chain code checks into it.
<!-- /stamped -->
<!-- pre-1.0 -->
1. This repo runs the standard's shape without the stamp or tooling. Add the tooling only:
   `make -C <STANDARD> adopt ONLY=tooling DEST=$PWD` (copies `standard.mk`,
   `scripts/check-standard.sh`, `standard.toml`, `standard.just` for a justfile repo; touches no
   doc).
   Add `include standard.mk` (or `import 'standard.just'`) to the project build file. A
   `help` target that greps `$(MAKEFILE_LIST)` needs `grep -h`, or every target prints as
   `Makefile`.
2. Add the line `Standard: llm_slop_rules v<TO>` under the title of `CLAUDE.md`.
   Append ` (profile: research)` if this repo produces documents, not software, and set
   `width = 0` under `[docs]` in `standard.toml`.
3. Compare `CLAUDE.md`, `DESIGN.md`, `TASKS.md`, `TODO_human.md` and the journal template
   with `<STANDARD>/templates/` and take what fits; the decisions ledger (`D-nnn`) and the
   `Tier:` commit line are the two things every repo needs.
<!-- /pre-1.0 -->
4. Run `make docs-check` (or `just docs-check`). Fix what it reports; `[checks] skip` in
   `standard.toml` is for files this repo does not own, `[docs] width = 0` for citation-heavy
   research docs.
5. If a dependency manifest (Cargo.toml, pyproject.toml, package.json, go.mod) changed since
   adoption without a `D-nnn`, backfill one row per dependency (rule 20).
6. A generated `STATUS.md` (a dashboard writes it, not a session): when `git ls-files
   STATUS.md` lists it, run `git rm --cached STATUS.md`; add `/STATUS.md` to `.gitignore`.
   Both go in the upgrade commit.
<!-- class-ruled -->
7. Only when DESIGN holds no class D-row yet; one already there stays as written, the ledger
   being append-only (README "Who adopts, and when"): the owner ruled this project published
   under the owner's public account (the owner's label map says so). A fork of someone else's
   project (an upstream remote, or DESIGN says so; not one DESIGN says is published as its own
   project) is an upstream fork whose identity is that account's value in claude_summarizer
   D-047; anything else is public. Record that as a D-row citing the owner's ruling, not as the
   session's pick, and name it in the final message. Once the dashboard takes them, set
   `release` (and `identity`) in `reeve.toml`. A learn_ or research_ repo skips this step; a
   template kit records its class in its handover doc instead.
<!-- /class-ruled -->
<!-- class-owner -->
7. Only when DESIGN holds no class D-row yet; one already there stays as written, the ledger
   being append-only (README "Who adopts, and when"): the owner keeps this repo's class and
   identity; record none, and leave `release` and `identity` unset. One exception: another
   standard this repo follows (its block in `CLAUDE.md`) rules its class, such as a fork
   workbench under a pseudonym; then record that class as a D-row citing that standard's
   decision, and keep the name out of it as the map does. A learn_ or research_ repo skips this
   step; a template kit records its class in its handover doc instead.
<!-- /class-owner -->
<!-- class-pick -->
7. Only when DESIGN holds no class D-row yet; one already there stays as written, the ledger
   being append-only (README "Who adopts, and when"): pick local, later or upstream fork from
   what this repo shows (an upstream remote, the dashboard's state, code or documents; an
   upstream remote means a fork unless DESIGN says the project is published as its own), record
   it as a D-row marked as the session's pick with its reason, and name it in the final message
   so the owner can double-check it. Never pick public: only the owner rules a project public.
   An upstream fork's D-row also names the identity it is published under. Once the dashboard
   takes them, set `release` (and `identity`) in `reeve.toml`. A learn_ or research_ repo skips
   this step; a template kit records its class in its handover doc instead.
<!-- /class-pick -->
8. Benchmarks (rule 16): if this repo records benchmark results (a bench doc, a RESULTS.md
   with timings, rows a bench service ran for it) and has no table under a heading
   "Benchmarks by id", add one and number every recorded benchmark `B-1`, `B-2`, ... oldest
   first, marking an order you cannot verify UNVERIFIED. A `B-n` this repo uses for anything
   else is renamed: its own ids to another letter, another document's ids with that
   document's prefix (`review:B-6`). `docs-check` fails on a cited `B-n` without its row.
9. Hooks (rule 17): only when step 1 printed "hook recipe changed" (the note it adds below
   says it too); "unchanged" leaves this step nothing to do. Then, if `.git/hooks/pre-commit` (in
   a worktree or a nested repo: `git rev-parse --git-path hooks/pre-commit`) has
   `# llm_slop_rules docs-check` on its second line, delete `.git/hooks/pre-commit` and
   `.git/hooks/commit-msg` by those literal paths and rerun `make hook` (or `just hook`). A hook
   merged by hand takes the changed lines by hand from `<STANDARD>/templates/standard.mk`; no
   hook, nothing to do. Where CLAUDE.md says the hooks are the owner's, this is an owner step.
   With `[auditer] path` set in the owner's global settings file (or the older `git config
   standard.auditer`), the new pre-commit hook runs the fast pass on every commit.
10. Disk (rule 35): if this repo's tests, spikes, builds or benchmarks make container images,
   VMs or caches outside the session's scratchpad (`podman build`, `docker build`, `--userns`,
   `virt-install`, a test runner that builds), measure their footprint once with `du -x -s -B1`
   (`podman unshare du -x -s -B1` on rootless container storage), record it beside the suite's
   time, add the check that fails when the leftovers grow, and give the owner in chat the
   command, size and path of any leftovers the session cannot remove safely. No such runs,
   nothing to do.
11. Progress (rule 36): run `make progress` (or `just progress`) once, then clear what it lists.
   A status word on its "unread status" line is renamed to one it reads (`blocked` to `waits on
   <id>`, `closed` to `done NNNN` or `dropped (<reason>)`, `split`, `absorbed` or `folded` to
   `superseded by <id>`, `partial` to `open`); an item on its "not in TASKS yet" line gets a row
   that cites it, an owner item that holds it, RESOLVED or CLOSED on its DESIGN ledger line when it
   is answered (no other word closes one), or, for a reached scope-ladder step, its `vX.Y`
   named in the heading of the rows that reached it. A milestone DESIGN puts after everything
   else gets `(outside the total, D-nnn)` at the end of its TASKS heading. No TASKS.md, nothing
   to do.
12. Typed lines, hidden characters, waits on an ask, walkthroughs (rules 4, 37, 30, 38): run
   `make docs-check` (or `just docs-check`) and clear what checks 19 to 22 report. A line the
   owner types or pastes in TODO_human.md that has anything after its closing backtick (check
   19) goes into its own fenced block (2.23.0: no "Then `Enter`" line; a short value typed in
   prose goes alone on its own line). An invisible character in a markdown file (check 20: a
   bidi control, a zero-width character, a byte-order mark, a tag character) is deleted; a
   fixture that holds one on purpose goes on `[checks] skip` with its `D-nnn`. A cited `W-n`
   with no row (check 21) gets its row in DESIGN's `## Walkthroughs`, or, if it means something
   else, another name. A row that waits on an ask sent by handoff that has no row in the
   receiver yet reads `waits on <repo>:handoff YYYY-MM-DD` (the asking handoff's date), never
   `upstream <name>` for a tool the owner controls; once the receiver's report back names its
   row, `waits on <repo>:T-nnn`. Code repos with walkthrough groups named another way (`W1`,
   "walk 1") rename them `W-n` once and keep their table in DESIGN's `## Walkthroughs`. A walk
   is written only when the owner asks (rule 38, 2.35.0): a `W-n` row not yet `passed` that no
   DESIGN row or journal entry shows the owner asking for becomes `dropped YYYY-MM-DD (D-nnn)`,
   that D-row citing rule 38; a `W-n` the text cites keeps its row.
13. Settings (2.22.0; the standard's README "Settings"): step 1 wrote `standard.toml` from this
   repo's old `STANDARD_*` lines; its note below names what moved and any line left to move by
   hand (a make conditional, `+=`, a value built from other variables). Move those by hand,
   then delete every `STANDARD_*` line from the Makefile or justfile; `docs-check` names them
   ("old variables set: ...") until they go, and a hook installed before 2.22.0 passes its old
   values on, so step 9 reinstalls the hooks. `make settings` (or `just settings`) prints what
   differs from the defaults and where from; commit `standard.toml`. In CLAUDE.md, the Session
   close section and the disk rule follow the template: a close-block line with nothing to
   report is left out, the `[close]` settings shorten the rest, and a leftover under
   `[leftovers] report_over` (default 1G) is never mentioned.
14. Plans and handed-over commands (2.23.0; rules 4, 19, 26, 29, 39). A plan's questions are
   asked before it is approved; mid-plan only a serious one (at once when its answer could
   change what other steps build, else after the steps that do not depend on it); nothing at its
   end: the rest goes into the end summary for the next session's planning, and no answer adds a
   step. Read this repo's memory notes (`~/.claude/projects/` plus this repo's absolute path
   with every character but a letter or digit turned into `-`, then `/memory/`) and its
   CLAUDE.md: a note or line that turns "asked at the plan's end" into a batch of questions
   ("built as recommended, asked at plan end", "the summary and the batch of questions come in
   one turn") is dropped or rewritten to the template's rule 26. Check 22 names every `rsync`
   with a deleting flag outside history: drop the flag (copy without deleting; stale files at
   the destination are listed by name for the owner), and a step that copies to another machine
   checks the destination's write permission first. A file that must keep the flag (a test of
   this rule, a `--dry-run` that lists stale files) goes on `[checks] skip` with its `D-nnn`.
   New owner commands go in their own fenced blocks (rule 4); an existing `H-n` changes when it
   is next touched.
15. Commit, then remove this file with `make handoff-done FILE=<its name> SHA=<its sha256 taken at your read of
   it>` (or `just handoff-done <name> <sha256>`), which keeps it if it changed since. The journal entry for
   this upgrade carries a `## Standard feedback` section (template in `docs/journal/TEMPLATE.md`): which
   rule helped, hurt, was never applied. The standard pulls it with `make feedback`; nothing to send. A template kit
   keeps no journal of its own: it sends that section to the standard as a handoff.

## What changed (CHANGELOG <FROM> -> <TO>)
<CHANGES>
