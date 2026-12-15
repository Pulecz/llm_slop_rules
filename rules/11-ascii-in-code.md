# Rule 11: ASCII in code, checked; no invented abbreviations

Code is ASCII, and config files (`.env`, `.ini`, `.cfg`, `.conf`, `.service`, `.toml`, `.json`, `.yaml`)
and their `.example` templates count as code, a template read as the file it becomes. Docs may carry
unicode that means something (a place name, a degree sign, a tool's own symbols); em and en dashes, smart
quotes, ellipses and emoji are discouraged and counted, and `[docs] typography = "fail"` in `standard.toml`
makes them fail (fenced code blocks exempt). Localized UI text lives in a catalog the check does not read
(`.po`, `.ftl`, `.txt`), which code reads by ASCII key, typographic marks as named escapes. A file that must
keep non-ASCII (a real-data fixture, an applied migration) goes on `[code] unicode_files`, each with its
`D-nnn`; captured third-party test data goes on `[checks] skip`.
No invented abbreviations in identifiers or docs. "Land" is never used for a change that arrives, is merged
or ships: "is done", "goes into", "ships in"; a physical landing stays.

## Why
Typographic marks from a model's prose end up in source, config and commands, where they break
parsers and copy-paste. An invented abbreviation saves nothing and costs every reader a guess.

## What happened
- 2026-10-06: em dashes from earlier models were found in source; the first version of the check
  had read no code, and on docs it had done nothing in all 43 adopters.
- 2026-11-06: the owner ruled out "land" for changes, after a handoff that said a fix "lands" in a
  version.

## How it is checked
`docs-check` check 9 fails non-ASCII in tracked code; check 1 counts typography in docs and fails
it under `typography = "fail"`.

## Feedback so far
Helped in 18 projects, hurt in 25, never applied in 2 (2026-12-08).
