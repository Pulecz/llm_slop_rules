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
# release-check itself looks (`--names`, 2.38.0), so the two cannot disagree on a hit. Prints
# `FAIL name:<map line> tree <file>:<line>`, never the name; the label is
# `sed -n '<map line>p' <map> | cut -f2`. Exit 1 on a hit, or when the search broke off; 0 on none; 3 when it could not
# look: a missing map or matcher, or no file named outside a git repo. The notice says which, and who calls this passes
# it on: until 2.39.0 the exit was 0, and a caller could not tell "none" from "not looked".
# PUBLIC_RELEASE_LABELS overrides the map and PUBLIC_RELEASE_STANDARD the checkout holding the matcher
# (both for the self-test).
set -eu
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
HERE=$(cd "$(dirname "$0")/.." && pwd)
map=${PUBLIC_RELEASE_LABELS:-${XDG_CONFIG_HOME:-$HOME/.config}/public_release_standard/labels.tsv}
prs=${PUBLIC_RELEASE_STANDARD:-$HERE/release}
matcher=$prs/scripts/release-check
if [ ! -r "$map" ]; then say "names-check: no label map at $map; names not checked" >&2; exit 3; fi
if [ ! -r "$matcher" ]; then say "names-check: no matcher at $matcher; names not checked" >&2; exit 3; fi
if [ $# -eq 0 ]; then
    cd "$HERE"
    git rev-parse --git-dir > /dev/null 2>&1 || { say "names-check: $HERE is no git repo; names not checked" >&2; exit 3; }
fi
set +e
hits=$(sh "$matcher" --names "$@")
st=$?
set -e
[ -z "$hits" ] || printf '%s\n' "$hits"
if [ "$st" -eq 1 ]; then
    n=$(printf '%s\n' "$hits" | grep -c '')
    say "names-check: $n places name a relabelled project; write its label (map: $map)" >&2
elif [ "$st" -ne 0 ]; then
    say "names-check: $matcher broke off (exit $st); names not checked" >&2
fi
[ "$st" -eq 0 ]
