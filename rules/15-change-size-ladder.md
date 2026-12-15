# Rule 15: the change-size ladder

Every change has a tier, proposed by the session, ruled by the owner and named in the commit body
(`Tier: 1`):
- Tier 1, trivial (a typo, a rename, a comment, a one-line fix): a commit with its reasoning, no journal
  entry. At most 3 files and 50 changed lines outside `*.md` (`[commits] tier1_files` and `tier1_lines` in
  `standard.toml`); more is tier 2 or two commits, and the commit-msg hook enforces it. A whitespace-only
  change (a formatter run: `git diff --cached -w --ignore-blank-lines` is empty) is tier 1 at any size, and
  so are the kit's own files (`standard.mk`, `standard.just`, `standard.toml`, `scripts/check-standard.sh`,
  `scripts/commit-msg.sh`).
- Tier 2, a feature or a chunk of work: a `done when` line agreed before code, a DESIGN section (rule 2),
  a journal entry with its ledger (rule 5).
- Tier 3, risky (a new subsystem, a path through real data, a speed or hardware claim, anything the risk
  register names): a spike that passed, first (rule 2).

A repo of documents (`PROFILE=research`) has tiers 1 and 2 only.

## Why
Without a size, every change gets the same ceremony: too much for a typo, too little for a new
subsystem.

## What happened
- 2026-10-06, across the adopters: 82 of 423 `Tier: 1` commits were over the bound; tier 1 had
  become "skip the journal".
- 2026-10-07: the bound refused a six-file formatter run, which was split in two to fit;
  whitespace-only changes have been exempt since.

## How it is checked
The commit-msg hook (`make hook`) refuses a `Tier: 1` commit over the bound.

## Feedback so far
Helped in 16 projects, hurt in 23, never applied in 3 (2026-12-08).
