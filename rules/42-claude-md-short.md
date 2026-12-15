# Rule 42: CLAUDE.md holds what every request needs, and stays small

Trial. Claude Code sends CLAUDE.md with every request, so it carries only what each one needs: the read
order, the self-test, the project's hard rules one line each with the reason as an id, one line per rule of
the standard, the test command, the layout. Everything else lives in the doc that owns it (DESIGN for
decisions, README for usage, a `docs/` file for procedures, `docs/rules.md` for the standard's rule texts),
and CLAUDE.md points there in a line. Such a doc is never `@`-imported and never put under `.claude/rules/`
without a `paths` field: either loads it into every request. Size is bytes, what the tokens follow, never
lines: its lines may run long, and the prose width does not apply to it. `docs-check` notes a CLAUDE.md over
`[docs] claude_bytes` (12000 by default) and fails one over twice that (check 23).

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
- 2026-12-08, the first project to apply it: its CLAUDE.md went from 476 lines and 38 KB to 119 lines
  and 9 KB. The 120-line limit of 2.29.0 then failed at 121 lines the human had accepted, and fought
  the 128-column prose width: six rewrap rounds for the last 8 lines, two code spans broken across
  lines. The human: "less claude.md is fine, even if it's longer lines, no need to go crazy with
  strict max length and max lines, that is more a blocker then helper".

## How it is checked
`docs-check` check 23 notes a CLAUDE.md over `[docs] claude_bytes` in `standard.toml` (12000 bytes by
default, about 3,000 tokens) and fails one over twice that, naming its size. The kit's own template
is under 6000 bytes: one line per rule, the full texts in `docs/rules.md`, which adopt writes and
upgrade rewrites.

## Feedback so far
New in 2.29.0; measured in bytes since 2.30.0, from the report above.
