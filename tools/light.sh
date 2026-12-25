#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# light.sh: the light version of the standard (2.40.0, README "Full or light"): one block in CLAUDE.md that this script
# owns, the checks of the rules below, `make start`. `make adopt PROFILE=light` and `make upgrade` call it.
#   sh tools/light.sh adopt <repo>           into a repo without the standard; what is there already is kept
#   sh tools/light.sh verify <repo>          exit 0: the block is as it was written, 1: edited or not there
#   sh tools/light.sh block <repo>           write this version's block in place of the old one
#   sh tools/light.sh switch <repo> <light|code>   from full to light, or back; the same as it is: nothing to do
# The repo may be somebody else's: nothing of it is run, git reads it through tools/git-read.sh, and its text is printed
# through tools/plain.sh.
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
T=$HERE/templates
RULES="4 16 18 20 21 24 25 26 36 37 39 41 45"
version=$(cat "$HERE/VERSION")
what=${1:-}
[ -d "${2:-}" ] || { echo "light: ${what:-this} needs a repo" >&2; exit 2; }
D=$(cd "$2" && pwd)
C=$D/CLAUDE.md
w=$(mktemp -d)
trap 'rm -rf -- "$w"' EXIT
trap 'exit 1' HUP INT TERM
sum() { if command -v sha256sum > /dev/null 2>&1; then sha256sum; else shasum -a 256; fi | cut -c 1-12; }
is_light() { grep -q '^Standard: .*(profile: light)$' "$C" 2> /dev/null; }
plain() { sh "$HERE/tools/plain.sh"; }
say() { printf 'light: %s\n' "$*" | plain; }
no() { printf 'light: %s\n' "$*" | plain >&2; exit 1; }
gitr() { sh "$HERE/tools/git-read.sh" -C "$D" "$@"; }
sh "$HERE/tools/dest-check.sh" light "$D" CLAUDE.md DESIGN.md TASKS.md TODO_human.md JOURNAL.md POSTMORTEM.md standard.toml \
    docs/rules.md docs/journal/TEMPLATE.md spikes/README.md .claude/settings.json

# The heading over the rule lines is this kit's template's: the public kit's is a shorter one.
RULES_HEAD=$(sed -n '/^## Rules$/p; /^## Rules of the standard$/p' "$T/CLAUDE.md" | head -n 1)
[ -n "$RULES_HEAD" ] || no "$T/CLAUDE.md has no heading over its rule lines"
export RULES_HEAD

