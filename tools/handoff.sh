#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# handoff.sh - drop an untracked standard_handoff.md into every repo that is behind, and an adoption one
# into every repo due to adopt.
# Usage: sh tools/handoff.sh [--dry]   (uses tools/status.sh --behind and --due).
# Adoption (2.24.0, an adopter's handoff: a repo went far past README "Who adopts, and when" unasked):
# templates/handoff-adopt.md, its existing or new steps as status.sh found code in the tree or not, and
# the class step taken from handoff-upgrade.md's class blocks, so the two never differ. Its first line
# reads "adoption -> <version>", so the keep, rewrite and leave-alone rules below hold for it too.
# A repo that already holds one: kept if it was written for this version pair; rewritten if
# this tool wrote it for an older pair (a stale handoff sends the repo to the wrong
# version); left alone if anything else sits under that name. A new file goes through a
# noclobber redirect (`set -C`), so nothing but a recognised stale handoff is ever replaced:
# the file is untracked in the receiver and git would not bring it back.
# Step 7 (the class) follows the owner's label map when it has the repo's row: label = name is
# the owner's ruling (published under the owner's public account), label "a private repo" leaves the class to the
# owner unless another standard the repo follows rules it (2.14.0), anything else, or no map,
# keeps the session's pick.
# Names (2.21.0): every rendered file goes through tools/names-check.sh first; one that names a
# project the label map relabels is not written (the map lines are printed, never the name) and
# the run exits 1. A receiver whose own row is relabelled is told the label the text gives it.
# Only what binds (2.33.0, T-029: the median handoff was 62 KB, 52.6 of them the inline CHANGELOG,
# and an adopter found 14 of 15 steps with nothing to do): for a stamped repo each step a script can
# judge is checked against the repo and, when it has nothing to do there, replaced by one line saying
# why (the numbers stay, so the steps' cross-references hold); the CHANGELOG is given as a path, and
# only its entries' "Asked of", "Report back" and "Migration" sections are copied.
# The kit (2.39.0, T-067): a repo stamped with the standard's other name got its files from the public copy, and
# `make upgrade` of this repo refuses them, so its handoff is made from that copy, beside this folder or at
# STANDARD_OTHER_KIT, and names its path. Not there, or at another version: said, nothing written, exit 1.
# What it prints goes through tools/plain.sh as a whole, both streams in one (2.40.0, auditer's review): a folder's name
# and the first line of a file in another repo are somebody else's text.
# Light (2.40.0): a repo with the light version gets no letter, its upgrade needs no session. The command is printed.
# --out DIR (2.33.0): every listed repo's handoff rendered into DIR, named by its path, no repo
# touched and no existing file consulted; prints the count, the median and the largest size.
set -u
say() { printf '%s\n' "$*"; } # not echo, which can turn a `\n` in a value into a line break (2.43.1)
set -C
HERE=$(cd "$(dirname "$0")/.." && pwd)
if [ "${1:-}" != --printed ]; then
    ended=$(mktemp) || exit 1
    { sh "$0" --printed "$@" 2>&1; say $? >| "$ended"; } | sh "$HERE/tools/plain.sh"
    e=$(cat "$ended"); rm -f -- "$ended"; exit "${e:-1}"
fi
shift
CUR=$(cat "$HERE/VERSION")
MAP=${XDG_CONFIG_HOME:-$HOME/.config}/public_release_standard/labels.tsv
dry=0; outdir=
while [ $# -gt 0 ]; do
    case $1 in
        --dry) dry=1 ;;
        --out) [ $# -ge 2 ] && [ -d "$2" ] || { echo "handoff: --out takes an existing directory" >&2; exit 2; }
               outdir=$(cd "$2" && pwd); shift ;;
        *) echo "usage: sh tools/handoff.sh [--dry] [--out DIR]" >&2; exit 2 ;;
    esac
    shift
done
# vge A B: version A is B or later.
vge() { awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".")
    for (i = 1; i <= 3; i++) if (x[i] + 0 != y[i] + 0) exit !(x[i] + 0 > y[i] + 0); exit 0 }'; }
