# Contributing to llm_slop_rules

llm_slop_rules was vibecoded: pulec had it written by LLMs (see the README's first
block). pulec and the models are the whole team, and every session costs money. Read this
before you open anything.

## Expectations
- No response time is promised; an issue may wait weeks, and a PR may be closed unreviewed.
  Nothing here is a support contract.
- Replies are pulec's own words: an LLM drafts and checks the facts, pulec
  writes the final.
- Every outside PR is first reviewed by an automated check that runs nothing, before an LLM
  session reads it or anyone builds it.
- Supported: Arch Linux. Other platforms only where `DESIGN.md` has a decision for them.

## Issues
- Feedback on a rule is the most useful issue: which rule, whether it helped, hurt or never
  applied in your project, and one line on what happened. The rules here were kept or dropped on
  exactly such lines.
- Report on zabagit: https://git.pulec.foo/llm_slop_rules/issue-new.html. GitHub holds a mirror only: an issue
  opened there is read, and one that is accepted is copied to zabagit by hand; a pull request there is merged on zabagit,
  your commits kept, and shows as merged when the mirror follows.
- One problem per issue: what you did, what happened, what you expected, `cat VERSION` in your
  clone (or the `Standard:` line of your CLAUDE.md), your Arch version, and your agent and its
  version (Claude Code, Codex, ...).
- Written with an LLM? Say so, and check that it is true before you send it.
- A security problem: read `SECURITY.md` before you report it; it may ask for a private report.
- Before a PR, claim the issue ("working on this"); one PR per issue.

## Pull requests: the baseline for everyone, human or agent
A PR is merged as written only when it has all of these:
1. Tests: `make selftest` passes, new logic comes with tests, and the PR names the tests run.
2. How it was tested: what you tried by hand, on which Arch and hardware.
3. The issue: `Fixes #NN`, and why this fix.
4. Origin and licence: your own work or the source named, compatible with GPL-3.0-or-later; every
   commit signed off (`git commit -s`, the Developer Certificate of Origin).

Quality decides, not who wrote it. If another PR for the same issue does better, yours is
linked to it and you may add commits there. Nothing is merged automatically.

## Working with an LLM or a coding agent
Your agent follows llm_slop_rules, like pulec's own sessions: point it at
`AGENTS.md`.
On top of the baseline: `Reasoning:` and `Tier:` in commit bodies, a journal entry for tier 2
and up, and a `Co-Authored-By:` trailer naming the model. It proposes decisions in the PR text;
pulec rules them.

## Carrying it on in a fork
llm_slop_rules is GPL-3.0-or-later, so your fork stays free. `CLAUDE.md`, `DESIGN.md` and the journals tell
your agent why every part is the way it is. Put your own name in the credit and keep the first
block's warning.

## Credit
Merged contributors are named in the README's first block (up to three) or in `AUTHORS`, read
from the commit authors and the `Co-Authored-By` trailers, with how they worked: by hand, or
with which model.
