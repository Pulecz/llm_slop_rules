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

# how far the project is: TASKS rows by heading and in total, what waits, what no row covers yet
progress:
    sh scripts/check-standard.sh --progress

# the standard's settings that differ from the defaults, and where each came from
settings:
    {{STANDARD_OLD}} sh scripts/check-standard.sh --settings

# install pre-commit (docs-check, fast pass) and commit-msg (tier 1 bound) hooks; refuses if one exists
hook:
    #!/bin/sh
    git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "hook: not a git work tree" >&2; exit 1; }
    hooks=$(git rev-parse --git-path hooks); sub=./$(git rev-parse --show-prefix); mkdir -p "$hooks"
    for h in pre-commit commit-msg; do
        test ! -e "$hooks/$h" || { echo "hook: $hooks/$h exists, merge by hand" >&2; exit 1; }
    done
    fix='case "${GIT_INDEX_FILE:-/}" in /*) ;; *) GIT_INDEX_FILE=$PWD/$GIT_INDEX_FILE; export GIT_INDEX_FILE ;; esac'
    old="{{STANDARD_OLD}}"
    printf '#!/bin/sh\n# llm_slop_rules docs-check (installed by just hook); git runs hooks from the repo root\n%s\n' \
        "$fix" > "$hooks/pre-commit"
    printf "[ -f '%sscripts/check-standard.sh' ] || exit 0\ncd '%s' || exit 1\n" "$sub" "$sub" >> "$hooks/pre-commit"
    printf '%s\n' "${old:+$old }sh scripts/check-standard.sh || exit \$?" \
        "e=\$(${old:+$old }sh scripts/check-standard.sh --setting commits.email) || exit 1" >> "$hooks/pre-commit"
    printf '%s\n' 'if [ -n "$e" ]; then' \
        '    [ "$(git config user.email)" = "$e" ] || { echo "pre-commit: commit as $e" >&2; exit 1; }' \
        '    [ "$(date +%z)" = "+0000" ] || { echo "pre-commit: commit with TZ=UTC" >&2; exit 1; }' 'fi' \
        'a=$(sh scripts/check-standard.sh --setting auditer.path) || exit 1' \
        'if [ -z "$a" ]; then echo "pre-commit: fast pass skipped ([auditer] path unset; README \"Settings\")" >&2' \
        'elif [ -d "$a/fuguhiki" ]; then PYTHONPATH="$a" python -P -m fuguhiki own fast --repo . || exit $?' \
        'else echo "pre-commit: [auditer] path is $a, which holds no fuguhiki/" >&2; exit 1; fi' \
        >> "$hooks/pre-commit"
    printf '#!/bin/sh\n# llm_slop_rules tier 1 bound (installed by just hook)\n%s\n' "$fix" > "$hooks/commit-msg"
    printf "[ -f '%sscripts/commit-msg.sh' ] || exit 0\n" "$sub" >> "$hooks/commit-msg"
    printf 'case "$1" in /*) msg=$1 ;; *) msg=$PWD/$1 ;; esac\n' >> "$hooks/commit-msg"
    printf "cd '%s' && exec %ssh scripts/commit-msg.sh \"\$msg\"\n" "$sub" "${old:+env $old }" >> "$hooks/commit-msg"
    chmod +x "$hooks/pre-commit" "$hooks/commit-msg" && echo "hook: installed pre-commit and commit-msg in $hooks"

# the audit tool's fast pass over the staged index (rule 17); needs [auditer] path
fast-pass:
    #!/bin/sh
    a=$(sh scripts/check-standard.sh --setting auditer.path) || exit 1
    test -n "$a" || { echo "fast-pass: set [auditer] path in the global file first (README \"Settings\")" >&2; exit 1; }
    test -d "$a/fuguhiki" || { echo "fast-pass: [auditer] path is $a, which holds no fuguhiki/" >&2; exit 1; }
    PYTHONPATH="$a" python -P -m fuguhiki own fast --repo .