# text <file>: what a plain file of another repo holds, and nothing for all else: a CLAUDE.md that is a link to a device kept
# the reader waiting for ever (2.44.1, auditer's review).
text() { [ ! -f "$1" ] || cat -- "$1" 2>/dev/null; }
# The hook's text as check-standard.sh writes it: step 9 is only for a hook somebody wrote, and only when that text
# changed; `make upgrade` renews the others itself (2.39.0).
HOOK_AWK='/^hook_text[(][)]/ { on = 1 } on; on && /^}/ { exit }'
gitr() { sh "$HERE/tools/git-read.sh" "$@"; }
# skips <repo> <its version>: one "N<TAB>why" line per step with nothing to do there. Each test reads the
# repo's root files or `git ls-files`/`git grep`; a test it cannot run keeps the step.
skips() {
    sd=$1; sv=$2; git=0
    gitr -C "$sd" rev-parse --is-inside-work-tree > /dev/null 2>&1 && git=1
    chk=0; stv=0
    for b in Makefile makefile GNUmakefile justfile Justfile; do
        [ -f "$sd/$b" ] || continue
        grep -qE '(^|[^-[:alnum:]_])check([^-[:alnum:]_]|$)' "$sd/$b" && chk=1
        grep -qE '^(export +)?STANDARD_[A-Z_]+ *[:?+]?=' "$sd/$b" && stv=1
    done
    [ "$chk" -eq 0 ] && printf '3\tno build file here names a `check` target\n'
    if [ "$git" -eq 1 ]; then
        [ -z "$(gitr -C "$sd" ls-files -- Cargo.toml '*/Cargo.toml' pyproject.toml '*/pyproject.toml' package.json \
            '*/package.json' go.mod '*/go.mod' | head -n 1)" ] && printf '5\tno dependency manifest is tracked here\n'
        [ -z "$(gitr -C "$sd" ls-files -- STATUS.md)" ] && printf '6\tno STATUS.md is tracked here\n'
    fi
    case "$(basename "$sd")" in research_game*) ;; learn_*|research_*) printf '7\ta learn_ or research_ repo skips it\n' ;;
        *) text "$sd/DESIGN.md" | grep -iE '^[|] *D-[0-9]+ *[|].*[^a-z]class[^a-z]' > /dev/null \
            && printf '7\tDESIGN holds a class D-row already\n' ;; esac
    if [ "$git" -eq 1 ]; then
        if gitr -C "$sd" grep -q -a 'Benchmarks by id' -- '*.md' 2>/dev/null; then
            printf '8\tthe "Benchmarks by id" table is here already\n'
        elif ! gitr -C "$sd" ls-files | grep -qiE 'bench|(^|/)RESULTS\.md$'; then
            printf '8\tno benchmark file is tracked here\n'
        fi
    fi
    if [ "$git" -eq 1 ]; then
        # Plain git: git-read.sh would answer with the hooks folder it sets itself, and this call starts nothing.
        hk=$(git -C "$sd" rev-parse --git-path hooks); case $hk in /*) ;; *) hk=$sd/$hk ;; esac
        hand=0
        for h in pre-commit commit-msg; do
            [ -e "$hk/$h" ] || continue
            text "$hk/$h" | sed -n 2p | grep -E '[(]installed by (make|just) hook[)]' > /dev/null || hand=1
        done
        if [ "$hand" -eq 0 ]; then printf '9\tno hook written by hand is here; step 1 renews the others itself\n'
        elif [ "$(text "$sd/scripts/check-standard.sh" | awk "$HOOK_AWK")" \
            = "$(awk "$HOOK_AWK" "$HERE/templates/check-standard.sh")" ]
        then printf '9\tthe text of the hooks is unchanged\n'; fi
    fi
    # -a: what a branch calls binary is searched like the rest (2.43.2).
    [ "$git" -eq 1 ] && ! gitr -C "$sd" grep -q -a -E 'podman (build|run)|docker (build|run)|--userns|virt-install' \
        -- . ':!*.md' 2>/dev/null && printf '10\tno container or VM build in the tracked files\n'
    [ -f "$sd/TASKS.md" ] || printf '11\tno TASKS.md\n'
    vge "$sv" 2.22.0 && [ "$stv" -eq 0 ] && printf '13\tthe settings moved to standard.toml in an earlier upgrade\n'
    vge "$sv" 2.23.0 && printf '14\ttaken with the 2.23.0 upgrade\n'
    return 0
}
HEAD1='# Handoff: llm_slop_rules '
base=$(git -C "$HERE" rev-parse --short HEAD 2>/dev/null)
list=$(mktemp); new=$(mktemp); hits=$(mktemp); nerr=$(mktemp); unread=0
trap 'rm -f "$list" "$new" "$hits" "$nerr"' EXIT
TAB=$(printf '\t')
sh "$HERE/tools/status.sh" --behind | awk '{ print $0 "\tupgrade\t-" }' >| "$list"
sh "$HERE/tools/status.sh" --due >> "$list"
light=0; wrote=0; refreshed=0; kept=0; foreign=0; refused=0; adopt=0
name_of() { text "$1" | sed -n 's/^Standard: \([a-z_]*\) v.*/\1/p' | head -n 1; }
own=$(name_of "$HERE/templates/CLAUDE.md")
# A folder that nobody named, only found beside this one, counts when it is a real one of the user's that nobody else
# can write to or swap: beside a checkout in a shared folder anybody can put one (2.43.2, 2.43.3, auditer's review). A link is
# no folder here, and one that is not there could be anybody's a moment later.
ours() { sh "$HERE/release/scripts/own-folder" "$1"; }
while IFS="$TAB" read -r d kind why; do
    [ -d "$d" ] || continue
    out="$d/standard_handoff.md"
    [ -n "$outdir" ] && out="$outdir/$(printf '%s' "$d" | sed 's/[^A-Za-z0-9._]/-/g').md"
    if [ "$kind" = upgrade ]; then
        v=$(text "$d/CLAUDE.md" | grep -o '^Standard: \(llm_vibecoding_standard\|llm_slop_rules\) v[0-9.]*' \
            | grep -o '[0-9][0-9.]*$' | head -n 1)
        [ -n "$v" ] || v=pre-1.0
        kit=$HERE; stamp=$(name_of "$d/CLAUDE.md")
        if [ -n "$stamp" ] && [ -n "$own" ] && [ "$stamp" != "$own" ]; then
            kit=${STANDARD_OTHER_KIT:-}
            if [ -z "$kit" ]; then
                kit=$(dirname "$(realpath "$HERE")")/llm_slop_rules_public
                if ! open=$(ours "$kit"); then
                    refused=$((refused + 1))
                    say "handoff: refused $out: $kit is not used:" \
                        "${open:+others can write to }${open:-it is a link, not yours or not there}:" \
                        "name the kit in STANDARD_OTHER_KIT" >&2
                    continue
                fi
            fi
            if [ "$(name_of "$kit/templates/CLAUDE.md")" != "$stamp" ] \
                    || [ "$(cat "$kit/VERSION" 2>/dev/null)" != "$CUR" ]; then
                refused=$((refused + 1))
                say "handoff: refused $out: $d is stamped $stamp, and $kit is no copy of it at $CUR (STANDARD_OTHER_KIT)" >&2
                continue
            fi
        fi
        if text "$d/CLAUDE.md" | grep '^Standard: .*(profile: light)$' > /dev/null; then
            light=$((light + 1))
            # `make` reads a `$` in it once more, and a double quote ends the recipe's (2.41.0, auditer's review).
            case $d in *[\$\`\"\\]*)
                say "handoff: light, no letter and no command for $d: \$, a backtick, \" or \\ in a folder's name; rename it"
                continue ;; esac
            say "handoff: light, no letter; one command: make -C '$(realpath "$kit" | sed "s/'/'\\\\''/g")'" \
                "upgrade DEST='$(printf '%s' "$d" | sed "s/'/'\\\\''/g")'"
            continue
        fi
        tpl="$kit/templates/handoff-upgrade.md"; step=7
    else kit=$HERE; v=adoption; tpl="$HERE/templates/handoff-adopt.md"; step=6; fi
    was=
    if [ -L "$out" ] || { [ -e "$out" ] && [ ! -f "$out" ]; }; then
        foreign=$((foreign + 1)); say "handoff: $out is a link or no file, left alone" >&2
        continue
    fi
    if [ -z "$outdir" ] && [ -e "$out" ]; then
        # A handoff is never committed (rule 24): one that git tracks came with somebody's commit, whatever it says.
        case $(sh "$HERE/tools/held.sh" "$d" standard_handoff.md) in
            no) ;;
            yes)
                foreign=$((foreign + 1))
                say "handoff: $out is tracked by git there, so it came with a commit: left alone, and not to be followed" >&2
                continue ;;
            *)
                foreign=$((foreign + 1)); say "handoff: git cannot say whether $out came with a commit: left alone" >&2
                continue ;;
        esac
        h=$(head -n 1 "$out")
        case "$h" in
            "$HEAD1$v -> $CUR ("*) kept=$((kept + 1)); say "handoff: $out is current, kept"; continue ;;
            "$HEAD1"*" -> "*)
                if grep -q 'Written by `make handoff`' "$out"; then was=${h#"$HEAD1"}; was=${was% (*}
                else foreign=$((foreign + 1)); say "handoff: $out not written by this tool, left alone"; continue; fi ;;
            *) foreign=$((foreign + 1)); say "handoff: $out not written by this tool, left alone"; continue ;;
        esac
    fi
    class=pick
    [ -r "$MAP" ] && class=$(awk -F '\t' -v n="$(basename "$d")" '$1 == n { found = 1
        print ($2 == $1) ? "ruled" : ($2 == "a private repo") ? "owner" : "pick"; exit }
        END { if (!found) print "pick" }' "$MAP")
    label=
    [ -r "$MAP" ] && label=$(awk -F '\t' -v n="$(basename "$d")" '!/^#/ && $1 == n && $2 != $1 { print $2; exit }' "$MAP")
    # Path to this repo: its real path, the same for every receiver (2.17.1, owner: "not relative,
    # real path"; "../" held only for siblings, and repos sit outside ~/playground/claude too).
    std=$(realpath "$kit")
    # The slice ends at the receiver's version; [Unreleased] is not part of any version.
    if [ "$v" = adoption ]; then changes=
    elif [ "$v" = pre-1.0 ]; then
        changes="This repo predates the stamp, so every entry in \`$std/CHANGELOG.md\` is new to it.
The steps above are the whole upgrade; \`$std/README.md\` is the current text of the rules."
    else
        asks=$(awk -v from="## [$v]" 'index($0, from) == 1 { exit }
            /^## \[Unreleased\]/ { rel = 0; on = 0; next }
            /^## \[/ { rel = 1; on = 0; ver = $2; gsub(/[][]/, "", ver); next }
            rel && /^### / { on = $0 ~ /^### (Asked of|Report back|Migration)/
                if (on) print "### " ver ": " substr($0, 5); next }
            rel && on' "$kit/CHANGELOG.md")
        changes="The full record is the standard's CHANGELOG, its entries above \`## [$v]\`, read there:
\`$std/CHANGELOG.md\`. What they ask of this repo, copied:"
        [ -n "$asks" ] && changes="$changes

$asks" || changes="$changes nothing; the steps above are the whole upgrade."
    fi
    skip=
    [ "$kind" = upgrade ] && [ "$v" != pre-1.0 ] && skip=$(skips "$d" "$v")
    # The slice goes through the environment: awk -v reads backslash escapes, and 2.23.0's entry holds a ` \`
    # (the dry run warned 202 times and the handoffs would have lost it).
    # The class step of an adoption: the upgrade template's block for this class, its "7. " dropped.
    classtext=$(awk -v c="$class" '$0 == "<!-- class-" c " -->" { on = 1; next }
        $0 == "<!-- /class-" c " -->" { exit }  on { if (!n++) sub(/^7\. /, ""); print }' "$kit/templates/handoff-upgrade.md")
    # An adoption handoff opens on what the repo holds: a CLAUDE.md with no stamp, or a DESIGN.md alone (2.25.0).
    cm=claude; [ -f "$d/CLAUDE.md" ] || cm=noclaude
    CHANGES=$changes CLASSTEXT=$classtext WHY=$why SKIP=$skip awk -v from="$v" -v to="$CUR" -v here="$std" \
        -v date="$(date +%F)" -v base="$base" -v class="$class" -v label="$label" -v kind="$kind" -v cm="$cm" '
        BEGIN { ns = split(ENVIRON["SKIP"], sl, "\n")
                for (i = 1; i <= ns; i++) {
                    t = index(sl[i], "\t"); if (t) SK[substr(sl[i], 1, t - 1)] = substr(sl[i], t + 1) } }
        /^<!-- (existing|new) -->$/ { kb = substr($0, 6, length($0) - 9); next }
        /^<!-- \/(existing|new) -->$/ { kb = ""; next }
        kb != "" && kb != kind { next }
        /^<!-- (claude|noclaude) -->$/ { mb = substr($0, 6, length($0) - 9); next }
        /^<!-- \/(claude|noclaude) -->$/ { mb = ""; next }
        mb != "" && mb != cm { next }
        /<CLASS>$/ { sub(/<CLASS>$/, ""); $0 = $0 ENVIRON["CLASSTEXT"] }
        /<WHY>/ { i = index($0, "<WHY>"); $0 = substr($0, 1, i - 1) ENVIRON["WHY"] substr($0, i + 5) }
        /^<!-- pre-1.0 -->$/ { pre = 1; next }   /^<!-- \/pre-1.0 -->$/ { pre = 0; next }
        /^<!-- relabelled -->$/ { rl = 1; next } /^<!-- \/relabelled -->$/ { rl = 0; next }
        rl && label == "" { next }
        /^<!-- stamped -->$/ { st = 1; next }    /^<!-- \/stamped -->$/ { st = 0; next }
        /^<!-- class-[a-z]+ -->$/ { cb = substr($0, 12, length($0) - 15); next }
        /^<!-- \/class-[a-z]+ -->$/ { cb = ""; next }
        pre && from != "pre-1.0" { next }
        st && from == "pre-1.0" { next }
        cb != "" && cb != class { next }
        drop && /^ / { next }
        { drop = 0 }
        /^[0-9]+\. / { n = $0; sub(/\..*/, "", n)
            if (n in SK) { print n ". Nothing to do here: " SK[n] "."; drop = 1; dropped++; next } }
        /^<CHANGES>$/ { print ENVIRON["CHANGES"]; next }
        { gsub(/<FROM>/, from); gsub(/<TO>/, to); gsub(/<STANDARD>/, here); gsub(/<DATE>/, date)
          gsub(/<BASE>/, base); gsub(/<LABEL>/, label); print }' \
        "$tpl" >| "$new" || { say "handoff: could not render for $d" >&2; continue; }
    what="$v -> $CUR; step $step: $class"; [ "$v" = adoption ] && what="adoption ($kind) -> $CUR; step $step: $class"
    if [ -n "$skip" ]; then
        sn=$(printf '%s\n' "$skip" | cut -f1 | tr '\n' ' ' | sed 's/ $//')
        case $sn in *" "*) what="$what; nothing to do in steps $sn" ;; *) what="$what; nothing to do in step $sn" ;; esac
    fi
    nrc=0; sh "$HERE/tools/names-check.sh" "$new" >| "$hits" 2>| "$nerr" || nrc=$?
    if [ "$nrc" -eq 3 ]; then unread=$((unread + 1))
    elif [ "$nrc" -ne 0 ]; then
        cat "$nerr" >&2
        refused=$((refused + 1))
        say "handoff: refused $out: the text names a relabelled project, label map line(s)" \
            "$(sed -n 's/^FAIL name:\([0-9]*\) .*/\1/p' "$hits" | sort -un | tr '\n' ' ')- write the label in CHANGELOG.md" >&2
        continue
    fi
    if [ -n "$outdir" ]; then
        cat "$new" >| "$out" && wrote=$((wrote + 1)) && say "handoff: rendered $out ($what)"
        continue
    fi
    if [ "$dry" -eq 1 ]; then
        if [ -n "$was" ]; then refreshed=$((refreshed + 1))
            say "handoff: would rewrite $out (was $was, now $what)"
        else wrote=$((wrote + 1)); say "handoff: would write $out ($what)"; fi
        [ "$v" = adoption ] && adopt=$((adopt + 1))
        continue
    fi
    if [ -n "$was" ]; then
        cat "$new" >| "$out" && refreshed=$((refreshed + 1)) \
            && say "handoff: rewrote $out (was $was, now $what)" || continue
    else
        cat "$new" > "$out" && wrote=$((wrote + 1)) && say "handoff: wrote $out ($what)" || continue
    fi
    [ "$v" = adoption ] && adopt=$((adopt + 1))
done < "$list"
if [ -n "$outdir" ]; then
    # The sizes of what was rendered: the measure T-029's done-when names.
    find "$outdir" -maxdepth 1 -name '*.md' -type f -exec wc -c {} + | awk '$2 != "total" { print $1 }' | sort -n \
        | awk -v n="$wrote" -v d="$outdir" '{ s[NR] = $1 } END { if (!NR) { print "handoff: rendered 0 files into " d; exit }
            m = NR % 2 ? s[(NR + 1) / 2] : (s[NR / 2] + s[NR / 2 + 1]) / 2
            printf "handoff: rendered %d files into %s; median %d bytes, largest %d\n", n, d, m, s[NR] }'
elif [ "$dry" -eq 1 ]; then verb="would write"
else verb=wrote; fi
[ -n "$outdir" ] || say "handoff: $verb $wrote new, $refreshed rewritten (stale); kept $kept current, left $foreign alone;" \
    "$adopt of the written ones ask to adopt; $light light ones need the one command above"
[ "$unread" -eq 0 ] || say "handoff: names were not checked in $unread of them: $(tail -n 1 "$nerr")" >&2
[ "$refused" -eq 0 ] || { say "handoff: refused $refused (a relabelled name in the text)" >&2; exit 1; }
