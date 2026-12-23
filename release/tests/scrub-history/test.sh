#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# test.sh - scripts/scrub-history on the synthetic fixture, then the inputs it must refuse.
#
#   sh tests/scrub-history/test.sh
#
# Prints one line per assertion, `ok` or `FAIL`; exit 1 on any FAIL.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
scrub="$here/../../scripts/scrub-history"
dir=$(mktemp -d); trap 'rm -rf -- "$dir"' EXIT INT TERM
export GIT_CONFIG_NOSYSTEM=1 HOME="$dir/home"; mkdir -p "$HOME"
sh "$here/fixture.sh" "$dir/f" "$HOME" >/dev/null
f="$dir/f"; fact() { awk -v k="$1" '$1 == k { print $2 }' "$f/facts"; }
export PUBLIC_RELEASE_LABELS="$f/labels.tsv"
rc=0
say() { if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2"; rc=1; fi; }
is() { if [ "$2" = "$3" ]; then say ok "$1"; else say fail "$1: expected '$3', got '$2'"; fi; }
# status <cmd...>: run, record the exit code in $st, stderr in $dir/err.
status() { set +e; "$@" >/dev/null 2>"$dir/err"; st=$?; set -e; }

before=$(git -C "$f/source" for-each-ref --format='%(objectname) %(refname)')
status sh "$scrub" "$f/source" "$dir/out" "$f/owners" "$f/foreign"
if [ "$st" -ne 0 ]; then
    say fail "scrub-history stopped ($st): $(cat "$dir/err")"; sed -n '/^FAIL/p' "$dir/out/report" 2>/dev/null || true
    echo "test: FAIL"; exit 1
fi
say ok "scrub-history ran, its own checks PASS"
grep -q '^scrub-history: PASS$' "$dir/out/report" && say ok "the report ends PASS" || say fail "the report does not end PASS"
is "the source repo is untouched" "$(git -C "$f/source" for-each-ref --format='%(objectname) %(refname)')" "$before"
git -C "$f/source" bundle verify -q "$dir/out/old.bundle" >/dev/null 2>&1 && say ok "old.bundle verifies" || say fail "old.bundle does not verify"
is "repo.git has no remote" "$(git -C "$dir/out/repo.git" remote | wc -l)" 0
is "repo.git holds only the new history (no old commit object)" \
    "$(git -C "$dir/out/repo.git" cat-file -e "$(fact cited)" 2>/dev/null && echo present || echo absent)" absent
[ ! -e "$dir/out/work" ] && say ok "the work dir is removed" || say fail "the work dir is left"

n() { git -C "$dir/out/repo.git" "$@"; }
new_of() { awk -v k="$1" '$1 == k { print $2 }' "$dir/out/commit-map"; }
cx=$(new_of "$(fact cited)"); c7=$(echo "$cx" | cut -c1-7)
j=$(n show main:journal.md)
is "the journal cites the new hash in full" "$(printf '%s\n' "$j" | sed -n 2p)" "fixed in $cx"
is "it cites it at 7 and 10 characters" "$(printf '%s\n' "$j" | sed -n 3p)" "see $c7 and $(echo "$cx" | cut -c1-10)"
is "a foreign hash goes through its map" "$(printf '%s\n' "$j" | sed -n 4p)" "upstream at 2222222"
is "a hex word citing nothing stays" "$(printf '%s\n' "$j" | sed -n 5p)" "not a hash: deadbeefcafe"
is "a hash opening a line" "$(printf '%s\n' "$j" | sed -n 6p)" "$c7 opens this line"
is "a message's subject cites the new hash" "$(n log -1 --format=%s main~4)" "journal; follow-up to $c7"
is "a hash opening a message line" "$(n log -1 --format=%b main~4 | sed -n 1p)" "$c7 opens this body line."
is "the Co-Authored-By trailer is kept" "$(n log -1 --format=%b main~4 | grep "^Co-Authored-By:")" "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
is "names: long before its prefix, short on word ends, a short name inside its label" \
    "$(n show main:notes.md | sed -n 1p)" "the a music player and a photo tool, a kit time, a tune finder in"
is "a home path" "$(n show main:notes.md | sed -n 2p)" "path ~/music"
is "the home directory, derived, only where it ends" "$(n show main:build.md)" "built in ~/src, not in ${HOME}z/src"
is "names inside longer words stay (nearmiss.md byte for byte)" "$(n rev-parse main:nearmiss.md)" "$(fact nearmiss_blob)"
is "a kept name replaces nothing (README.md byte for byte)" "$(n rev-parse main:README.md)" "$(fact readme_blob)"
kept=$(n cat-file blob main:zorblax_view-notes.md 2>/dev/null || true)    # the file name itself is kept too
is "a kept name that begins with a relabelled one stays, by _ and by -; the relabelled one and a longer one go" \
    "$(printf '%s\n' "$kept" | sed -n 1p)" "zorblax_view and zorblax-lens, a photo tool, a viewer add-on"
is "a kept name may run on, and starts a word" "$(printf '%s\n' "$kept" | sed -n 2p)" "zorblax_view_test.py, xzorblax_view"
# The script's two other passes, alone: the check for what is left, and a path whose kept name has a space.
printf 'zorblax_view_pro\ta viewer add-on\t0\t1\nzorblax_view\tzorblax_view\t3\t2\nzorblax two\tzorblax two\t3\t3\nzorblax\ta photo tool\t0\t4\n' > "$dir/rows"
echo 'zorblax_view_pro beside zorblax_view' | awk -v names="$dir/rows" -v mode=left -v kind=check -v counts="$dir/left" -f "$here/../../scripts/scrub-history.awk"
is "the check for what is left sees a relabelled name that begins with a kept one, and no kept one" "$(tr '\t\n' ' |' < "$dir/left")" "1 missed 1|"
is "a kept name keeps its space in a path" \
    "$(echo 'zorblax two/zorblax.md' | awk -v names="$dir/rows" -v mode=path -v kind=name -v counts="$dir/left" -f "$here/../../scripts/scrub-history.awk")" "zorblax two/a-photo-tool.md"
is "a binary stays, a name inside it too (logo.png)" "$(n rev-parse main:logo.png)" "$(fact logo_blob)"
is "CRLF line ends stay (crlf.txt)" "$(n rev-parse main:crlf.txt)" "$(fact crlf_blob)"
is "no trailing newline added" "$(n cat-file blob main:nonl.txt | od -An -c | tr -s ' ')" " a p h o t o t o o l"
is "a symlink's target" "$(n cat-file blob main:link)" "docs/a-photo-tool-notes.md"
is "a name in a file name" "$(n ls-tree -r --name-only main docs)" "docs/a-photo-tool-notes.md"
is "a stamp row before a version" "$(n show main:stamp.md | sed -n '1,2p' | tr '\n' '|')" "Standard: kitbag_kit 1.2.0|Standard: kitbag_kit v2|"
is "a stamp row without a version stays" "$(n show main:stamp.md | sed -n 3p)" "a kitbag_ or other repo skips this"
is "a name in a branch name" "$(n for-each-ref --format='%(refname)' refs/heads/a-music-player-dev)" "refs/heads/a-music-player-dev"
is "a name in a tag name and its message" "$(n cat-file tag a-photo-tool-1.0 | sed -n '3p;$p' | tr '\n' '|')" "tag a-photo-tool-1.0|release of a photo tool|"
is "the owner's tagger" "$(n cat-file tag a-photo-tool-1.0 | sed -n 's/^tagger //p' | cut -d' ' -f1,2,4)" "pubname <1234567+Pubhandle@users.noreply.github.com> +0000"
is "the owner's commits: public identity, same instant, UTC" "$(n log -1 --format='%an <%ae> %at %ad' --date=format:%z "$cx")" \
    "pubname <1234567+Pubhandle@users.noreply.github.com> $(git -C "$f/source" log -1 --format=%at "$(fact cited)") +0000"
is "an owner address in other capitals" "$(n log -1 --format='%ae' main~4)" "1234567+Pubhandle@users.noreply.github.com"
is "the contributor keeps name, address and offset" \
    "$(n log -1 --format='%an <%ae> %ad' --date=raw "$(new_of "$(fact contributor)")" | cut -d' ' -f1-3,5)" "Ada Contributor <ada@example.org> -0500"
is "HEAD still names main" "$(n symbolic-ref HEAD)" "refs/heads/main"
is "report: the stamp row's counts" "$(grep '"kitbag_kit" (stamp)' "$dir/out/report" | sed 's/^map line [0-9]* //')" \
    '"kitbag_kit" (stamp): replaced in blobs 2, messages 0, names 0, left without a version 1'
is "report: a binary holding a name is listed" "$(sed -n 's/^binaries holding a map name: \([0-9]*\).*/\1/p' "$dir/out/report")" 1
grep -q -F 'zorblax' "$dir/out/report" && say fail "the report prints a name" || say ok "the report prints no name"

is "without --drop, nothing is dropped" "$(n rev-parse -q --verify main:third/leaked/analysis.md >/dev/null && echo kept)" kept

# The drop list.
status sh "$scrub" --drop "$f/drops" "$f/source" "$dir/out-drop" "$f/owners" "$f/foreign"
is "scrub-history --drop runs, its checks PASS" "$st" 0
grep -q '^scrub-history: PASS$' "$dir/out-drop/report" && say ok "  the report ends PASS" || say fail "  the report does not end PASS"
d() { git -C "$dir/out-drop/repo.git" "$@"; }
is "every commit is kept" "$(d rev-list --all --count)" "$(git -C "$f/source" rev-list --all --count)"
is "no commit holds a dropped path" "$(d log --all --format= --name-only -m | grep -c -E '^(third/leaked/|derived\.gd$)' || true)" 0
is "the other files stay" "$(d ls-tree -r --name-only main | grep -c -x -e notes.md -e gravity.json -e turn.json)" 3
is "a line replaced, then its name rewritten" "$(d show main:gravity.json | sed -n 3p)" '  "note": "tuned by hand for a photo tool",'
is "a line removed" "$(d show main:turn.json | tr '\n' '|')" '{|  "bleed": 0.6,|  "y": 2|}|'
is "a CRLF line replaced, its CR kept" "$(d cat-file blob main:crlf-note.txt | od -An -c -w64 | tr -s ' ')" " k e e p \r \n c l e a n l i n e \r \n k e e p \r \n"
is "report: the directory row" "$(grep '^drop list line 2 ' "$dir/out-drop/report")" "drop list line 2 (path): left out of 2 changes"
is "report: the line rows" "$(grep -c '^drop list line [456] (line): rewrote 1 lines$' "$dir/out-drop/report")" 3
is "report: the message rows" "$(grep -c '^drop list line [78] (message): rewrote 1 lines$' "$dir/out-drop/report")" 2
# Against the run without a drop list: the message lines that differ, each hash made one word.
said() { git -C "$1/repo.git" log --topo-order --all --format=%B | sed -E 's/[0-9a-f]{7,40}/HASH/g'; }
said "$dir/out" > "$dir/said"; said "$dir/out-drop" > "$dir/said-drop"
is "a message's line replaced, another's removed, and the same line elsewhere kept" \
    "$(diff "$dir/said" "$dir/said-drop" | grep '^[<>]' | tr '\n' '|')" \
    '< HASH opens this body line.|< notes for a photo tool|> first notes for a photo tool|'
is "  a hash cited in a file follows the commit" "$(d show main:journal.md | sed -n 's/^fixed in //p')" \
    "$(awk -v k="$(fact cited)" '$1 == k { print $2 }' "$dir/out-drop/commit-map")"
is "report: a commit left with no change" "$(grep '^commits left with no change' "$dir/out-drop/report")" "commits left with no change: 1"
grep -q -F -e 'zorblax' -e 'leaked line' "$dir/out-drop/report" && say fail "the report prints drop list text" || say ok "the report prints no drop list text"
{ cat "$f/drops"; printf 'path\tnothere.md\nline\tturn.json\tno such line\n'
  printf 'message\t%s\tno such line\nmessage\t1234567\tnotes for zorblax\n' "$(fact cited)"; } > "$dir/drops-miss"
status sh "$scrub" --drop "$dir/drops-miss" "$f/source" "$dir/o-miss" "$f/owners" "$f/foreign"
is "a drop row that matches nothing fails a check (exit 1)" "$st" 1
is "  each such row counted" "$(grep 'drop list rows that matched nothing' "$dir/o-miss/report")" "FAIL  drop list rows that matched nothing: old 0, new 4"
for row in 'path\t/abs.md' 'path\tdocs/../x' 'line\tturn.json' 'line\tdocs/\tx' 'drop\tx' 'path\ta\tb' \
    'message\t1234567' 'message\t123456\tx' 'message\tHEAD\tx'; do
    printf "$row\n" > "$dir/badrow"
    status sh "$scrub" --drop "$dir/badrow" "$f/source" "$dir/o-row" "$f/owners"
    is "the drop row '$row' is refused (exit 2)" "$st" 2
    [ ! -e "$dir/o-row" ] && say ok "  and nothing is written" || say fail "  and $dir/o-row was written"
done
status sh "$scrub" --drop "$dir/nodrops" "$f/source" "$dir/o-nodrops" "$f/owners"
is "a missing drop list is refused (exit 2)" "$st" 2

# Refused inputs.
status sh "$scrub" "$f/source" "$dir/out" "$f/owners"
is "an existing out dir is refused (exit 2)" "$st" 2
for flag in 'short name' 'ruled ' 'Ruled'; do
    awk -F '\t' -v OFS='\t' -v fl="$flag" '$3 == "ruled" { $3 = fl } { print }' "$f/labels.tsv" > "$dir/badmap"
    status env PUBLIC_RELEASE_LABELS="$dir/badmap" sh "$scrub" "$f/source" "$dir/o-flag" "$f/owners"
    is "the flag '$flag' is refused (exit 2)" "$st" 2
    [ ! -e "$dir/o-flag" ] && say ok "  and nothing is written" || say fail "  and $dir/o-flag was written"
done
{ cat "$f/labels.tsv"; printf 'kip\ta kettle\truled\n'; } > "$dir/dupmap"
status env PUBLIC_RELEASE_LABELS="$dir/dupmap" sh "$scrub" "$f/source" "$dir/o-dup" "$f/owners"
is "a name in two rows is refused (exit 2)" "$st" 2
status env PUBLIC_RELEASE_LABELS="$dir/nomap" sh "$scrub" "$f/source" "$dir/o-nomap" "$f/owners"
is "a missing map is refused (exit 2)" "$st" 2

# Small repos for the inputs only a repo can carry.
mini() {
    rm -rf -- "$dir/m"; git init -q -b main "$dir/m"
    git -C "$dir/m" config user.name pubname; git -C "$dir/m" config user.email 1234567+Pubhandle@users.noreply.github.com
    git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit -q --allow-empty -m "$1"
}
mini 'base'; printf 'x\n' > "$dir/m/$(printf 'a\tb')"; git -C "$dir/m" add -A
git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit -q -m 'a tab in a path'
status sh "$scrub" "$dir/m" "$dir/o-tab" "$f/owners"
is "a path with a tab is refused (exit 2)" "$st" 2
mini 'base'; git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test notes add -m 'a note' HEAD
status sh "$scrub" "$dir/m" "$dir/o-notes" "$f/owners"
is "refs/notes is refused (exit 2)" "$st" 2
mini 'cites 1111111 upstream'
{ cat "$f/foreign"; echo "1111111aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 3333333333333333333333333333333333333333"; } > "$dir/ambig"
status sh "$scrub" "$dir/m" "$dir/o-ambig" "$f/owners" "$dir/ambig"
is "an ambiguous cited prefix stops the run (exit 3)" "$st" 3
mini 'base'; git -C "$dir/m" branch a-photo-tool; git -C "$dir/m" branch zorblax
status sh "$scrub" "$dir/m" "$dir/o-clash" "$f/owners"
is "a ref renamed onto another ref's name is refused (exit 2)" "$st" 2

# The public identity is the source clone's.
mini 'base'; git -C "$dir/m" config --unset user.email
status sh "$scrub" "$dir/m" "$dir/o-unset" "$f/owners"
is "an unset user.email is refused (exit 2)" "$st" 2
is "  saying it is unset" "$(grep -c 'user.name or user.email unset' "$dir/err")" 1
mini 'base'; git -C "$dir/m" config user.email pubname@fixturebox.test
status sh "$scrub" "$dir/m" "$dir/o-mail" "$f/owners"
is "a user.email not noreply is refused (exit 2)" "$st" 2
mini 'base'; git -C "$dir/m" config user.name ZORBLAX
status sh "$scrub" "$dir/m" "$dir/o-name" "$f/owners"
is "a user.name the map replaces is refused (exit 2)" "$st" 2
[ ! -e "$dir/o-unset" ] && [ ! -e "$dir/o-mail" ] && [ ! -e "$dir/o-name" ] && say ok "  and nothing is written" || say fail "  an out dir was written"

[ "$rc" -eq 0 ] && echo "test: PASS" || echo "test: FAIL"
exit "$rc"
