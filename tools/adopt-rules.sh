#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# adopt-rules.sh: the RULES= part of `make adopt` (2.27.0).
#   sh tools/adopt-rules.sh --check [N ...]                 exit 1 on a wrong rule number, writes nothing
#   sh tools/adopt-rules.sh <CLAUDE.md> <standard.toml> [N ...]
# With rule numbers, CLAUDE.md keeps only those rules' lines (and any `<!-- rule:N -->` block) and standard.toml's
# [rules] adopted lists them. Without (or `all`), every rule stays. The markers go either way. An empty
# CLAUDE.md path (ONLY=tooling) leaves CLAUDE.md alone.
set -eu
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
max=$(sed -n 's/^RULES_MAX=//p' "$(dirname "$0")/../templates/check-standard.sh")

check() {
    for r in "$@"; do
        [ "$r" = all ] && continue
        case $r in
            '' | *[!0-9]*) say "adopt: RULES is rule numbers separated by spaces (RULES=\"2 4 16\"), not $r" >&2; exit 1 ;;
        esac
        [ "$r" -ge 1 ] && [ "$r" -le "$max" ] \
            || { say "adopt: rule $r is not a rule of this standard (1 to $max)" >&2; exit 1; }
    done
}

if [ "${1:-}" = --check ]; then
    shift
    check "$@"
    exit 0
fi
claude=$1
toml=$2
shift 2
check "$@"
rules=
[ $# -eq 0 ] || rules=$(printf '%s\n' "$@" | grep -v '^all$' | sort -n -u | tr '\n' ' ')

# A kept rule that leans on one left out (2.29.0, a stranger's run kept 5 without 15 and 28 without 18): a note,
# never a refusal. Each line: the rule, the one it leans on, what it takes from it.
if [ -n "$rules" ]; then
    while read -r a b why; do
        case " $rules" in *" $a "*) case " $rules" in *" $b "*) ;; *)
            say "adopt: note: rule $a leans on rule $b, which RULES leaves out: $why; add $b, or keep $a knowing it" ;;
        esac ;; esac
    done <<'EOF'
5 15 its journal entry is for tier 2 and 3 changes, and the tiers are rule 15's
28 18 a failure written down is named on the close block's Failures line, rule 18's
EOF
fi

n=$(mktemp) # never a fixed name beside the file: a link can stand at one (2.39.0)
trap 'rm -f "$n"' EXIT
if [ -n "$claude" ]; then
    awk -v rules=" $rules" '
        /^<!-- rule:[0-9]+ -->$/ { n = substr($0, 11) + 0; drop = rules != " " && index(rules, " " n " ") == 0; next }
        /^<!-- \/rule -->$/ { drop = 0; next }
        drop { next }
        # 2.29.0: CLAUDE.md names a rule in one line, `- **N.** <title>.`, continued by indented lines.
        /^- \*\*[0-9]+\.\*\* / { n = substr($0, 5) + 0; one = rules != " " && index(rules, " " n " ") == 0 }
        one && /^- \*\*[0-9]+\.\*\* / { next }
        one && /^  / { next }
        { one = 0 }
        $0 == "" && blank { next }
        { blank = $0 == ""; print }' "$claude" > "$n"
    cat "$n" > "$claude"
fi

if [ -n "$rules" ]; then
    list=$(printf '%s' "$rules" | sed 's/ $//; s/ /, /g')
    grep -q '^# adopted = "all"$' "$toml" || { say "adopt: $toml has no '# adopted = \"all\"' line to set" >&2; exit 1; }
    # No sed -i: BSD sed reads the script as a backup suffix (2.31.0, an adopter on macOS); cat keeps the inode.
    sed "s/^# adopted = \"all\"\$/adopted = [$list]/" "$toml" > "$n" && cat "$n" > "$toml"
    grep -q '^adopted = \[' "$toml" || { say "adopt: the adopted list was not written to $toml" >&2; exit 1; }
    say "adopt: rules $list adopted: CLAUDE.md keeps their lines, docs/rules.md their text, $toml lists them"
fi
