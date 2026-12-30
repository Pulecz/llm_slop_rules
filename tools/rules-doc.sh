#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# rules-doc.sh: an adopter's docs/rules.md, the full text of the rules it adopted (2.29.0: CLAUDE.md keeps one line
# per rule, rule 42, and the text moved here, read when a rule's work comes up instead of with every request).
#   sh tools/rules-doc.sh --verify <file>                    exit 0 unedited, 1 edited, 2 no sum line (not ours)
#   sh tools/rules-doc.sh <file> <code|research> <standard.toml>   write <file> from templates/rules.md
# The written file has the version stamped in, the code-profile blocks dropped for research, the rules that
# standard.toml's `adopted = [..]` does not list dropped (none listed: every rule), and a last line
# `<!-- sum: <sha256 of the lines above> -->` that `make upgrade` checks before it rewrites the file.
set -eu
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
HERE=$(cd "$(dirname "$0")/.." && pwd)
sumof() { sha256sum | cut -d' ' -f1; }

if [ "${1:-}" = --verify ]; then
    grep -q '^<!-- sum: [0-9a-f]* -->$' "$2" || exit 2
    last=$(tail -n 1 "$2")
    case $last in '<!-- sum: '*' -->') ;; *) exit 1 ;; esac # lines added after the sum: edited
    want=${last#'<!-- sum: '}
    want=${want%' -->'}
    [ "$(sed '$d' "$2" | sumof)" = "$want" ] || exit 1
    exit 0
fi

out=$1
profile=$2
toml=$3
case $profile in code | research) ;; *) say "rules-doc: profile is code or research, not $profile" >&2; exit 2 ;; esac
rules=
[ ! -f "$toml" ] || rules=$(sed -n 's/^adopted *= *\[\(.*\)\].*/\1/p' "$toml" | tr ',' ' ' | tr -s ' ')
# An opt-in rule (2.33.0, D-025: its block inside `<!-- optin -->`) is written only when `[rules] opt_in` lists it,
# or says "all"; the default adopt never carries one.
optin=
[ ! -f "$toml" ] || optin=$(sed -n -e 's/^opt_in *= *\[\(.*\)\].*/\1/p' -e 's/^opt_in *= *"\(all\)".*/\1/p' "$toml" \
    | tr ',' ' ' | tr -s ' ')
keep=1
[ "$profile" = code ] || keep=0
[ ! -L "$out" ] || { say "rules-doc: $out is a link; the file is written there, never through one" >&2; exit 1; }
mkdir -p "$(dirname "$out")"
n=$(mktemp) # never a fixed name beside the file: a link can stand at one (2.39.0)
trap 'rm -f "$n"' EXIT
awk -v keep="$keep" -v rules=" $rules " -v optin=" $optin " -v version="$(cat "$HERE/VERSION")" '
    { gsub(/<STANDARD_VERSION>/, version) }
    /^<!-- profile:code -->$/ { skip = !keep; next }
    /^<!-- \/profile -->$/ { skip = 0; next }
    skip { next }
    /^<!-- optin -->$/ { oin = 1; next }
    /^<!-- \/optin -->$/ { oin = 0; next }
    /^<!-- rule:[0-9]+ -->$/ { n = substr($0, 11) + 0; drop = rules !~ /[0-9]/ ? 0 : index(rules, " " n " ") == 0
        if (oin && index(optin, " " n " ") == 0 && index(optin, " all ") == 0) drop = 1 }
    drop { if ($0 == "<!-- /rule -->") drop = 0; next }
    $0 == "" && blank { next }
    { blank = $0 == ""; print }' "$HERE/templates/rules.md" > "$n"
printf '<!-- sum: %s -->\n' "$(sumof < "$n")" >> "$n"
cat "$n" > "$out"
