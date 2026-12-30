# Handoff: llm_slop_rules adoption -> <TO> (<DATE>)

Urgency: whenever
Base: <BASE> (the standard's commit this file was written from).

<!-- claude -->
From `<STANDARD>`. This repo has a CLAUDE.md with no `Standard:` line, and it is past the trigger in
`<STANDARD>/README.md` "Who adopts, and when" (a DESIGN.md, or 50 owner prompts with code in the
tree); `make status` there read: <WHY>.
<!-- /claude -->
<!-- noclaude -->
From `<STANDARD>`. This repo has a DESIGN.md and no CLAUDE.md, which puts it past the trigger in
`<STANDARD>/README.md` "Who adopts, and when" (a DESIGN.md, or 50 owner prompts with code in the
tree); `make status` there read: <WHY>. `make adopt` below writes its CLAUDE.md.
<!-- /noclaude -->
Take its sha256 and read it from disk (no copy in context counts), adopt the standard as below,
commit the result (body `Reasoning:`, `Tier: 2`), remove this file as step 7 says. Untracked on purpose;
never block on it; never delete it unapplied.
Written by `make handoff` there. The owner may keep a repo bare on purpose: `standard = "none"` in
its `reeve.toml` stops these handoffs (README "Who adopts, and when", Opt-out); only the owner sets it.

## Steps
<!-- existing -->
1. Read every doc and the code; write the honest critique first (what is real, what is claimed,
   what was never validated). Then `git tag vX.Y-prototype` on the untouched tree.
2. Copy the kit: `make -C <STANDARD> adopt MERGE=1 DEST=$PWD` (add `PROFILE=research` if this repo
   produces documents, not software). A file this repo already has gets the kit's version beside
   it as `<name>.standard`: merge it by hand (this repo's content stays, the kit's sections and
   rules come in, the `Standard:` line of `CLAUDE.md.standard` with them), then delete the
   `.standard` file. A TASKS.md that is a phase log (finished work, not a queue) moves to
   `docs/HISTORY.md`, which `docs-check` does not read; TASKS.md starts again from the kit.
3. Write DESIGN.md against the code: every block tagged KEEP / RETHINK / UNVALIDATED / REJECTED,
   with a numbered defect list (ids `Dn`, each with evidence, rule 19).
4. Journal entry 0000: a package-by-package review in plain language. A POSTMORTEM entry if the
   history warrants it. Seed TASKS from the defect list and the risk register; fix nothing
   silently (README "Adopting in an EXISTING codebase").
<!-- /existing -->
<!-- new -->
1. This repo has no code yet: README "Adopting in a NEW project" applies. Read it, and this
   repo's own docs.
2. Copy the kit: `make -C <STANDARD> adopt MERGE=1 DEST=$PWD` (add `PROFILE=research` if this repo
   produces documents, not software). A file this repo already has gets the kit's version beside
   it as `<name>.standard`: merge it by hand (this repo's content stays, the kit's sections and
   rules come in, the `Standard:` line of `CLAUDE.md.standard` with them), then delete the
   `.standard` file.
3. Fill the `<...>` placeholders in CLAUDE.md and DESIGN sections 1-3 with the owner (why,
   ecosystem place, real constraints); answers go in the open questions ledger, every ruling
   becomes a `D-nnn`.
4. Seed the risk register; each risk names a spike, and the spikes that block the first code are
   marked. Journal entry 0000 records the adoption; app code comes after the blocking spikes.
<!-- /new -->
5. Add `include standard.mk` (or `import 'standard.just'`) to the build file, as `make adopt`
   printed, in a Makefile above the first `$(shell ...)`, then run `make docs-check` (or `just docs-check`)
   and fix what it reports.
6. <CLASS>
7. Commit, then remove this file with `make handoff-done FILE=<its name> SHA=<its sha256 taken at your read of
   it>` (or `just handoff-done <name> <sha256>`), which keeps it if it changed since. Journal entry 0000
   carries a `## Standard feedback` section (template in `docs/journal/TEMPLATE.md`): which rule helped,
   hurt, was never applied. The standard pulls it with `make feedback`; nothing to send.
