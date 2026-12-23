#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# names-check.sh - fail when a file names a project the owner's label map relabels (2.21.0).
# Usage: sh tools/names-check.sh [<file>...]
#   No file: every tracked text file of this repo, as the working tree holds it. release-check (the folder
#   `release/` of the public repo) reads the HEAD tree, so it sees a name only once it is committed; this runs before.
# The never-named set is every label map row whose label differs from its name, as release-check reads
# them, never only the "a private repo" ones: until 2.21.0 this repo checked those 8
# of 32 rows and 81 names of the other rows went into tracked text and 200 handoffs. A row whose label is its
# name goes along too (kind 2): a relabelled name inside such a longer one is no hit (2.37.0).
# The matcher is release-check's own awk, so the two cannot disagree on a hit. Prints
# `FAIL name:<map line> tree <file>:<line>`, never the name, as release-check does; the label is
# `sed -n '<map line>p' <map> | cut -f2`. Exit 1 on a hit; 0 on none. A missing map or matcher prints a
# notice and exits 0: the check could not run, and says so.
# PUBLIC_RELEASE_LABELS overrides the map and PUBLIC_RELEASE_STANDARD the checkout holding the matcher
# (both for the self-test).
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
map=${PUBLIC_RELEASE_LABELS:-${XDG_CONFIG_HOME:-$HOME/.config}/public_release_standard/labels.tsv}
prs=${PUBLIC_RELEASE_STANDARD:-$HERE/release}
matcher=$prs/scripts/release-check.awk
if [ ! -r "$map" ]; then echo "names-check: no label map at $map; names not checked" >&2; exit 0; fi
if [ ! -r "$matcher" ]; then echo "names-check: no matcher at $matcher; names not checked" >&2; exit 0; fi
w=$(mktemp -d); trap 'rm -rf -- "$w"' EXIT INT TERM
: > "$w/empty"
awk -F '\t' '/^#/ || /^$/ { next } { print $1 "\t" ($1 == $2 ? 2 : ($3 == "stamp")) "\t" NR }' "$map" > "$w/names"
if [ $# -eq 0 ]; then
    cd "$HERE"
    git ls-files -z | xargs -0 grep -I -l '' > "$w/files" || true
else
    for f in "$@"; do printf '%s\n' "$f"; done > "$w/files"
fi
US=$(printf '\037')
# One record per line, as release-check.awk reads them: `tree US - US <file> US <line> US <text>`.
while IFS= read -r f; do
    awk -v US="$US" -v f="$f" '{ print "tree" US "-" US f US FNR US $0 }' "$f"
done < "$w/files" > "$w/stream"
awk -v US="$US" -v tokens="$w/empty" -v names="$w/names" -v home= -v host= -v gname= -v gemail= \
    -v pubname= -v publogin= -v pathsf="$w/empty" -v refsf="$w/empty" -v accept="$w/empty" -v counts=0 \
    -f "$matcher" "$w/stream" > "$w/scan"
grep '^FAIL name:' "$w/scan" > "$w/hits" || true
n=$(grep -c '' "$w/hits" || true)
if [ "$n" -gt 0 ]; then
    cat "$w/hits"
    echo "names-check: $n places name a relabelled project; write its label (map: $map)" >&2
    exit 1
fi
