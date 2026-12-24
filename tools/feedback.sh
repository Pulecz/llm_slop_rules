#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# feedback.sh - pull every `## Standard feedback` section from adopters' journal entries.
# Usage: sh tools/feedback.sh   (PLAYGROUND defaults to ~/playground). Read-only; adopters
# write the section in their own repo (docs/journal/TEMPLATE.md), nothing is sent here.
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
n=0
sh "$HERE/tools/status.sh" --paths | while IFS= read -r d; do
    for j in "$d"/docs/journal/[0-9]*.md; do
        [ -f "$j" ] || continue
        grep -q '^## Standard feedback' "$j" || continue
        printf '== %s/%s\n' "$(basename "$d")" "${j#"$d"/}"
        awk '/^## Standard feedback/ { on = 1; next } /^## / { on = 0 } on && NF' "$j"
    done
done | sh "$HERE/tools/plain.sh"
