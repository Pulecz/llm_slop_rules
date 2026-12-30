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
is "a name in any case, the label with a capital where the name had one" "$(n show main:A-music-player.md | tr '\n' '|')" \
    "A photo tool opens, A photo tool shouts.|A kit, A kit-1 and skip, A tune finder in, Publicproj|"
is "the output is readable by its owner alone" "$(find "$dir/out" -perm /077 | wc -l)" 0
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
    'message\t1234567' 'message\t123456\tx' 'message\tHEAD\tx' 'person\tada@example.org\ta guest' \
    'person\tada@example.org\ta <guest>\tguest@app.invalid' 'person\tada@example.org\ta guest\tguest@example.com' \
    'person\tOwner@fixturebox.test\ta guest\tguest@app.invalid' 'person\tada@example.org\tKip\tguest@app.invalid'; do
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

# --after: an earlier result takes the new commits. The same ids as a full run gives, whatever the new commits are.
git clone -q --mirror "$f/source" "$dir/more.git"
for key in user.name user.email; do git -C "$dir/more.git" config "$key" "$(git -C "$f/source" config "$key")"; done
git clone -q "$dir/more.git" "$dir/work"
w() { git -C "$dir/work" -c user.name=x -c user.email=owner@fixturebox.test -c commit.gpgsign=false "$@"; }
printf 'Zorblax after %s\n' "$(fact cited)" > "$dir/work/later.md"
w rm -q notes.md; w add later.md; w commit -q -m "later, after $(fact cited | cut -c1-9)"
w merge -q --no-edit origin/zorblax-player-dev
w push -q origin main
reused="taken from the earlier result: $(wc -l < "$dir/out/commit-map") commits; the counts below are those of the other 2"
for how in after full; do
    set -- "$dir/more.git" "$dir/o-$how" "$f/owners" "$f/foreign"
    [ "$how" = full ] || set -- --after "$dir/out" "$@"
    status sh "$scrub" "$@"
    is "two commits more, $how: every check PASS" "$st $(tail -n 1 "$dir/o-$how/report")" "0 scrub-history: PASS"
done
is "  only the new ones were written" "$(sed -n 2p "$dir/o-after/report")" "$reused"
is "  the same ids either way" "$(cat "$dir/o-after/commit-map" "$dir/o-after/tag-map")" "$(cat "$dir/o-full/commit-map" "$dir/o-full/tag-map")"
is "  the same refs" "$(git -C "$dir/o-after/repo.git" for-each-ref)" "$(git -C "$dir/o-full/repo.git" for-each-ref)"
is "  the new repo stands alone" "$(git -C "$dir/o-after/repo.git" count-objects -v | grep -c '^alternate')" 0
is "  a hash cited in the new commit" "$(git -C "$dir/o-after/repo.git" show main:later.md)" "A photo tool after $cx"
status sh "$scrub" --after "$dir/out" --drop "$f/drops" "$f/source" "$dir/o-lists" "$f/owners" "$f/foreign"
is "other lists: a full run, said" "$st $(cat "$dir/err")" \
    "0 scrub-history: a full run, the earlier result is not added to: the lists, the identity or this program changed since"
