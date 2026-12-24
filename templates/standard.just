# SPDX-License-Identifier: GPL-3.0-or-later
# standard.just - llm_slop_rules recipes for repos driven by just (Rust per the
# pkgbuild skill). Add `import 'standard.just'` to the project justfile; the project's own
# default recipe (`help`) stays. `docs-check` reads docs only and finishes in under a
# second; chain it into your own `verify`, never chain code checks into it.
# Settings live in `standard.toml` (2.22.0, README "Settings"): the width, typography, skip
# list, code files that keep their unicode, fork base, commit address, tier 1 bound, the close
# block, the space notes; the audit tool's checkout in the owner's global file. `just settings`
# prints what differs from the defaults. The STANDARD_* variables before 2.22.0 still count when
# the project justfile sets them (after standard.toml, with a note), and `just hook` passes them on;
# empty, they count as unset.
# The fast pass is auditer's, a separate audit tool (rule 17; its Python package is named
# fuguhiki): the hook runs it when `[auditer] path` in the global settings file names a
# checkout, and says it skipped it otherwise.

STANDARD_SKIP := env("STANDARD_SKIP", "")
STANDARD_WIDTH := env("STANDARD_WIDTH", "")
STANDARD_TYPOGRAPHY := env("STANDARD_TYPOGRAPHY", "")
STANDARD_CODE_UNICODE := env("STANDARD_CODE_UNICODE", "")
STANDARD_COMMIT_EMAIL := env("STANDARD_COMMIT_EMAIL", "")
STANDARD_TIER1_FILES := env("STANDARD_TIER1_FILES", "")
STANDARD_TIER1_LINES := env("STANDARD_TIER1_LINES", "")
STANDARD_FORK_BASE := env("STANDARD_FORK_BASE", "")
_STANDARD_OLD1 := "STANDARD_SKIP='" + STANDARD_SKIP + "' STANDARD_WIDTH='" + STANDARD_WIDTH + "'"
_STANDARD_OLD2 := " STANDARD_TYPOGRAPHY='" + STANDARD_TYPOGRAPHY + "' STANDARD_CODE_UNICODE='" + STANDARD_CODE_UNICODE + "'"
_STANDARD_OLD3 := " STANDARD_COMMIT_EMAIL='" + STANDARD_COMMIT_EMAIL + "' STANDARD_FORK_BASE='" + STANDARD_FORK_BASE + "'"
_STANDARD_OLD4 := " STANDARD_TIER1_FILES='" + STANDARD_TIER1_FILES + "' STANDARD_TIER1_LINES='" + STANDARD_TIER1_LINES + "'"
_STANDARD_OLD := _STANDARD_OLD1 + _STANDARD_OLD2 + _STANDARD_OLD3 + _STANDARD_OLD4
STANDARD_OLD := trim(replace_regex(_STANDARD_OLD, "STANDARD_[A-Z0-9_]+='' *", ""))

# docs consistency per llm_slop_rules; docs only, fails loudly
docs-check:
    {{STANDARD_OLD}} sh scripts/check-standard.sh

# remove an applied handoff: just handoff-done <name> <its sha256 at the read applied from>; a changed file is kept
handoff-done FILE="" SHA="":
    sh scripts/check-standard.sh --handoff-done {{quote(FILE)}} {{quote(SHA)}}

# for the start of a session: decisions, open questions, open work, the owner's queue, the journal's pages
start:
    sh scripts/check-standard.sh --start

# how far the project is: TASKS rows by heading and in total, what waits, what no row covers yet
progress:
    sh scripts/check-standard.sh --progress

# the standard's settings that differ from the defaults, and where each came from
settings:
    {{STANDARD_OLD}} sh scripts/check-standard.sh --settings

# print an optional memory cap for Claude Code's sessions, worked out for this PC; writes nothing (rule 35)
memory-cap:
    sh scripts/check-standard.sh --memory-cap

# install pre-commit (docs-check, fast pass) and commit-msg (tier 1 bound) hooks; again: accept changed scripts
hook:
    {{STANDARD_OLD}} sh scripts/check-standard.sh --hook just

# the audit tool's fast pass over the staged index (rule 17); needs [auditer] path
fast-pass:
    #!/bin/sh
    a=$(sh scripts/check-standard.sh --setting auditer.path) || exit 1
    test -n "$a" || { echo "fast-pass: set [auditer] path in the global file first (README \"Settings\")" >&2; exit 1; }
    test -d "$a/fuguhiki" || { echo "fast-pass: [auditer] path is $a, which holds no fuguhiki/" >&2; exit 1; }
    PYTHONPATH="$a" python -P -m fuguhiki own fast --repo .
