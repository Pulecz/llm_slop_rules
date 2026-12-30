# 0020 - A README of one page, and links to the related projects

- **Date:** 2026-12-30
- **Commits:** this commit
- **Tier:** 1 (documents only)
- **Decisions:** D-046
- **Done when:** a stranger sees on the first screen what the kit does, and every sentence of the old page is still somewhere.

## What + why
- **The page had 320 lines,** more than half of them reference: every setting, every profile, every package manager. Who came to
  see what this is had to read past them.
- **It begins with a sample now.** A made-up project got the light version; a task cited a decision that did not exist, and the
  commit stopped. The two outputs are from that run, the second one shortened.
- **What moved, moved word for word** to `docs/adopting.md` and `docs/measured.md`. A script compared the sentences. Written new
  are only the list of what is different here and the summary of the cost.
- **The scripts still say `README "Settings"`.** They are the same files as in the private standard, whose README has that
  section. The README here answers with a table of these names.
- **The four related projects** have the same table on their pages. "To be released: reeve" is gone: a name without a page is no
  link.

## Key files walked
- `README.md`, `docs/adopting.md`, `docs/measured.md`.
- `QUESTIONNAIRE.md`: the agent reads all three now.

## Assumptions + risks
- **Assumed:** nobody links to the old sections; the repo is some hours old. **Would break if:** a link from outside names one.
- **Against it:** the sample is a copy. When the message of the check changes, nothing here notices.

## How to verify
`make check`. In an empty git repo: `make adopt DEST=<it> PROFILE=light`, a row in `TASKS.md` that cites D-002, `git commit`.