cmp -s "$dir/o-lists/commit-map" "$dir/out-drop/commit-map" && say ok "  its ids are those of a run by itself" || say fail "  its ids differ"
head -n 1 "$f/owners" > "$dir/one-owner"
status sh "$scrub" --after "$dir/out" "$f/source" "$dir/o-owner" "$dir/one-owner" "$f/foreign"
is "  other owner addresses are other lists" "$st $(grep -c 'the lists, the identity' "$dir/err")" "0 1"
status env HOME="$dir" sh "$scrub" --after "$dir/out" "$f/source" "$dir/o-home" "$f/owners" "$f/foreign"
is "  another home directory too" "$st $(grep -c 'the lists, the identity' "$dir/err")" "0 1"
# A PASS belongs to the version of the checks that gave it: another version of the kit, or none that says so, begins again.
mkdir "$dir/kit"; ln -s "$(cd "$here/../.." && pwd)" "$dir/kit/release"; echo 1.0.0 > "$dir/kit/VERSION"
kit() { status sh "$dir/kit/release/scripts/scrub-history" "$@" "$f/owners" "$f/foreign"; }
kit "$f/source" "$dir/o-kit"; is "a run of version 1.0.0 of the kit" "$st" 0
kit --after "$dir/o-kit" "$f/source" "$dir/o-kit-same"
is "  the same version adds to it" "$st $(grep -c 'a full run' "$dir/err")" "0 0"
echo 1.0.1 > "$dir/kit/VERSION"; kit --after "$dir/o-kit" "$f/source" "$dir/o-kit-next"
is "  the next one does not" "$st $(grep -c 'a full run.*this program changed since' "$dir/err")" "0 1"
mv "$dir/kit/VERSION" "$dir/kit/aside"; kit --after "$dir/o-kit" "$f/source" "$dir/o-kit-none"
is "  nor one that does not say its version" "$st $(grep -c 'a full run.*no VERSION file' "$dir/err")" "0 1"
cmp -s "$dir/o-kit-next/commit-map" "$dir/o-kit/commit-map" && say ok "  the ids are the same" || say fail "  the ids differ"
status sh "$scrub" --after "$dir/o-miss" --drop "$dir/drops-miss" "$f/source" "$dir/o-bad" "$f/owners" "$f/foreign"
is "an earlier result with a failed check: a full run, said" "$st $(cut -d: -f3 "$dir/err")" "1  a check of it failed"
status sh "$scrub" --after "$dir/nowhere" "$f/source" "$dir/o-nowhere" "$f/owners"
is "an earlier result that is not there is refused (exit 2)" "$st" 2
[ ! -e "$dir/o-nowhere" ] && say ok "  and nothing is written" || say fail "  and $dir/o-nowhere was written"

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
# Folders that hold each other ten times over and end in an empty one: no path comes out, and the walk never ended.
mini 'base'; tree=$(git -C "$dir/m" mktree < /dev/null)
for level in 1 2 3 4 5 6 7 8 9; do
    tree=$(for i in 0 1 2 3 4 5 6 7 8 9; do printf '040000 tree %s\t%s\n' "$tree" "$i"; done | git -C "$dir/m" mktree)
done
git -C "$dir/m" update-ref refs/heads/main "$(git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test \
    commit-tree "$tree" -p HEAD -m "$level levels")"
status timeout 60 sh "$scrub" "$dir/m" "$dir/o-endless" "$f/owners"
is "folders without end are refused (exit 2)" "$st $(grep -c 'over 4000000 entries' "$dir/err")" "2 1"
mini 'base'; git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test notes add -m 'a note' HEAD
status sh "$scrub" "$dir/m" "$dir/o-notes" "$f/owners"
is "refs/notes is refused (exit 2)" "$st" 2
git clone -q --depth 1 "file://$dir/more.git" "$dir/shallow"
for key in user.name user.email; do git -C "$dir/shallow" config "$key" "$(git -C "$f/source" config "$key")"; done
status sh "$scrub" "$dir/shallow" "$dir/o-shallow" "$f/owners"
is "a shallow clone is refused (exit 2)" "$st $(grep -c shallow "$dir/err")" "2 1"
mini 'base, of zorblax'; git -C "$dir/m" checkout -q --detach
git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit -q --allow-empty -m 'on no branch'
status sh "$scrub" "$dir/m" "$dir/o-detached" "$f/owners"
is "a commit that only HEAD holds comes along" "$st $(git -C "$dir/o-detached/repo.git" log --format=%s HEAD | tr '\n' '|')" \
    "0 on no branch|base, of a photo tool|"
mini 'base'
git -C "$dir/m" branch other "$(git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit-tree \
    "$(git -C "$dir/m" rev-parse 'HEAD^{tree}')" -m 'a second root')"
