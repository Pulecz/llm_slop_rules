#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# migrate-settings.sh <repo> <template> - `make upgrade`'s settings step (2.22.0, README "Settings").
# Reads the STANDARD_* assignments in the repo's build files (Makefile, makefile, GNUmakefile,
# justfile, Justfile) and, when the repo has no standard.toml, writes one from the template with each
# value found set in place of its commented default. A repo that has standard.toml keeps it as it is;
# the assignments found are listed. A form not read for certain is left out and printed with its
# file:line for the session to move by hand: a make conditional around it, `+=` or `!=`, a value built
# from other variables, a just expression other than a quoted string or env("X", "<value>"), a
# variable set twice, a value the setting does not take. A make line ending in a backslash goes on
# the next line, as make reads it (2.22.0: all three lines a fleet run left were such lists); the
# first line's number is the one printed. An empty value is nothing to move. A line over 10,000 bytes, all it goes on with
# counted, is left for the session too, and no more of it is kept: joined again with each further line, a file of a megabyte
# took minutes (2.44.1, auditer's review). The build
# files are never edited: the session deletes the old lines (docs-check notes them until then).
# Prints what it did; exit 0, 1 on a missing repo or template.
set -u
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
DEST=$1; TPL=$2
[ -d "$DEST" ] && [ -f "$TPL" ] || { echo "migrate-settings: usage: migrate-settings.sh <repo> <template>" >&2; exit 1; }
# A build file counts once, under the name the directory lists: on a case-insensitive disk (macOS's APFS and HFS+
# by default) `Makefile` and `makefile` both test true for one file, which was counted twice, "set 2 times", and
# left for the session (2.31.0, two adopters on macOS). A second name for a file already taken (a link) is
# skipped too.
files=""; listed=$(ls -a "$DEST")
for b in Makefile makefile GNUmakefile justfile Justfile; do
    [ -f "$DEST/$b" ] && printf '%s\n' "$listed" | grep -qxF "$b" || continue
    for t in $files; do [ "$DEST/$b" -ef "$DEST/$t" ] && continue 2; done
    files="$files $b"
