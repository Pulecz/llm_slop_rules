# Contributing to <project>

<project> was vibecoded: <public name> had it written by LLMs (see the README's first block).
<public name> and the models are the whole team, and every session costs money. Read this
before you open anything.

## Expectations
- No response time is promised; an issue may wait weeks, and a PR may be closed unreviewed.
  Nothing here is a support contract.
- Replies are <public name>'s own words: an LLM drafts and checks the facts, <public name>
  writes the final.
- Every outside PR is first reviewed by an automated check that runs nothing, before an LLM
  session reads it or anyone builds it.
- Supported: Arch Linux. Other platforms only where `DESIGN.md` has a decision for them.

## Issues
<!-- One place: keep one of the next two items, by the project's decision "where issues go". -->
- Report on GitHub (<GitHub URL>/issues). Send a change as a pull request there.
- Report with the form on <the project's own git host> (<issue form URL>), no account needed; a
  reply shows on the issue's page. Send a small change as a patch in the same form, a bigger one
  as `git request-pull` text. The copy on GitHub takes neither.
- One problem per issue: what you did, what happened, what you expected, `<version command>`,
  your Arch version, and <platform details>.
- Written with an LLM? Say so, and check that it is true before you send it.
- A security problem: read `SECURITY.md` before you report it; it may ask for a private report.
- Before a PR, claim the issue ("working on this"); one PR per issue.

## Pull requests: the baseline for everyone, human or agent
A PR is merged as written only when it has all of these:
1. Tests: `<test command>` passes, new logic comes with tests, and the PR names the tests run.
2. Benchmarks: a speed, memory or size claim shows `<bench command>` numbers before and after.
3. How it was tested: what you tried by hand, on which Arch and hardware.
4. The issue: `Fixes #NN`, and why this fix.
5. Origin and licence: your own work or the source named, compatible with <licence>; every
   commit signed off (`git commit -s`, the Developer Certificate of Origin).

Quality decides, not who wrote it. If another PR for the same issue does better, yours is
linked to it and you may add commits there. Nothing is merged automatically.

## Working with an LLM or a coding agent
Your agent follows llm_slop_rules, like <public name>'s own sessions: point it at
`AGENTS.md`.
On top of the baseline: `Reasoning:` and `Tier:` in commit bodies, a journal entry for tier 2
and up, and a `Co-Authored-By:` trailer naming the model. It proposes decisions in the PR text;
<public name> rules them.

## Carrying it on in a fork
<project> is <licence>, so your fork stays free. `CLAUDE.md`, `DESIGN.md` and the journals tell
your agent why every part is the way it is. Put your own name in the credit and keep the first
block's warning.

## Credit
Merged contributors are named in the README's first block (up to three) or in `AUTHORS`, read
from the commit authors and the `Co-Authored-By` trailers, with how they worked: by hand, or
with which model.