status sh "$scrub" "$dir/m" "$dir/o-roots" "$f/owners"
is "a second root stays one" "$st $(git -C "$dir/o-roots/repo.git" rev-list --max-parents=0 --all --count)" "0 2"
add() { git -C "$dir/m" add -A; git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit -q -m "$1"; }
mini 'base'; printf 'run\n' > "$dir/m/run.sh"; add 'a script'; chmod +x "$dir/m/run.sh"; add 'its mode alone'
status sh "$scrub" "$dir/m" "$dir/o-mode" "$f/owners"
is "a commit that changes a mode alone" "$st $(git -C "$dir/o-mode/repo.git" ls-tree main run.sh | cut -c1-6)" "0 100755"
mini 'base'; printf 'x\n' > "$dir/m/kitbag_ 1.0.md"; add 'a name that a path keeps'
status sh "$scrub" "$dir/m" "$dir/o-left" "$f/owners"
is "a name that is left fails the last check (exit 1)" "$st $(grep -c '^FAIL  map names left in the new history: old 0, new 1$' "$dir/o-left/report")" "1 1"
# A history already rewritten comes out as it was, and a hash cited in it is no old one then.
mini 'base, of zorblax'
git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit -q --allow-empty -m "after $(git -C "$dir/m" rev-parse HEAD)"
status sh "$scrub" "$dir/m" "$dir/o-once" "$f/owners"
for key in user.name user.email; do git -C "$dir/o-once/repo.git" config "$key" "$(git -C "$f/source" config "$key")"; done
status sh "$scrub" "$dir/o-once/repo.git" "$dir/o-again" "$f/owners"
is "a rewritten history stays as it is" "$st $(awk '$1 == $2' "$dir/o-again/commit-map" | wc -l)" "0 2"
git init -q -b main --object-format=sha256 "$dir/long"; git -C "$dir/long" config user.name pubname
git -C "$dir/long" config user.email 1234567+Pubhandle@users.noreply.github.com
git -C "$dir/long" -c user.email=owner@fixturebox.test commit -q --allow-empty -m 'base'
long=$(git -C "$dir/long" rev-parse HEAD); printf 'after %s\n' "$long" > "$dir/long/a.md"; git -C "$dir/long" add a.md
git -C "$dir/long" -c user.email=owner@fixturebox.test commit -q -m 'a line'
printf 'message\t%s\tbase\tbase of zorblax\n' "$long" > "$dir/drops-long"
status sh "$scrub" --drop "$dir/drops-long" "$dir/long" "$dir/o-long" "$f/owners"
is "a repo with ids of 64 characters" "$st $(git -C "$dir/o-long/repo.git" show main:a.md)" \
    "0 after $(git -C "$dir/o-long/repo.git" rev-parse main~1)"
is "  a drop row names a commit by all 64" "$(git -C "$dir/o-long/repo.git" log -1 --format=%s main~1)" "base of a photo tool"
mini 'cites 1111111 upstream'
{ cat "$f/foreign"; echo "1111111aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa 3333333333333333333333333333333333333333"; } > "$dir/ambig"
status sh "$scrub" "$dir/m" "$dir/o-ambig" "$f/owners" "$dir/ambig"
is "an ambiguous cited prefix stops the run (exit 3)" "$st" 3
# A tag: what the new history would keep of the old one, or say of it.
t() { git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test tag "$@"; }
for kind in 'SIGNED MESSAGE' 'PGP MESSAGE' 'CERTIFICATE'; do
    mini 'base'; printf 'one\n-----BEGIN %s-----\nx\n' "$kind" > "$dir/signed"; t -a --cleanup=verbatim -F "$dir/signed" zorblax-1
    status sh "$scrub" "$dir/m" "$dir/o-signed" "$f/owners"
    is "a tag with a $kind is refused (exit 2), by its new name" "$st $(cat "$dir/err")" "2 scrub-history: tag\
 refs/tags/a-photo-tool-1 holds a \`-----BEGIN\` block that is no PGP or SSH signature: not supported"
    [ ! -e "$dir/o-signed" ] && say ok "  and nothing is written" || say fail "  and $dir/o-signed was written"
done
mini 'base'; t zorblax-blob "$(echo x | git -C "$dir/m" hash-object -w --stdin)"
status sh "$scrub" "$dir/m" "$dir/o-blob" "$f/owners"
is "a tag of a file stops the run (exit 3), by its new name" "$st $(cat "$dir/err")" \
    "3 scrub-history: ref refs/tags/a-photo-tool-blob points at a blob: not supported"
