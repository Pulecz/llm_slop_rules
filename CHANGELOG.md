# Changelog

Versions follow the private standard this repo is cut from (DESIGN D-004); an entry here says
what the public cut of that version holds.

## [2.27.1] - 2026-12-08
### Added
- All 40 rules, each recommended, one page each under `rules/`; the 15 of 2.26.0 marked tested, rule
  40 (a rewrite starts at an entry gate) on trial.
- `QUESTIONNAIRE.md`: what an adopter's agent explains and asks, all 40 first, else 10 modals of four
  rules.
- `make adopt RULES="2 4 16"` keeps only those rules' blocks in CLAUDE.md and adopts them in
  `standard.toml`.
- The fleet tools: `make status`, `handoff` and `feedback` over `PLAYGROUND`, the folder of your
  projects.
- `templates/REWRITE.md`, copied by hand when a rewrite starts (rule 40).
### Changed
- Published as llm_slop_rules: the stamp adopters get and the settings folder say it; the kit
  accepts the private standard's stamp too.
- The CLAUDE.md template is built from the rule pages.
- `docs-check` fails on template placeholders left in any adopted doc; `make upgrade` refuses tooling
  it cannot verify unless `FORCE=1`; `standard.mk` keeps the project's default goal; the commit-msg
  hook takes its `Reasoning:` labels as bullets too.
- The README's start says every step, `git init` first, with a table of what each adopted file is
  for; the selftest replays it (case 62).

## [2.26.0] - 2026-12-08
### Added
- The public cut: rules 2, 4, 16, 19, 21, 24, 25, 26, 29, 30, 31, 33, 35, 36 and 38, one page each
  under `rules/`, and the kit that runs them: `make adopt` and `upgrade`, `docs-check` with
  `standard.toml` adopting those rules, the hooks, `make progress`, the plan timing tool, the
  plan-progress mod and the move-project tool for Claude Code, and the kit's selftest.
