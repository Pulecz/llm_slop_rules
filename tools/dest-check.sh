#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# dest-check.sh - refuse to write into a repo where a link leads out of it (2.39.0, auditer's review).
# Usage: sh tools/dest-check.sh <what asks> <repo> <path in it>...
# `make adopt` and `make upgrade` write files at known paths. A repo from somebody else can hold a link at one of them,
# or in a folder above it, and `cp` and `>` write through it. A link that stays in the repo (CLAUDE.md to AGENTS.md)
# is fine; one that leads out, to nothing or into its .git, is named. Exit 1 when there is one.
set -eu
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
    case $real in "$root"/.git | "$root"/.git/*) ;; "$root" | "$root"/*) continue ;; esac
    echo "$who: refusing: ${f#"$root"/} is a link that leads to $real; look at it, and take it away first" \
        | sh "$(dirname "$0")/plain.sh" >&2
    bad=1
done
exit "$bad"
