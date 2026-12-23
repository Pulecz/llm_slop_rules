# 0012 - The thirteenth cut, 2.38.0: release-check is a program in Rust

- **Date:** 2026-12-23
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-035

## What + why
- `release-check` reads everything a project's history ever held and looks for your private words. It did that with awk programs
  inside a shell script, at 3 to 4 MB a second. It is one program now, compared with the old one line by line on ten projects
  before the old one went: 7,000 lines, no difference.
- It joins all private words into one pattern and runs that over a whole file. Only a line the pattern touches gets the exact
  question: does the word stand alone, is it part of a longer public name.
- Nothing of the history is written to disk, but for pictures and songs, a few at a time, for `exiftool`.
- New: three options for hooks (`--staged`, `--only`, `--rev`), a check of where the project's settings come from, a list of old
  claims for the read-through, a note about films nobody can pause.

## Key files walked
- `release/release-check/src/main.rs` (the options, the order of the checks), `names.rs` (the private words, the only file that
  knows them), `private.rs` (the history), `wording.rs`, `metadata.rs`, `gate.rs`, `settings.rs`.
- `release/scripts/release-check`: builds the program when its source is newer, then starts it at the lowest priority.
- `release/scripts/scrub-history`: the drop list's row for a commit message.

## Assumptions + risks
- **Assumed:** who makes a project public with these tools can install `cargo`. **Would break if:** they cannot; the first run
  says so and stops, and nothing passes unseen.
- **Assumed:** a file with a NUL byte in it is no text. A private word in a UTF-16 file is not found; the file is listed as a
  binary for you to look at.

## How to verify
`make -C release test`, with a fault planted in each check beforehand if you doubt the tests; `make check`; `make selftest`.
