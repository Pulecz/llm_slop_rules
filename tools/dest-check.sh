#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# dest-check.sh - refuse to write into a repo where a link leads out of it (2.39.0, auditer's review).
# Usage: sh tools/dest-check.sh <what asks> <repo> <file in it>...
# `make adopt` and `make upgrade` write files at known paths. A repo from somebody else can hold a link at one of them,
# or in a folder above it, and `cp` and `>` write through it. A link that stays in the repo (CLAUDE.md to AGENTS.md)
# is fine; one that leads out, to nothing or into its .git, is named. So is a folder, a device or a pipe where the file
# belongs, and a file where its folder belongs: `cp` wrote into such a folder and the upgrade said all was well (2.41.0,
# auditer's review). Exit 1 when there is one.
set -eu
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
who=$1
root=$(cd "$2" && pwd -P)
shift 2
bad=0
for p in "$@"; do
    f=$root/$p
    # The nearest thing that is there, the file itself or a folder above it; a link to nothing is there too.
    while [ ! -e "$f" ] && [ ! -L "$f" ]; do f=${f%/*}; done
    if [ ! -e "$f" ]; then real=nothing
    elif [ -d "$f" ]; then real=$(cd "$f" && pwd -P)
    else real=$(realpath "$f"); fi
    # The end of a link is a name from that repo: a line break in it began a line of its own here (2.43.2, auditer's review).
    why="is a link that leads to $(printf '%s' "$real" | tr '\n' '?')"
    case $real in
        "$root"/.git | "$root"/.git/*) ;;
        "$root" | "$root"/*)
            if [ "$f" = "$root/$p" ]; then [ ! -f "$f" ] || continue; why='is no file, and one belongs there'
            else [ ! -d "$f" ] || continue; why='is no folder, and one belongs there'; fi ;;
    esac
    say "$who: refusing: ${f#"$root"/} $why; look at it, and take it away first" | sh "$(dirname "$0")/plain.sh" >&2
    bad=1
done
exit "$bad"
