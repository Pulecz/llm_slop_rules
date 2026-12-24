#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# git-read.sh - git on a repo somebody else may have made, to read it and nothing more (2.39.0, auditer's review).
# Usage: sh tools/git-read.sh -C <repo> <git command and its arguments>
# A repo's own settings can name a program: a signature check (`log.showSignature` with `gpg.program`), a file watcher
# (`core.fsmonitor`), a hook that runs when the index is written, a fetch of what a partial clone lacks. All four are
# off here. Every tool that looks into the repos under PLAYGROUND calls git through this file alone.
export GIT_NO_LAZY_FETCH=1 GIT_OPTIONAL_LOCKS=0
exec git -c log.showSignature=false -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"
