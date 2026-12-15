# 0006 - The seventh cut, 2.32.0: one text per rule, a handoff removed at its hash

- **Date:** 2026-12-15
- **Commits:** this commit
- **Tier:** 2
- **Decisions:** D-025

## What + why
A rule's text lived in two places here, the page and `templates/rules.md`, and in two more in the private
standard; they had drifted both ways. The private standard merged them into one block per rule, and this cut
writes every page's title and text above `## Why` from that block. The public `templates/rules.md` is now the
same file as the private one, with this repo's name. The Why, What happened, How it is checked and Feedback
sections stay as written here; each page's Why was read against its new text.

Rule 24 gains a clause and the kit a target: a session that continued after a compaction applied the copy of a
handoff the compaction had re-attached, while the file on disk had been rewritten with new asks, and removed the
file. `make handoff-done FILE= SHA=` removes a handoff only while its sha256 is the one taken at the read; the
page's What happened and How it is checked say so.

## Key files walked
- `rules/*.md` - the text above `## Why`, every page.
- `rules/23-upgrades-as-handoffs.md`, `rules/24-handoffs.md` - What happened, How it is checked.
- `templates/rules.md`, `templates/CLAUDE.md`, `templates/check-standard.sh`, `templates/standard.mk`,
  `templates/standard.just`, `templates/handoff*.md`.

## Assumptions + risks
- **Assumed:** a session takes the sha256 before it reads the handoff. **Would break if:** a session hashes after
  applying from a stale copy; the target then passes, and only the rule's order guards it. **DESIGN bet:** D-025.

## How to verify
`make check` and `make selftest`; in an adopted repo, `make handoff-done` on a handoff changed after its hash is
refused.
