#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# known-tooling.sh <version> <template> <file> - is <file> an unedited copy of the standard's
# <template> (check-standard.sh, commit-msg.sh, standard.mk, standard.just) as released at
# <version>? Exit 0 when it matches the tag's file or a sum in `.tooling-sums` (written by
# tools/tooling-sums.sh; survives a history rewrite), 1 when it differs, 2 when the version
# has no such template to compare against. Used by `make upgrade` and tools/status.sh.
# 2.35.0: a copy of any committed version of <template> counts as unedited too. `make upgrade`
# installs this checkout's templates, so an adopter that upgraded between two releases holds
# a version no tag has, under the older stamp; refusing it at the next upgrade asked a session
# to merge by hand a file nobody edited.
set -u
v=$1; tpl=$2; f=$3
HERE=$(cd "$(dirname "$0")/.." && pwd)
SUMS=${TOOLING_SUMS:-$HERE/.tooling-sums}
[ -f "$f" ] || exit 1
known=0
if git -C "$HERE" cat-file -e "v$v:templates/$tpl" 2>/dev/null; then
    known=1
    git -C "$HERE" show "v$v:templates/$tpl" | cmp -s - "$f" && exit 0
fi
if [ -f "$SUMS" ]; then
    sum=$(sha256sum < "$f" | cut -d' ' -f1)
    grep -q "^$v $tpl " "$SUMS" && known=1
    grep -qx "$v $tpl $sum" "$SUMS" && exit 0
fi
blob=$(git -C "$HERE" hash-object --no-filters --stdin < "$f" 2>/dev/null) && [ -n "$blob" ] \
    && git -C "$HERE" log --no-abbrev --raw --format= -- "templates/$tpl" 2>/dev/null \
        | awk -v b="$blob" '$4 == b { found = 1 } END { exit !found }' && exit 0
[ "$known" -eq 1 ] && exit 1
exit 2