start_command() { # what prints the start of a session here; a `start` of the project's own stays what it is
    for f in GNUmakefile makefile Makefile justfile Justfile .justfile; do
        [ -f "$D/$f" ] || continue
        case $f in
            *akefile) tool='make'; from='^-?include .*standard\.mk' ;;
            *) tool='just'; from='^import .*standard\.just' ;;
        esac
        grep -qE "$from" "$D/$f" || continue
        grep -qE '^([^#:=]* )?start( [^:=]*)?:([^=]|$)' "$D/$f" || { echo "$tool start"; return; }
    done
    echo "sh scripts/check-standard.sh --start"
}
new_block() { # this version's block, its sum in the last line
    sed "s/<STANDARD_VERSION>/$version/; /^<!-- \/standard -->\$/d; s|\`make start\`|\`$(start_command)\`|" \
        "$T/light/block.md" > "$w/block"
    cat "$w/block"; printf '<!-- /standard: %s -->\n' "$(sum < "$w/block")"
}
# The block's first line and its last, whole. One pattern each, for whoever looks: with two, a line that only began like
# the last one ended the block for some and not for others (2.41.0, auditer's review).
export FIRST='^<!-- standard: light; .* -->$' LAST='^<!-- /standard: [0-9a-f]* -->$'
marks() { # each once and in this order
    [ "$(awk '$0 ~ ENVIRON["FIRST"] { s = s "a" } $0 ~ ENVIRON["LAST"] { s = s "z" } END { print s }' "$C")" = az ]
}
verify() { # the block's lines give the sum its last line names
    marks || return 1
    want=$(awk '$0 ~ ENVIRON["LAST"] { print $3 }' "$C")
    [ "$(awk '$0 ~ ENVIRON["LAST"] { exit } $0 ~ ENVIRON["FIRST"] { on = 1 } on' "$C" | sum)" = "$want" ]
}
in_place_of_block() { # in_place_of_block <file>: it instead of the block, the project's own lines as they are
    marks || no "the first and the last line of the block are not both in CLAUDE.md, once each, so nothing says where it" \
        "ends. Put them back as $T/light/block.md has them, the last one as '<!-- /standard: 0 -->', then FORCE=1"
    awk -v f="$1" '$0 ~ ENVIRON["FIRST"] { while ((getline l < f) > 0) print l; skip = 1 }
        !skip { print } $0 ~ ENVIRON["LAST"] { skip = 0 }' "$C" > "$w/claude"
    cat "$w/claude" > "$C"
}
put() { # put <template> <path in the repo>: a file already there is kept
    if [ -e "$D/$2" ]; then say "kept $2 as it is"; return; fi
    mkdir -p "$(dirname "$D/$2")"; cat "$1" > "$D/$2"; say "wrote $2"
}
refuse_commands() {
    if [ -e "$D/.claude/settings.json" ] && ! cmp -s "$T/light/settings.json" "$D/.claude/settings.json"; then
        say "kept .claude/settings.json; the commands it should refuse are in $T/light/settings.json"
    else put "$T/light/settings.json" .claude/settings.json; fi
}
adopted_line() { grep -E '^adopted = ' "$D/standard.toml" || grep -E '^# adopted = ' "$D/standard.toml" || true; }
adopted_fits() { # before anything is written: one line that can be set
    old=$(adopted_line)
    [ "$(printf '%s\n' "$old" | grep -c 'adopted = ')" = 1 ] || no "standard.toml needs one 'adopted =' line under [rules]"
    case $old in
        *'['*']'* | *'"all"'*) ;;
        *) no "the 'adopted =' list in standard.toml runs over more than one line: put it on one" ;;
    esac
}
adopted() { # adopted <the line for [rules] adopted>
    old=$(adopted_line)
    OLD=$old NEW=$1 awk '$0 == ENVIRON["OLD"] { print ENVIRON["NEW"]; next } { print }' "$D/standard.toml" > "$w/toml"
    cat "$w/toml" > "$D/standard.toml"
    case $old in '# '* | "adopted = [$(echo "$RULES" | sed 's/ /, /g')]") ;; *) say "standard.toml said: $old" ;; esac
}
hooks() { # the commit hook is a part of light: put there if none is. The script is this checkout's, never the repo's.
    gitr rev-parse --is-inside-work-tree > /dev/null 2>&1 || { say "no git here: run 'make hook' after git init"; return; }
    (cd "$D" && sh "$T/check-standard.sh" --hook renew) > "$w/hooks"
    if grep -q 'none installed' "$w/hooks"; then
        by='make'; [ -e "$D/Makefile" ] || [ -e "$D/makefile" ] || [ -e "$D/GNUmakefile" ] || by='just'
        (cd "$D" && sh "$T/check-standard.sh" --hook "$by") > "$w/hooks"
    fi
    sed 's/^/light: /' "$w/hooks" | plain
}
own_scripts() { # the hooks take the two scripts as they lie there, so they have to be this version's
    for f in check-standard.sh commit-msg.sh; do
        cmp -s "$T/$f" "$D/scripts/$f" \
            || no "$D/scripts/$f is not this version's: look at what changed, then copy $T/$f over it"
    done
}
template() { # template <from> <to>: the journal's form follows the version, unless the project changed it
    if cmp -s "$1" "$D/docs/journal/TEMPLATE.md"; then cat "$2" > "$D/docs/journal/TEMPLATE.md"
    else put "$2" docs/journal/TEMPLATE.md; fi
}

adopt() {
    [ ! -e "$D/standard.toml" ] && ! grep -qsE '^Standard: (llm_vibecoding_standard|llm_slop_rules) v' "$C" \
        || no "$D has the standard already; make upgrade PROFILE=light with the same DEST switches it"
    MAKEFLAGS='' make -s -C "$HERE" adopt PROFILE=code ONLY=tooling DEST="$D" RULES="$RULES" > "$w/adopt" \
        || { plain < "$w/adopt" >&2; exit 1; }
    grep -E '^adopt: .*(Makefile|justfile) exists' -A 3 "$w/adopt" | plain
    [ -e "$C" ] || printf '# CLAUDE.md - %s\n' "$(basename "$D")" > "$C"
    { new_block; echo; cat "$C"; } > "$w/claude"; cat "$w/claude" > "$C"
    [ -e "$D/DESIGN.md" ] || printf '# DESIGN\n' > "$D/DESIGN.md"
    if grep -q '^| D-[0-9]' "$D/DESIGN.md"; then say "kept DESIGN.md: its table of decisions is what a session's start prints"
    else { echo; cat "$T/light/DESIGN.md"; } >> "$D/DESIGN.md"; say "DESIGN.md has the two tables at its end"; fi
    put "$T/light/TASKS.md" TASKS.md
    # The queue is the full version's, its shape in the header; the two example items go.
    awk '/^## Run now/ { print "## Run now\n\n## Parked\n\n## Decide"; exit } { print }' "$T/TODO_human.md" > "$w/todo"
    put "$w/todo" TODO_human.md
    put "$T/light/journal.md" docs/journal/TEMPLATE.md
    refuse_commands
    hooks
    say "$version is in $D; commit it, and a session begins with '$(start_command)'"
}

