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
# keeps the session's pick (public_release_standard D-036).
# Names (2.21.0): every rendered file goes through tools/names-check.sh first; one that names a
# project the label map relabels is not written (the map lines are printed, never the name) and
# the run exits 1. A receiver whose own row is relabelled is told the label the text gives it.
set -u
set -C
HERE=$(cd "$(dirname "$0")/.." && pwd)
CUR=$(cat "$HERE/VERSION")
MAP=${XDG_CONFIG_HOME:-$HOME/.config}/public_release_standard/labels.tsv
dry=0; [ "${1:-}" = --dry ] && dry=1
HEAD1='# Handoff: llm_slop_rules '
base=$(git -C "$HERE" rev-parse --short HEAD 2>/dev/null)
list=$(mktemp); new=$(mktemp); hits=$(mktemp)
trap 'rm -f "$list" "$new" "$hits"' EXIT
TAB=$(printf '\t')
sh "$HERE/tools/status.sh" --behind | awk '{ print $0 "\tupgrade\t-" }' >| "$list"
sh "$HERE/tools/status.sh" --due >> "$list"
wrote=0; refreshed=0; kept=0; foreign=0; refused=0; adopt=0
while IFS="$TAB" read -r d kind why; do
    [ -d "$d" ] || continue
    out="$d/standard_handoff.md"
    if [ "$kind" = upgrade ]; then
        v=$(grep -o '^Standard: \(llm_vibecoding_standard\|llm_slop_rules\) v[0-9.]*' "$d/CLAUDE.md" 2>/dev/null \
            | grep -o '[0-9][0-9.]*$')
        [ -n "$v" ] || v=pre-1.0
        tpl="$HERE/templates/handoff-upgrade.md"; step=7
    else v=adoption; tpl="$HERE/templates/handoff-adopt.md"; step=6; fi
    was=
    if [ -e "$out" ]; then
        h=$(head -n 1 "$out")
        case "$h" in
            "$HEAD1$v -> $CUR ("*) kept=$((kept + 1)); echo "handoff: $out is current, kept"; continue ;;
            "$HEAD1"*" -> "*)
                if grep -q 'Written by `make handoff`' "$out"; then was=${h#"$HEAD1"}; was=${was% (*}
                else foreign=$((foreign + 1)); echo "handoff: $out not written by this tool, left alone"; continue; fi ;;
            *) foreign=$((foreign + 1)); echo "handoff: $out not written by this tool, left alone"; continue ;;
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
    std=$(realpath "$HERE")
    # The slice ends at the receiver's version; [Unreleased] is not part of any version.
    if [ "$v" = adoption ]; then changes=
    elif [ "$v" = pre-1.0 ]; then
        changes="This repo predates the stamp, so every entry in \`$std/CHANGELOG.md\` is new to it.
The steps above are the whole upgrade; \`$std/README.md\` is the current text of the rules."
    else changes=$(awk -v from="## [$v]" 'index($0, from) == 1 { exit }
        /^## \[Unreleased\]/ { next }  /^## \[/ { started = 1 }  started' "$HERE/CHANGELOG.md"); fi
    # The slice goes through the environment: awk -v reads backslash escapes, and 2.23.0's entry holds a ` \`
    # (the dry run warned 202 times and the handoffs would have lost it).
    # The class step of an adoption: the upgrade template's block for this class, its "7. " dropped.
    classtext=$(awk -v c="$class" '$0 == "<!-- class-" c " -->" { on = 1; next }
        $0 == "<!-- /class-" c " -->" { exit }  on { if (!n++) sub(/^7\. /, ""); print }' "$HERE/templates/handoff-upgrade.md")
    # An adoption handoff opens on what the repo holds: a CLAUDE.md with no stamp, or a DESIGN.md alone (2.25.0).
    cm=claude; [ -f "$d/CLAUDE.md" ] || cm=noclaude
    CHANGES=$changes CLASSTEXT=$classtext WHY=$why awk -v from="$v" -v to="$CUR" -v here="$std" \
        -v date="$(date +%F)" -v base="$base" -v class="$class" -v label="$label" -v kind="$kind" -v cm="$cm" '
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
        /^<CHANGES>$/ { print ENVIRON["CHANGES"]; next }
        { gsub(/<FROM>/, from); gsub(/<TO>/, to); gsub(/<STANDARD>/, here); gsub(/<DATE>/, date)
          gsub(/<BASE>/, base); gsub(/<LABEL>/, label); print }' \
        "$tpl" >| "$new" || { echo "handoff: could not render for $d" >&2; continue; }
    what="$v -> $CUR; step $step: $class"; [ "$v" = adoption ] && what="adoption ($kind) -> $CUR; step $step: $class"
    if ! sh "$HERE/tools/names-check.sh" "$new" >| "$hits"; then
        refused=$((refused + 1))
        echo "handoff: refused $out: the text names a relabelled project, label map line(s)" \
            "$(sed -n 's/^FAIL name:\([0-9]*\) .*/\1/p' "$hits" | sort -un | tr '\n' ' ')- write the label in CHANGELOG.md" >&2
        continue
    fi
    if [ "$dry" -eq 1 ]; then
        if [ -n "$was" ]; then refreshed=$((refreshed + 1))
            echo "handoff: would rewrite $out (was $was, now $what)"
        else wrote=$((wrote + 1)); echo "handoff: would write $out ($what)"; fi
        [ "$v" = adoption ] && adopt=$((adopt + 1))
        continue
    fi
    if [ -n "$was" ]; then
        cat "$new" >| "$out" && refreshed=$((refreshed + 1)) \
            && echo "handoff: rewrote $out (was $was, now $what)" || continue
    else
        cat "$new" > "$out" && wrote=$((wrote + 1)) && echo "handoff: wrote $out ($what)" || continue
    fi
    [ "$v" = adoption ] && adopt=$((adopt + 1))
done < "$list"
[ "$dry" -eq 1 ] && verb="would write" || verb=wrote
echo "handoff: $verb $wrote new, $refreshed rewritten (stale); kept $kept current, left $foreign alone;" \
    "$adopt of the written ones ask to adopt"
[ "$refused" -eq 0 ] || { echo "handoff: refused $refused (a relabelled name in the text)" >&2; exit 1; }
