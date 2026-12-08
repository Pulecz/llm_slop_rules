# Rule 42: CLAUDE.md holds what every request needs, in 120 lines or fewer

Trial. Claude Code sends CLAUDE.md with every request, so it carries only what each one needs: the
read order, the self-test, the project's hard rules one line each with the reason as an id, one line
per rule of this standard, the test command, the layout. Everything else lives in the doc that owns
it (DESIGN for decisions, README for usage, a `docs/` file for procedures, `docs/rules.md` for this
standard's rule texts), and CLAUDE.md points there in a line. Such a doc is never imported into
CLAUDE.md with `@` and never put under `.claude/rules/` without a `paths` field: either loads it into
every request.

## Why
What CLAUDE.md holds is paid for on every request, in tokens and in attention: a long file is
followed less reliably. Text read once per task belongs where the task can find it.

## What happened
- 2026-12-08: the owner's walk through this kit adopted it into an empty project and got a
  CLAUDE.md of 458 lines and 32.8 KB, 400 of them the rules' text ("why not keep it to 120? CLAUDE.md
  is read every time").
- Anthropic's memory documentation sets under 200 lines per CLAUDE.md for the same reason, context
  and adherence, and says imported files and `.claude/rules/` files without `paths` load into every
  session.

## How it is checked
`docs-check` check 23 fails a CLAUDE.md over 120 lines and names its length. Since 2.29.0 the kit's
own template is under 100 lines: one line per rule, the full texts in `docs/rules.md`, which adopt
writes and upgrade rewrites.

## Feedback so far
New in 2.29.0; no reports yet.
