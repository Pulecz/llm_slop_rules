#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# status.sh - which repos under PLAYGROUND run which version of this standard.
# Usage: sh tools/status.sh [--behind | --paths | --due]   (PLAYGROUND defaults to ~/playground).
# A repo is a folder down to depth 3 holding a CLAUDE.md, or a DESIGN.md at a git root; down to depth 6
# one whose CLAUDE.md carries the stamp, outside a copy's path (dist/, src/, reference/, a hidden folder and
# the like; roots() lists them) (2.25.0: six adopters nested in hub repos were never listed);
# and a project folder at depth 1 or 2 that is a link (followed; a linked adopter was never read). Each is
# listed once, by its first path, deduplicated on its real path. --behind / --paths print adopters' paths
# only (those behind / all); --due prints
# "path<TAB>existing|new<TAB>why" for each repo due to adopt (existing: code in the tree; why: a DESIGN.md
# and the prompts counted), which make handoff reads.
# Columns: repo | version (or pre-1.0) | tooling (ok / absent / modified / -) | handoff |
# scratch | behind. "modified" = scripts/check-standard.sh differs from the template at the stamped
# tag. handoff = age of each pending *_handoff.md ("!" past 14 days, "~" an upgrade handoff
# written for an older version). pre-1.0 = DESIGN.md + JOURNAL.md present, no stamp. The standard's own repo
# is excluded, and so is every repo named in the optional
# gitignored file `.status-exclude` next to the Makefile (one name per line: repos under
# ~/playground that are not the owner's, such as a friend's project the owner helped with, or the
# owner's scratch copies; 2.21.0 moved the last name out of this file),
# and every repo whose `reeve.toml` says `standard = "none"` (the owner's opt-out: on purpose,
# expect nothing; README "Who adopts, and when"). fd runs with --no-ignore-vcs: a parent
# repo's .gitignore that lists its sibling clones hid two adopters (2.9.0, a film club site).
# scratch (2.22.0, rule 35): the size of the repo's Claude Code session scratchpads under
# /tmp/claude-<uid>, held in memory when /tmp is a tmpfs. The run ends with every scratchpad, repo or
# not, over [tmpfs] scratchpad_over (the owner's settings) whose session wrote no transcript in the last
# hour, and one command that removes them, for the owner to run. Only the table measures them (`--paths`
# and `--behind`, which make handoff runs, never print the column). STATUS_SCRATCH and STATUS_TRANSCRIPTS
# move that folder and ~/.claude/projects, for the selftest's fixture. Two scratchpad layouts: the
# old `<uid root>/<encoded project path>/<session id>/scratchpad`, and (Claude Code since 2026-12)
# `<uid root>/s/<number>/scratchpad`, which names no project: its session is the transcript that names
# the path most often (the environment block, its commands), read in one grep over the transcripts written
# since the oldest such folder. Named, it counts for that repo, live while a transcript naming it was
# written in the last hour; named by none, it is of no known session and kept, never in the removal
# command. Either layout reads as live also while a file in it changed in the last hour (2.25.0: before,
# every new-layout one read as idle, and the removal command named live sessions' scratchpads).
# Not adopted (2.24.0, an adopter's handoff: no tool read README "Who adopts, and when", and a repo
# went far past its trigger unasked): a CLAUDE.md with no stamp, not pre-1.0, not under a kit (a
# `Kit:` line, or a learn_ or research_ name that is not research_game) is listed with a state in
# the version column: done or abandoned (its reeve.toml `state`), discontinued (inside a folder whose
# name ends in _discontinued; owner, 2026-12-05: neither gets an adoption handoff), due (a DESIGN.md,
# or 50 owner prompts with code in the tree), due? (fewer counted, but the transcripts do not reach
# back to the first commit that added code, so the count is short), seed. Prompts are counted by
# tools/prompt-count.py from the first commit that added a code file (CODE below). Read-only.
set -u
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
HERE=$(cd "$(dirname "$0")/.." && pwd)
PLAYGROUND=${PLAYGROUND:-$HOME/playground}
# A leading ~/ is the home folder: zsh leaves `PLAYGROUND=~/x` unexpanded as a make argument (2.29.0, the owner's walk).
case $PLAYGROUND in "~/"*) PLAYGROUND=$HOME/${PLAYGROUND#"~/"} ;; esac
# Rule 8 (2.28.0, a stranger's run): a missing folder printed three fd errors and a table of 0 repos, exit 0.
[ -d "$PLAYGROUND" ] || {
    say "status: PLAYGROUND $PLAYGROUND is not a directory; set PLAYGROUND=<the folder of your projects>" >&2; exit 1; }
CUR=$(cat "$HERE/VERSION")
only_behind=0; [ "${1:-}" = --behind ] && only_behind=1
paths_only=0; [ "${1:-}" = --paths ] && paths_only=1
only_due=0; [ "${1:-}" = --due ] && only_due=1
# text <file>: what a plain file of another repo holds, and nothing for all else: a CLAUDE.md that is a link to a device kept
# the reader waiting for ever (2.44.1, auditer's review).
text() { [ ! -f "$1" ] || cat -- "$1" 2>/dev/null; }
# Source files that make "code in the tree" (README "Who adopts, and when"); one list, read with noglob.
CODE='*.py *.rs *.go *.c *.h *.cc *.cpp *.hpp *.js *.mjs *.ts *.tsx *.jsx *.java *.kt *.swift *.rb *.php
*.cs *.lua *.gd *.zig *.nim *.hs *.ml *.ex *.exs *.dart *.scala *.sh'

# fd when it runs, else find. 2.35.0 (T-035, containers of three Linux families with no fd): find took a
# PLAYGROUND reached through a symlink as the link itself and listed no repo; -H follows the starting point only.
if fd --version >/dev/null 2>&1; then has_fd=1; else has_fd=0; fi
# Paths separated by NUL on stdin, one a line on stdout. A folder with a line break or a tab in its name is left out: what
# follows would be a path of its own, to any folder on this machine (2.40.0, and 2.41.0 for the tab, which parts the
# columns of the lists below; auditer's review).
one_line() { LC_ALL=C tr '\n\t\000' '\001\001\n' | LC_ALL=C awk '!/\001/'; }
list() { # list <name> <min depth> <max depth>
    if [ "$has_fd" = 1 ]; then
        fd --one-file-system --no-ignore-vcs --min-depth "$2" -d "$3" -t f -0 -g "$1" "$PLAYGROUND"
    else
        find -H "$PLAYGROUND" -xdev -mindepth "$2" -maxdepth "$3" -type f -name "$1" -print0
    fi | one_line
}
roots() { # every repo folder once (see the header), its first path kept
    {
        list CLAUDE.md 1 3; list DESIGN.md 1 3
        # Copies are no adopters: a package's sources, a build, a reference clone, a vendored or hidden tree.
        list CLAUDE.md 4 6 | while IFS= read -r f; do
            case "/${f#"$PLAYGROUND"/}" in
                */dist/*|*/src/*|*/pkg/*|*/packaging/*|*/build/*|*/target/*|*/reference/*|*/references/*|*/clones/*) continue ;;
                */vendor/*|*/third_party/*|*/tmp/*|*/archive/*|*/node_modules/*|*/.*/*) continue ;;
            esac
            grep -q '^Standard: \(llm_vibecoding_standard\|llm_slop_rules\) v[0-9]' "$f" && printf '%s\n' "$f"; done
        find -H "$PLAYGROUND" -mindepth 1 -maxdepth 2 -type l -print0 2>/dev/null | one_line | while IFS= read -r l; do
            [ -d "$l" ] || continue
            for b in CLAUDE.md DESIGN.md; do [ -f "$l/$b" ] && printf '%s/%s\n' "$l" "$b"; done
        done
    } | while IFS= read -r f; do printf '%s\t%s\n' "$(realpath "${f%/*}" | tr '\n\t' '??')" "${f%/*}"; done \
        | awk -F '\t' '!seen[$1]++ { print $2 }'
}
semver_lt() { [ "$1" != "$2" ] && [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -1)" = "$1" ]; }

tmp=$(mktemp)
SCR=${STATUS_SCRATCH:-${CLAUDE_CODE_TMPDIR:-/tmp}/claude-$(id -u)}
PROJ=${STATUS_TRANSCRIPTS:-$HOME/.claude/projects}
table=1; { [ "$only_behind" -eq 1 ] || [ "$paths_only" -eq 1 ] || [ "$only_due" -eq 1 ]; } && table=0
scr=$(mktemp)
# $scr: size in KB, path, the encoded project path it belongs to ("-": no known session), state (live, idle,
# or unknown: never offered for removal).
# /tmp/claude-<uid> is a name anybody can take first, and what is offered here is removed with this user's rights: a
# folder of another user, or a link in place of one, is not read (2.39.0). Asked is once, and read is on a yes alone: one that
# was not there could be anybody's a moment later (2.44.1, auditer's review).
if [ "$table" -ne 1 ]; then :
elif ! sh "$HERE/release/scripts/own-folder" --alone "$SCR" > /dev/null; then
    [ ! -e "$SCR" ] || say "status: $SCR is not a folder of this user alone; its scratchpads are not read" >&2
else
    # id<TAB>encoded project<TAB>1 when a transcript naming it was written in the last hour; most mentions first.
    ids=
    first=$(ls -d -t -r "$SCR"/s/*/ 2>/dev/null | head -n 1)
    if [ -n "$first" ]; then
        ids=$(find "$PROJ" -mindepth 2 -maxdepth 2 -name '*.jsonl' -newer "$first" -exec grep -o -H -E \
                '/s/[0-9]+/scratchpad' {} + 2>/dev/null | sort | uniq -c | while read -r c fl; do
            f=${fl%%:*}; r=0; [ -n "$(find "$f" -mmin -60 2>/dev/null)" ] && r=1
            i=${fl#*:/s/}; i=${i%/scratchpad}; e=${f%/*}; printf '%s\t%s\t%s\t%s\n' "$c" "$i" "${e##*/}" "$r"
        done | sort -k1,1nr | awk -F '\t' '{ if (!($2 in e)) e[$2] = $3; if ($4 == 1) r[$2] = 1 }
            END { for (i in e) print i "\t" e[i] "\t" (r[i] ? 1 : 0) }')
    fi
    for p in "$SCR"/*/*/scratchpad; do
        sd=${p%/scratchpad}; sid=${sd##*/}; pd=${sd%/*}; enc=${pd##*/}; st=idle
        { [ -d "$p" ] && [ ! -L "$p" ] && [ ! -L "$sd" ] && [ ! -L "$pd" ]; } || continue
        # Claude Code names these folders in letters, digits, `-`, `_` and `.`; another name is no scratchpad of it, and
        # would stand in the command below.
        case $enc$sid in *[!A-Za-z0-9._-]*) continue ;; esac
        if [ "$pd" = "$SCR/s" ]; then
            m=$(printf '%s\n' "$ids" | awk -F '\t' -v i="$sid" '$1 == i { print $2 "\t" $3; exit }')
            if [ -z "$m" ]; then enc=-; st=unknown
            else enc=${m%%"$(printf '\t')"*}; [ "${m##*"$(printf '\t')"}" = 1 ] && st=live; fi
        elif [ -n "$(find "$PROJ/$enc/$sid.jsonl" -mmin -60 2>/dev/null)" ]; then st=live; fi
        [ "$st" = live ] || [ -z "$(find "$p" -mmin -60 -print -quit 2>/dev/null)" ] || st=live
        printf '%s\t%s\t%s\t%s\n' "$(du -x -s -k "$p" 2>/dev/null | cut -f1)" "$p" "$enc" "$st"
    done > "$scr"
fi
quoted() { # quoted <path>: as one word of a command to copy, in quotes only where it needs them
    case $1 in *[!A-Za-z0-9._/+@%-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;; *) printf '%s' "$1" ;; esac
}
hs() { awk -v k="$1" 'BEGIN { if (k >= 1048576) printf "%.1fG", k / 1048576; else if (k >= 1024) printf "%.0fM", k / 1024
    else if (k > 0) printf "%dK", k; else printf "-" }'; }
excl=$(cat "$HERE/.status-exclude" 2>/dev/null | grep -v '^#')
# The state of a repo that has not adopted, as "word<TAB>what<TAB>kind" (kind: existing or new).
seed_state() {
    st=$(text "$1/reeve.toml" | sed -n 's/^state *= *"\([a-z]*\)".*/\1/p' | head -n 1)
    rel=${1#"$PLAYGROUND"/}; par=/
    case "$rel" in */*) par=/${rel%/*}/ ;; esac
    case "$st" in done|abandoned) printf '%s\t-\t-' "$st"; return ;; esac
    case "$par" in */*_discontinued/*) printf 'discontinued\t-\t-'; return ;; esac
    commits=0; since=0; code=
    set -f
    # git prints the physical path; a PLAYGROUND reached through a symlink (/var on macOS) compared unequal and
    # every repo read as having no commits (2.31.0).
    if [ "$(sh "$HERE/tools/git-read.sh" -C "$1" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$1" && pwd -P)" ]; then
        commits=$(sh "$HERE/tools/git-read.sh" -C "$1" rev-list --count HEAD 2>/dev/null) || commits=0
        # shellcheck disable=SC2086
        since=$(sh "$HERE/tools/git-read.sh" -C "$1" log --reverse --diff-filter=A --format=%ct -- $CODE 2>/dev/null \
            | head -n 1)
        # shellcheck disable=SC2086
        code=$(sh "$HERE/tools/git-read.sh" -C "$1" ls-files --cached --others --exclude-standard -- $CODE 2>/dev/null \
            | head -n 1)
    else
        for e in $CODE; do
            [ -n "$(find "$1" -xdev -maxdepth 4 -type f -name "$e" 2>/dev/null | head -n 1)" ] && { code=yes; break; }
        done
    fi
    set +f
    [ -n "$since" ] || since=0
    kind=new; [ -n "$code" ] && kind=existing
    # --due needs no count where it changes nothing: a DESIGN.md is due, no code is never due.
    if [ "$only_due" -eq 1 ]; then
        [ -f "$1/DESIGN.md" ] && { printf 'due\tDESIGN.md\t%s' "$kind"; return; }
        [ -n "$code" ] || { printf 'seed\t-\t%s' "$kind"; return; }
    fi
    enc=$(printf '%s' "$1" | sed 's/[^A-Za-z0-9]/-/g')
    pc=$(python -I "$HERE/tools/prompt-count.py" "$PROJ/$enc" "$since" 2>/dev/null) || pc="0 -"
    n=${pc% *}; old=${pc#* }
    if [ -f "$1/DESIGN.md" ]; then printf 'due\tDESIGN.md, %s prompts\t%s' "$n" "$kind"
    elif [ -n "$code" ] && [ "$n" -ge 50 ]; then printf 'due\t%s prompts\t%s' "$n" "$kind"
    elif [ -n "$code" ] && { [ "$old" = - ] || [ "$since" -eq 0 ] || [ "$old" -gt "$since" ]; }; then
        printf 'due?\t%s prompts, %s commits\t%s' "$n" "$commits" "$kind"
    else printf 'seed\t%s prompts\t%s' "$n" "$kind"; fi
}
is_clone() { [ -f "$1/VERSION" ] && [ -f "$1/templates/CLAUDE.md" ] && [ -f "$1/tools/handoff.sh" ]; }
# kitted <dir>: the repo follows another kit: a `Kit:` line in its CLAUDE.md or README.md, a learn_ or research_ name
# that is not research_game, or a reeve.toml `standard` naming a kit other than this standard. Read before the pre-1.0
# match (2.33.0, a civic budgeting study's handoff: a research kit's repo with DESIGN.md and JOURNAL.md was called
# pre-1.0 and handed an upgrade).
kitted() {
    { text "$1/CLAUDE.md"; echo; text "$1/README.md"; } | grep '^Kit: ' > /dev/null && return 0
    case "$(basename "$1")" in research_game*) ;; learn_*|research_*) return 0 ;; esac
    ks=$(text "$1/reeve.toml" | sed -n 's/^standard *= *"\([^"]*\)".*/\1/p' | head -n 1)
    case $ks in "" | llm_vibecoding_standard | llm_slop_rules | none) return 1 ;; esac
    return 0
}
roots | while IFS= read -r d; do
    f=$d/CLAUDE.md
    # A DESIGN.md without a CLAUDE.md counts at a git root only (2.25.0: nine such repos were due unseen).
    [ -f "$f" ] || [ -e "$d/.git" ] || continue
    case "$d" in "$HERE") continue ;; esac
    # A clone of the standard (its public cut, a fork) takes a new version by pull or public-sync, never a handoff
    # (2.27.0: the public cut, stamped since 2.26.0, was handed an upgrade); nor is its own templates/ folder.
    { is_clone "$d" || is_clone "${d%/*}"; } && continue
    case "
$excl
" in *"
$(basename "$d")
"*) continue ;; esac
    text "$d/reeve.toml" | grep -E '^standard *= *"none"' > /dev/null && continue
    v=$(text "$f" | grep -o '^Standard: \(llm_vibecoding_standard\|llm_slop_rules\) v[0-9.]*' \
        | grep -o '[0-9][0-9.]*$' | head -n 1)
    ss=
    if [ -z "$v" ]; then
        kitted "$d" && continue   # kits keep their own repos
        if [ -f "$f" ] && [ -f "$d/DESIGN.md" ] && [ -f "$d/JOURNAL.md" ]; then v=pre-1.0
        else
            # Not adopted: only the table and --due read the trigger.
            { [ "$table" -eq 1 ] || [ "$only_due" -eq 1 ]; } || continue
            ss=$(seed_state "$d")
            v=$(printf '%s' "$ss" | cut -f1)
        fi
    elif [ "$only_due" -eq 1 ]; then continue
    fi
    if [ "$only_due" -eq 1 ]; then
        [ "$v" = due ] && [ -n "$ss" ] && printf '%s\t%s\t%s\n' "$d" "$(printf '%s' "$ss" | cut -f3)" \
            "$(printf '%s' "$ss" | cut -f2)"
        continue
    fi
    if [ -n "$ss" ]; then tool=-
    elif [ -f "$d/scripts/check-standard.sh" ]; then
        # Released state first (the tag, or the manifest after a rewrite); the working tree only
        # for a version not tagged yet. 2.10.0: comparing current adopters with the working
        # tree read every one as "modified" as soon as a template changed after the tag.
        if [ "$v" = pre-1.0 ]; then tool=ok
        elif sh "$HERE/tools/known-tooling.sh" "$v" check-standard.sh "$d/scripts/check-standard.sh"; then tool=ok
        elif [ "$v" = "$CUR" ] && ! git -C "$HERE" rev-parse -q --verify "v$v" >/dev/null \
                && cmp -s "$HERE/templates/check-standard.sh" "$d/scripts/check-standard.sh"; then tool=ok
        else tool=modified; fi
    elif [ "$v" = pre-1.0 ]; then tool=-
    else tool=absent; fi
    h=-
    for hf in "$d"/*_handoff.md; do
        [ -f "$hf" ] || continue
        # GNU stat -c, else BSD stat -f (macOS, 2.31.0).
        mt=$(stat -c %Y "$hf" 2>/dev/null || stat -f %m "$hf"); age=$(( ($(date +%s) - mt) / 86400 ))
        [ "$age" -gt 14 ] && age="${age}d!" || age="${age}d"
        # "~": an upgrade handoff written for an older version than the current one.
        [ "${hf##*/}" = standard_handoff.md ] && ! head -n 1 "$hf" | grep -qF -- "-> $CUR (" && age="$age~"
        [ "$h" = - ] && h=$age || h="$h,$age"
    done
    b=-
    if [ -n "$ss" ]; then b=$(printf '%s' "$ss" | cut -f2)
    elif [ "$v" = pre-1.0 ] || semver_lt "$v" "$CUR"; then b=behind; fi
    [ "$only_behind" -eq 1 ] && [ "$b" = - ] && continue
    sk=0
    if [ "$table" -eq 1 ]; then
        enc=$(printf '%s' "$d" | sed 's/[^A-Za-z0-9]/-/g')
        sk=$(awk -F '\t' -v e="$enc" '$3 == e { s += $1 } END { print s + 0 }' "$scr")
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(basename "$d")" "$v" "$tool" "$h" "$(hs "$sk")" "$b" "$d"
done | sort > "$tmp"
if [ "$only_due" -eq 1 ]; then
    cat "$tmp"
elif [ "$only_behind" -eq 1 ] || [ "$paths_only" -eq 1 ]; then
    cut -f7 "$tmp"
else
    { printf 'repo\tversion\ttooling\thandoff\tscratch\tbehind\n'; cut -f1-6 "$tmp"; } | sh "$HERE/tools/plain.sh" \
        | column -t -s "$(printf '\t')"
    ad=$(mktemp)
    awk -F '\t' '$2 !~ /^(seed|due\??|done|abandoned|discontinued)$/' "$tmp" > "$ad"
    printf 'current %s: %s repos, %s behind, %s pre-1.0, %s tooling absent, %s modified, %s with handoff\n' \
        "$CUR" "$(($(wc -l < "$ad")))" "$(grep -c "	behind	" "$ad")" "$(grep -c "	pre-1.0	" "$ad")" \
        "$(grep -c "	absent	" "$ad")" "$(grep -c "	modified	" "$ad")" "$(grep -cE "	[0-9]+d" "$ad")"
    w() { cut -f2 "$tmp" | grep -cxF "$1"; }
    printf 'not adopted: %s due (make handoff writes them an adoption handoff), %s due? (transcripts short; read them),' \
        "$(w due)" "$(w 'due?')"
    printf ' %s seed, %s done, %s abandoned, %s discontinued (README "Who adopts, and when")\n' \
        "$(w seed)" "$(w 'done')" "$(w abandoned)" "$(w discontinued)"
    printf 'handoffs older than 14 days: %s (rule 24: apply first, delete)\n' "$(grep -cE "d!" "$tmp")"
    rm -f "$ad"
    printf 'upgrade handoffs written for an older version: %s (~; make handoff rewrites them)\n' \
        "$(grep -c "d!\{0,1\}~" "$tmp")"
    if lim=$(cd "$HERE" && sh templates/check-standard.sh --setting tmpfs.scratchpad_over); then
        limk=$(printf '%s' "$lim" | awk '{ u = substr($0, length($0)); n = substr($0, 1, length($0) - 1)
            print n * (u == "K" ? 1 : u == "M" ? 1024 : u == "G" ? 1048576 : 1073741824) }')
        old=""; ok=0; on=0; lk=0; ln=0; uk=0; un=0
        while IFS="$(printf '\t')" read -r k p e st; do
            [ "$k" -gt "$limk" ] || continue
            case "$st" in
                live) lk=$((lk + k)); ln=$((ln + 1)) ;;
                unknown) uk=$((uk + k)); un=$((un + 1)) ;;
                *) old="$old$p
"; ok=$((ok + k)); on=$((on + 1)) ;;
            esac
        done < "$scr"
        live=""; [ "$ln" -gt 0 ] && live=", $ln in a live session, kept ($(hs "$lk"))"
        [ "$un" -gt 0 ] && live="$live, $un of no known session, kept ($(hs "$uk"); read them before removing any)"
        printf 'scratchpads: %s in %s hold %s; over [tmpfs] scratchpad_over (%s): %s idle an hour or more (%s)%s\n' \
            "$(($(wc -l < "$scr")))" "$SCR" "$(hs "$(awk '{ s += $1 } END { print s + 0 }' "$scr")")" "$lim" \
            "$on" "$(hs "$ok")" "$live"
        if [ "$on" -gt 0 ]; then
            echo "to free the idle ones, run:"
            printf 'rm -rf --'; printf '%s\n' "$old" | while IFS= read -r p; do
                [ -z "$p" ] || printf ' \\\n    %s' "$(quoted "$p")"; done; printf '\n'
        fi
    fi
fi
rm -f "$tmp" "$scr"