mini 'base'; { cat "$f/labels.tsv"; printf 'gizmotron\t%s\truled\n' "$(git -C "$dir/m" rev-parse --short=12 HEAD)"; } > "$dir/citing"
status env PUBLIC_RELEASE_LABELS="$dir/citing" sh "$scrub" "$dir/m" "$dir/o-before" "$f/owners"; is "a clean start" "$st" 0
t -a -m 'the gizmotron' v1
status env PUBLIC_RELEASE_LABELS="$dir/citing" sh "$scrub" --after "$dir/o-before" "$dir/m" "$dir/o-tag" "$f/owners"
is "--after with a new tag and no new commit reads the tag's text back" "$st $(grep '^FAIL' "$dir/o-tag/report")" \
    "1 FAIL  hex words still citing an old commit: old 0, new 1"
# From a hook of another repo: the one that is named is read, and nothing is written to the other.
mini 'base'; status env GIT_DIR="$f/source/.git" sh "$scrub" "$dir/m" "$dir/o-hook" "$f/owners"
is "a GIT_DIR handed down does not win over the repo that is named" "$st $(wc -l < "$dir/o-hook/commit-map")" "0 1"
is "  and that one is untouched" "$(git -C "$f/source" for-each-ref --format='%(objectname) %(refname)')" "$before"
# Trees made to be endless: 600 folders one in another; and seven trees that hold the next one ten times over.
mini 'base'; { printf 'commit refs/heads/deep\ncommitter x <owner@fixturebox.test> 0 +0000\ndata 1\nxM 100644 inline '
    printf 'd/%.0s' $(seq 600); printf 'f\ndata 1\nx\n'; } | git -C "$dir/m" fast-import --quiet
status sh "$scrub" "$dir/m" "$dir/o-deep" "$f/owners"
is "600 folders deep is refused (exit 2)" "$st $(grep -c 'over 500 folders deep: refused' "$dir/err")" "2 1"
mini 'base'; id=$(echo x | git -C "$dir/m" hash-object -w --stdin); kind='100644 blob'
for level in 1 2 3 4 5 6 7; do
    id=$(for n in 0 1 2 3 4 5 6 7 8 9; do printf '%s %s\t%s\n' "$kind" "$id" "$n"; done | git -C "$dir/m" mktree); kind='040000 tree'
done
git -C "$dir/m" branch many "$(git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test commit-tree "$id" -m many)"
status sh "$scrub" "$dir/m" "$dir/o-many" "$f/owners"
is "ten million paths out of eight objects are refused (exit 2)" "$st $(grep -c 'over 1000000 files' "$dir/err")" "2 1"
mini 'base'; git -C "$dir/m" branch a-photo-tool; git -C "$dir/m" branch zorblax
status sh "$scrub" "$dir/m" "$dir/o-clash" "$f/owners"
is "a ref renamed onto another ref's name is refused (exit 2)" "$st" 2

# Somebody else's commits under another name: a branch that was merged, a tag of theirs.
own() { git -C "$dir/m" -c user.name=x -c user.email=owner@fixturebox.test "$@"; }
max() { GIT_COMMITTER_DATE='2026-01-03T10:00:00-0500' git -C "$dir/m" -c user.name="$who" -c user.email=Max@example.org "$@"; }
mini 'base'; own checkout -q -b theirs; echo 1 > "$dir/m/one.md"; own add one.md; who='Max Guest'
max commit -q --date '2026-01-03T09:00:00-0500' -m 'a fix'; max tag -a -m 'their tag' v-max
own checkout -q main; own merge -q --no-ff -m 'merge theirs' theirs
new='a mac user <macuser@app.invalid>'
printf 'person\tmax@example.org\ta mac user\tmacuser@app.invalid\n' > "$dir/drops-max"
status sh "$scrub" "$dir/m" "$dir/o-plain" "$f/owners"; is "a guest's commits without a row" "$st" 0
status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-max" "$f/owners"
is "a person row: every check PASS" "$st $(tail -n 1 "$dir/o-max/report")" "0 scrub-history: PASS"
x() { git -C "$dir/o-max/repo.git" "$@"; }
is "  another name and address, each instant kept, in UTC" "$(x log -1 --format='%an <%ae> %ad, %cn <%ce> %cd' --date=raw theirs)" \
    "$new $(own log -1 --format=%at theirs) +0000, $new $(own log -1 --format=%ct theirs) +0000"