held() { # the last commit has this file as it lies there
    id=$(gitr rev-parse -q --verify "HEAD:./$1") && [ "$id" = "$(git hash-object --stdin < "$D/$1")" ]
}
to_light() {
    own_scripts
    adopted_fits
    for f in CLAUDE.md standard.toml docs/rules.md; do
        [ ! -e "$D/$f" ] || held "$f" \
            || no "$f has changes that are in no commit, and the switch takes text out of it: commit first"
    done
    # Out go the stamp, the paragraph on what to read first, and the rule lines: the block replaces all three.
    { new_block; echo; awk '
        /^Standard: (llm_vibecoding_standard|llm_slop_rules) v/ { next }
        /^Guidance for LLM sessions in this repo/ { para = 1 }
        para { if ($0 == "") para = 0; next }
        $0 == ENVIRON["RULES_HEAD"] { rules = 1; next }
        rules && /^##? / { rules = 0 }
        rules { next }
        $0 == "" && blank { next }
        { blank = $0 == ""; print }' "$C"; } > "$w/claude"
    cat "$w/claude" > "$C"
    adopted "adopted = [$(echo "$RULES" | sed 's/ /, /g')]"
    if [ -f "$D/docs/rules.md" ]; then
        if sh "$HERE/tools/rules-doc.sh" --verify "$D/docs/rules.md"; then
            rm -- "$D/docs/rules.md"; say "took docs/rules.md away"
        else say "kept docs/rules.md: it was edited"; fi
    fi
    template "$T/journal-entry.md" "$T/light/journal.md"
    refuse_commands
    hooks
    say "$D is light now. CLAUDE.md below the block is the project's own: cut what repeats the block, such as a list of"
    say "documents to read first. JOURNAL.md stays as it is, and needs no new rows"
}

index_journal() { # a row in JOURNAL.md for each page that has none, newest first
    for f in "$D"/docs/journal/[0-9]*.md; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        id=$(basename "$f" | cut -c 1-4)
        ! grep -q "^| $id |" "$D/JOURNAL.md" || continue
        title=$(sed -n '1s/^# *[0-9]* *-* *//p' "$f" | tr '|' '/' | plain)
        day=$(grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' "$f" | head -n 1)
        ROW="| $id | ${day:-unknown} | $title | - | - |" awk '{ print }
            /^\|-+\|/ && !done { print ENVIRON["ROW"]; done = 1 }' "$D/JOURNAL.md" > "$w/index"
        cat "$w/index" > "$D/JOURNAL.md"
    done
}
to_full() {
    own_scripts
    adopted_fits
    verify || [ "${FORCE:-}" = 1 ] || no "the block in CLAUDE.md was edited; move your lines below it, or FORCE=1 drops them"
    { printf 'Standard: %s v%s\n\n' "$(sed -n 's/^Standard: \([a-z_]*\) v.*/\1/p' "$T/CLAUDE.md" | head -n 1)" "$version"
        awk '/^Guidance for LLM sessions/ { on = 1 } /^## Project$/ { on = 0 } $0 == ENVIRON["RULES_HEAD"] { on = 1; r = 1 }
            r && /^# / { exit } r && /^## / && $0 != ENVIRON["RULES_HEAD"] { exit } /^<!-- / { next } on' "$T/CLAUDE.md"
    } > "$w/head"
    in_place_of_block "$w/head"
    adopted '# adopted = "all"'
    sh "$HERE/tools/rules-doc.sh" "$D/docs/rules.md" code "$D/standard.toml"
    for f in JOURNAL.md POSTMORTEM.md; do
        NAME=$(basename "$D") awk '/^[|] 0000 [|] YYYY/ { next } NR == 1 && (i = index($0, "<Project>")) {
            $0 = substr($0, 1, i - 1) ENVIRON["NAME"] substr($0, i + 9) } { print }' "$T/$f" > "$w/$f"
        put "$w/$f" "$f"
    done
    index_journal
    put "$T/spikes-README.md" spikes/README.md
    template "$T/light/journal.md" "$T/journal-entry.md"
    hooks
    say "$D is full now. A session still fills in what light never had: the sections of $T/CLAUDE.md and $T/DESIGN.md"
}

case $what in
    adopt) adopt ;;
    verify) verify ;;
    block) new_block > "$w/new"; in_place_of_block "$w/new" ;;
    switch)
        case ${3:-} in
            light) if is_light; then say "$D is light already"; else to_light; fi ;;
            code) if is_light; then to_full; else say "$D is not light, nothing to switch"; fi ;;
            *) no "a switch goes to light or code, not ${3:-}" ;;
        esac ;;
    *) echo "light: adopt, verify, block or switch, not $what" >&2; exit 2 ;;
esac
