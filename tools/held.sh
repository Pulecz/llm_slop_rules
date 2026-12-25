#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# held.sh - does git hold this file of that repo? Prints yes, no or unknown (2.41.0, auditer's review).
# Usage: sh tools/held.sh <repo> <file in its root>
# A handoff is never committed, so one that git holds came with somebody's commit. A git that fails (a broken index, a
# folder of another user) has not said no, and was taken for one: that is `unknown`. Where no .git is in the folder or
# above it, nothing was ever committed: no.
set -u
if held=$(sh "$(dirname "$0")/git-read.sh" -C "$1" ls-files -- "./$2" 2> /dev/null); then
    if [ -n "$held" ]; then echo yes; else echo no; fi
    exit 0
fi
d=$(cd "$1" && pwd -P) || { echo unknown; exit 0; }
while [ ! -e "$d/.git" ] && [ ! -L "$d/.git" ] && [ -n "$d" ]; do d=${d%/*}; done
if [ -n "$d" ]; then echo unknown; else echo no; fi