is "  a tag of theirs too" "$(x cat-file tag v-max | sed -n 's/^tagger //p')" "$new $(own log -1 --format=%ct theirs) +0000"
is "  the merge is one still" "$(x rev-list --merges --count main)" 1
is "  the ids before theirs stay" "$(x rev-parse main~1)" "$(git -C "$dir/o-plain/repo.git" rev-parse main~1)"
is "  the report counts the lines" "$(grep '(person)' "$dir/o-max/report")" "drop list line 1 (person): rewrote 3 lines"
grep -q -i -E 'max|mac user' "$dir/o-max/report" && say fail "  the report prints a name" || say ok "  the report prints no name"
printf 'person\tmaks@example.org\ta mac user\tmacuser@app.invalid\n' > "$dir/drops-maks"
status sh "$scrub" --drop "$dir/drops-maks" "$dir/m" "$dir/o-maks" "$f/owners"
is "a person row with a misspelt address fails (exit 1)" "$st $(grep '^FAIL' "$dir/o-maks/report")" \
    "1 FAIL  drop list rows that matched nothing: old 0, new 1"
# What the row does not reach: a message, a text, a path, and the same name with an address no row has.
printf 'ask MAX@example.org, not Maxim\n' > "$dir/m/ask.md"; echo x > "$dir/m/for Max Guest.md"; own add -A
own commit -q -m 'thanks to Max Guest'; echo 2 > "$dir/m/two.md"; own add two.md
git -C "$dir/m" -c user.name='Max Guest' -c user.email=max@example.net commit -q -m 'from another address'
status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-left-max" "$f/owners"
left='texts, paths and signatures left with the old name or address of a person row'
is "an old name or address that is left fails (exit 1)" "$st $(grep '^FAIL' "$dir/o-left-max/report")" "1 FAIL  $left: old 0, new 6"
{ cat "$dir/drops-max"; printf 'person\tmax@example.net\ta mac user\tmacuser@app.invalid\npath\tfor Max Guest.md\n'
  printf 'line\task.md\task MAX@example.org, not Maxim\n'
  printf 'message\t%s\tthanks to Max Guest\tthanks\n' "$(own rev-parse main~1)"; } > "$dir/drops-all"
status sh "$scrub" --drop "$dir/drops-all" "$dir/m" "$dir/o-all-max" "$f/owners"
is "  with a row for each it passes" "$st $(tail -n 1 "$dir/o-all-max/report")" "0 scrub-history: PASS"
# A second name of theirs is one the earlier result was not searched for.
echo 3 > "$dir/m/three.md"; own add three.md; max commit -q -m 'one more'
status sh "$scrub" --after "$dir/o-all-max" --drop "$dir/drops-all" "$dir/m" "$dir/o-next" "$f/owners"
is "--after takes a guest's next commit" "$st $(sed -n 2p "$dir/o-next/report" | cut -d: -f2)" "0  5 commits; the counts below are those of the other 1"
who='Maxim G'; echo 4 > "$dir/m/four.md"; own add four.md; max commit -q -m 'under a second name'
status sh "$scrub" --after "$dir/o-next" --drop "$dir/drops-all" "$dir/m" "$dir/o-second" "$f/owners"
is "  and is a full run when they sign with a name it was not searched for" "$st $(grep -c 'a full run' "$dir/err")" "0 1"
# Where the old name hides from a search over plain bytes: a text in UTF-16, a wrapped line, the name inside a tag.
hidden() { # hidden <what is there> <what the report says of it>
    status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-hid-$1" "$f/owners"
    is "the old name in $1 is found" "$(grep -c "$2" "$dir/o-hid-$1/report")" 1
}
theirs() { mini 'base'; echo 1 > "$dir/m/one.md"; own add one.md; who='Max Guest'; max commit -q -m 'a fix'; }
theirs; { printf '\377\376'; printf 'by Max Guest, in May\n' | sed 's/./&\n/g' | tr '\n' '\000'; } > "$dir/m/note.txt"
own add note.txt; own commit -q -m 'a note'
hidden UTF-16 '^binaries holding the old name or address of a person row: 1 '
theirs; own commit -q --allow-empty -m "$(printf 'with a fix that came from Max\nGuest, and tests')"
hidden 'a-wrapped-line' "^FAIL  $left: old 0, new 1\$"
theirs; id=$(printf 'object %s\ntype commit\ntag fix-of-max@example.org\ntagger x <owner@fixturebox.test> 0 +0000\n\none\n' \
    "$(own rev-parse main)" | git -C "$dir/m" hash-object -t tag -w --stdin)
