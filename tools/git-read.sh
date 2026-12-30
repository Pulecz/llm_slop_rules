#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# git-read.sh - git on a repo somebody else may have made, to read it and nothing more (2.39.0, auditer's review).
# Usage: sh tools/git-read.sh -C <repo> <git command and its arguments>
# A repo's own settings can name a program: a signature check (`log.showSignature` with `gpg.program`), a file watcher
# (`core.fsmonitor`), a hook that runs when the index is written, a fetch of what a partial clone lacks. All four are
# off here. A fifth cannot be: a filter or a diff driver has a name of the repo's choice. So only commands that start
# none are let through (2.40.0), and `status` and `diff` are not among them.
# Every tool that looks into the repos under PLAYGROUND calls git through this file alone.
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
state=option
for a in "$@"; do
    shift; set -- "$@" "$a"
    case $state$a in
        option-C) state=value ;;
        optionlog) state=past; set -- "$@" --no-ext-diff --no-textconv ;;
        optionrev-parse | optionrev-list | optionls-files | optiongrep) state=past ;;
        option*) say "git-read: $a: only rev-parse, rev-list, log, ls-files and grep are let through" >&2; exit 2 ;;
        value*) state=option ;;
    esac
done
# Git's own variables win over -C: under a hook the answer was about the repo of that hook (2.41.0).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES \
    GIT_NAMESPACE GIT_PREFIX
export GIT_NO_LAZY_FETCH=1 GIT_OPTIONAL_LOCKS=0
exec git -c log.showSignature=false -c core.fsmonitor=false -c core.hooksPath=/dev/null "$@"