done
found=$( [ -n "$files" ] && cd "$DEST" && awk '
    function trim(s,    k) { # as in check-standard.sh, which says why
        sub(/^[ \t]+/, "", s)
        for (k = 4096; k >= 1 && s ~ /[ \t]$/; k = int(k / 2))
            while (substr(s, length(s) - k + 1) ~ /^[ \t]+$/) s = substr(s, 1, length(s) - k)
        return s }
    function also(list, x, by) { # a list that is printed: what comes after 300 bytes is three dots
        if (list == "") return x
        return length(list) <= 300 ? list by x : list ~ /[.][.][.]$/ ? list : list by "..." }
    function odd(v, w, why) { ODD[v] = also(ODD[v], w " (" why ")", "; ") }
    BEGIN {
        n = split("SKIP checks.skip list|WIDTH docs.width int|TYPOGRAPHY docs.typography enum|" \
            "CODE_UNICODE code.unicode_files list|COMMIT_EMAIL commits.email str|FORK_BASE code.fork_base str|" \
            "TIER1_FILES commits.tier1_files int|TIER1_LINES commits.tier1_lines int", r, "|")
        for (i = 1; i <= n; i++) { split(r[i], f, " "); KEY[f[1]] = f[2]; TYPE[f[1]] = f[3]; ORD[i] = f[1] }
    }
    FNR == 1 { depth = more = 0; just = FILENAME ~ /^[jJ]ustfile$/ }
    {
        goes = !just && /\\$/; if (goes) $0 = substr($0, 1, length($0) - 1) " "
        if (!more) { whole = $0; ln = FNR } else if (length(whole) <= 10000) whole = whole $0
        more = goes; if (more) next
        $0 = whole; long = length(whole) > 10000
    }
    !just && /^[ \t]*(ifeq|ifneq|ifdef|ifndef)([ \t(]|$)/ { depth++; next }
    !just && /^[ \t]*endif([ \t#]|$)/ { if (depth) depth--; next }
    # An assignment starts its line (make: spaces allowed, a tab starts a recipe line; just: no indent).
    (just ? $0 ~ /^((export|override)[ \t]+)*STANDARD_[A-Z0-9_]+[ \t]*[:?+!]*=/ \
          : $0 ~ /^ *((export|override)[ \t]+)*STANDARD_[A-Z0-9_]+[ \t]*[:?+!]*=/) {
        line = $0; sub(/^ *((export|override)[ \t]+)*STANDARD_/, "", line)
        match(line, /^[A-Z0-9_]+/); name = substr(line, 1, RLENGTH)
        if (!(name in KEY)) next
        w = FILENAME ":" ln; cnt[name]++; ALLW[name] = also(ALLW[name], w, ", ")
        if (long) { odd(name, w, "longer than 10,000 bytes"); next }
        rest = substr(line, length(name) + 1); sub(/^[ \t]*/, "", rest)
        match(rest, /^[:?+!]*=/); op = substr(rest, 1, RLENGTH); val = substr(rest, RLENGTH + 1)
        sub(/^[ \t]+/, "", val)
        if (depth) { odd(name, w, "inside a make conditional"); next }
        if (just) {
            if (op != ":=") { odd(name, w, "a just operator other than :="); next }
            if (val ~ /^env\(["'"'"']STANDARD_[A-Z0-9_]+["'"'"'], *["'"'"']/) { sub(/^env\([^,]*, */, "", val); env = 1 }
            else env = 0
            q = substr(val, 1, 1)
            if (q != "\"" && q != "'"'"'") { odd(name, w, "a just expression"); next }
            c = index(substr(val, 2), q)
            if (!c) { odd(name, w, "no closing quote"); next }
            tail = substr(val, c + 2); val = substr(val, 2, c - 1)
            if (env) { if (tail !~ /^\)[ \t]*(#.*)?$/) { odd(name, w, "a just expression"); next } }
            else if (tail !~ /^[ \t]*(#.*)?$/) { odd(name, w, "a just expression"); next }
        } else {
            if (op != ":=" && op != "::=" && op != "=" && op != "?=") { odd(name, w, "the operator " op); next }
            sub(/#.*/, "", val); val = trim(val)
            if (val ~ /\$/) { odd(name, w, "a value built from other variables"); next }
        }
        if (val ~ /["\\]/) { odd(name, w, "a quote or backslash in the value"); next }
        if (val == "") { EMPTY[name] = also(EMPTY[name], w, ", "); next }
        t = TYPE[name]
        if (t == "int" && val !~ /^(0|[1-9][0-9]*)$/) { odd(name, w, "not a whole number"); next }
        if (t == "enum" && val != "note" && val != "fail") { odd(name, w, "not note or fail"); next }
        if (t == "list") {
            k = split(val, it, /[ \t]+/); out = ""
            for (j = 1; j <= k; j++) if (it[j] != "") out = out (out == "" ? "" : ", ") "\"" it[j] "\""
            val = "[" out "]"
        } else if (t != "int") val = "\"" val "\""
        VAL[name] = val; WH[name] = w
    }
    END {
        for (i = 1; i <= n; i++) {
            name = ORD[i]
            if (cnt[name] > 1) {
                print "odd\tSTANDARD_" name " set " cnt[name] " times (" ALLW[name] "): the one in force"; continue }
            if (name in ODD) { print "odd\tSTANDARD_" name " at " ODD[name]; continue }
            if (name in VAL) print "set\t" KEY[name] "\t" VAL[name] "\tSTANDARD_" name "\t" WH[name]
            else if (name in EMPTY) print "empty\tSTANDARD_" name " at " EMPTY[name]
        }
    }' $files)
set_n=$(printf '%s\n' "$found" | grep -c '^set	')
moved=$(printf '%s\n' "$found" | awk -F '\t' '$1 == "set" { printf "%s%s (%s, %s)", s, $2, $4, $5; s = ", " }')
if [ -L "$DEST/standard.toml" ] && [ ! -e "$DEST/standard.toml" ]; then
    say "upgrade: $DEST/standard.toml is a link to nothing; take it away first" >&2; exit 1
elif [ -e "$DEST/standard.toml" ]; then
    echo "upgrade: standard.toml exists, left as it is"
    [ "$set_n" -gt 0 ] && say "upgrade: the build files still set: $moved; move what standard.toml lacks, delete the lines"
else
    printf '%s\n' "$found" | awk -F '\t' -v tpl="$TPL" '
        $1 == "set" { k = $2; sub(/^.*\./, "", k); V[k] = $3; F[k] = $4 }
        END {
            while ((getline l < tpl) > 0) {
                if (match(l, /^# [a-z0-9_]+ = /)) { k = substr(l, 3, RLENGTH - 5); if (k in V) l = k " = " V[k] " # was " F[k] }
                print l
            }
        }' > "$DEST/standard.toml"
    if [ "$set_n" -gt 0 ]; then
        printf 'upgrade: standard.toml written; moved from the build files: %s; %s\n' "$moved" \
            'delete those lines (docs-check notes them until then)'
    else echo "upgrade: standard.toml written from the template; the build files set no STANDARD_* variable"; fi
fi
printf '%s\n' "$found" | awk -F '\t' '
    $1 == "odd" { print "upgrade: left for the session to move by hand: " $2 }
    $1 == "empty" { print "upgrade: empty, nothing to move, delete the line: " $2 }'
exit 0