own update-ref refs/tags/v1 "$id"
hidden 'a-tag' "^FAIL  $left: old 0, new 1\$"
# In another encoding the name has other bytes. Without a row such a commit is taken as it is.
theirs; printf 'caf\351\n' > "$dir/latin"; own -c i18n.commitEncoding=ISO-8859-1 commit -q --allow-empty -F "$dir/latin"
status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-latin" "$f/owners"
is "a commit in another encoding is refused beside a person row (exit 2), by its id" \
    "$st $(grep -c "commit $(own rev-parse main) is not written in UTF-8" "$dir/err")" "2 1"
[ ! -e "$dir/o-latin" ] && say ok "  and nothing is written" || say fail "  and $dir/o-latin was written"
status sh "$scrub" "$dir/m" "$dir/o-latin-plain" "$f/owners"; is "  without a row it passes" "$st" 0
# An encoding that writes any name in ASCII bytes; bytes that are no UTF-8 and no header that says so; and both in a tag.
refused() { # refused <commit|tag> <ref> <what it is>
    status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-ref" "$f/owners"
    is "$3 is refused beside a person row (exit 2), by its id" "$st $(grep -c "$1 $(own rev-parse "$2") is not written in UTF-8" "$dir/err")" "2 1"
    [ ! -e "$dir/o-ref" ] || say fail "  and $dir/o-ref was written"
}
made() { # made <commit|tag> <ref>: the object on stdin, under that ref
    own update-ref "$2" "$(git -C "$dir/m" hash-object -t "$1" -w --literally --stdin)"
}
head_with() { own cat-file commit main | sed "/^\$/q" | sed "s/^\$/$1/"; }
theirs; { head_with 'encoding ISO-2022-JP\n'; printf 'by \033$B%%^%%C%%/%%9\033(B\n'; } | made commit refs/heads/other
refused commit refs/heads/other "a commit in ISO-2022-JP"
theirs; { head_with ''; printf '\nby J\366rg\n'; } | made commit refs/heads/other
refused commit refs/heads/other "a commit in Latin-1 that does not say so"
for how in 'encoding UTF-7:J+APY-rg' ':J\366rg'; do
    theirs; { printf 'object %s\ntype commit\ntag v1\ntagger x <owner@fixturebox.test> 0 +0000\n' "$(own rev-parse main)"
        [ -z "${how%%:*}" ] || printf '%s\n' "${how%%:*}"; printf "\n${how#*:}\n"; } | made tag refs/tags/v1
    refused tag refs/tags/v1 "a tag with ${how%%:*}${how%%[!:]*} in it"
done
theirs; { head_with 'encoding ISO-8859-1\n'; printf 'plain words\n'; } | made commit refs/heads/other
status sh "$scrub" --drop "$dir/drops-max" "$dir/m" "$dir/o-plain-latin" "$f/owners"
is "a commit that names Latin-1 and holds ASCII alone passes" "$st" 0
# A file in Latin-1 is searched for the name in its bytes.
who="$(printf 'J\303\266rg')"; mini 'base'; echo 1 > "$dir/m/one.md"; own add one.md; max commit -q -m 'a fix'
printf 'by J\366rg\n' > "$dir/m/note.txt"; own add note.txt; own commit -q -m 'a note'
hidden 'a-file-in-Latin-1' "^FAIL  $left: old 0, new 1\$"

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
