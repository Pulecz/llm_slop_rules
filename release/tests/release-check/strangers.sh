#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# strangers.sh - what a stranger's commit must not be able to do to release-check: run something, rule on
# itself, or keep a place where nobody looks. Each case is a small repo with one planted attempt.
#
#   sh tests/release-check/strangers.sh
#
# Prints one line per assertion, `ok` or `FAIL`; exit 1 on any FAIL. Runs the real cargo-deny, offline.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
check="$here/../../scripts/release-check"
dir=$(mktemp -d); trap 'rm -rf -- "$dir"' EXIT INT TERM
export LC_ALL=C TZ=UTC GIT_CONFIG_NOSYSTEM=1 HOME="$dir/home" TMPDIR="$dir/tmp" CARGO_NET_OFFLINE=true
mkdir -p "$HOME" "$TMPDIR"
unset XDG_CONFIG_HOME XDG_CACHE_HOME PUBLIC_RELEASE_PKGBUILD RUSTC RUSTC_WRAPPER RUSTC_WORKSPACE_WRAPPER 2>/dev/null || true
git config --global user.name 'Fixture Owner'; git config --global user.email owner@fixturebox.test
printf 'zorblax\n' > "$dir/tokens"; printf '# none\n' > "$dir/labels.tsv"
export PUBLIC_RELEASE_TOKENS="$dir/tokens" PUBLIC_RELEASE_LABELS="$dir/labels.tsv" RELEASE_CHECK_HOST=fixturebox PUBLIC_RELEASE_AUDITER="$dir/noaud"
rc=0
say() { if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2"; rc=1; fi; }
is() { if [ "$2" = "$3" ]; then say ok "$1"; else say fail "$1: expected '$3', got '$2'"; fi; }
has() { if grep -q -x -E -e "$2" "$dir/out"; then say ok "$1"; else say fail "$1: no line matching '$2'"; fi; }
hasnt() { if grep -q -E -e "$2" "$dir/out"; then say fail "$1: a line matches '$2'"; else say ok "$1"; fi; }
run() { set +e; sh "$check" "$@" > "$dir/out" 2> "$dir/err"; st=$?; set -e; }
repo() { # a repo of its own with one clean commit; $r is its path
    r="$dir/$1"; git init -q -b main "$r"; cd "$r"; git config user.name pubname
    git config user.email 1234567+Pubhandle@users.noreply.github.com; echo plain > a.md; git add a.md; git commit -q -m first; }
commit() { git add -A; git commit -q -m "$1"; }
H='[0-9a-f]{12}'
# The program that must not start leaves its name. Where it stands in for rustc, it then does the work.
printf '#!/bin/sh\necho "$0" >> "%s"\n[ "${1##*/}" != rustc ] || shift\nexec rustc "$@"\n' "$dir/ran" > "$dir/planted"
chmod +x "$dir/planted"
nothing_ran() { is "$1" "$(cat "$dir/ran" 2>/dev/null)" ""; if [ -e "$dir/ran" ]; then mv "$dir/ran" "$dir/ran.$(date +%s%N)"; fi; }

# --- Seven trees that hold the next one ten times over: ten million files out of eight objects.
repo many; id=$(echo x | git hash-object -w --stdin); kind='100644 blob'
for level in 1 2 3 4 5 6 7; do
    id=$(for n in 0 1 2 3 4 5 6 7 8 9; do printf '%s %s\ta-long-name-for-a-folder-%s\n' "$kind" "$id" "$n"; done | git mktree)
    kind='040000 tree'
done
run --only private-data --rev "$(git commit-tree "$id" -p HEAD -m many)" .
is "a commit that lists more than memory holds is refused" "$st $(cat "$dir/err")" \
    "2 release-check: git ls-tree answers with over 256 MB: refused"

# --- The project's own check script is never started: this standard's reads its settings.
repo script; mkdir scripts; printf 'case $1 in\n    --settings) "%s" --version; exit 0 ;;\nesac\n' "$dir/planted" > scripts/check-standard.sh
printf '[auditer]\npath = "/x"\n' > standard.toml; git checkout -q -b theirs; commit theirs; git checkout -q main
run --only settings --rev theirs .
nothing_ran "settings: the script of the commit is not run"
has "  and its settings are read all the same" "FAIL settings standard\.toml is refused; .*"

# --- cargo's settings in the tree, or in a folder above it, name no program that runs.
mkdir "$dir/deny"; repo deny/crates
printf '[package]\nname = "app"\nversion = "1.0.0"\nedition = "2021"\nlicense = "CDDL-1.0"\n' > Cargo.toml
mkdir src; : > src/lib.rs; cargo generate-lockfile --offline -q; commit crates
run --only dependencies .
has "dependencies: the licence fails" "FAIL licence Cargo\.lock:app: CDDL-1\.0: .*"
for key in rustc rustc-wrapper rustc-workspace-wrapper; do
    mkdir -p .cargo; printf '[build]\n%s = "%s"\n' "$key" "$dir/planted" > .cargo/config.toml; commit "$key"; run --only dependencies .
    nothing_ran "dependencies: $key in the tree is not run"; has "  and the licence still fails" "FAIL licence Cargo\.lock:app: .*"
    git rm -q -r .cargo; git commit -q -m "no $key"
    mkdir -p "$HOME/.cache/.cargo" "$TMPDIR/.cargo"; printf '[build]\n%s = "%s"\n' "$key" "$dir/planted" | tee "$TMPDIR/.cargo/config.toml" > "$HOME/.cache/.cargo/config.toml"
    run --only dependencies .; mv "$HOME/.cache/.cargo" "$dir/config.$key"; mv "$TMPDIR/.cargo" "$dir/config2.$key"
    nothing_ran "dependencies: $key above the folder it works in is not run"
    has "  and the licence still fails" "FAIL licence Cargo\.lock:app: .*"
done
for file in deny.exceptions.toml .deny.exceptions.toml .cargo/deny.exceptions.toml; do
    mkdir -p .cargo; printf '[[exceptions]]\nname = "app"\nallow = ["CDDL-1.0"]\n' > "$file"; commit exceptions; run --only dependencies .
    has "dependencies: $file lets no licence through" "FAIL licence Cargo\.lock:app: .*"
    git rm -q "$file"; git commit -q -m none
done
printf 'Cargo.toml export-ignore\n* filter=planted\n' > .gitattributes; commit attributes
git config filter.planted.smudge "$dir/planted --version"; run --only dependencies .
nothing_ran "dependencies: a filter the repo's settings name is not run"
has "  and a file the commit would leave out is there" "FAIL licence Cargo\.lock:app: .*"

# A member's manifest that is a link to what lies outside is not read: a device or a pipe there has no end.
mkfifo "$dir/pipe"; mkdir member; ln -s "$dir/pipe" member/Cargo.toml; printf '\n[workspace]\nmembers = ["member"]\n' >> Cargo.toml; commit link
set +e; timeout 60 sh "$check" --only dependencies . > "$dir/out" 2> "$dir/err"; st=$?; set -e
exec 3<> "$dir/pipe"; exec 3>&- # who waits there has an end now
is "dependencies: a link that leads out of the commit keeps nothing waiting" "$st" 1
has "  and the lock could not be checked" "FAIL licence Cargo\.lock: cargo-deny exited [0-9]+: .*"

# --- The build of the program itself: not in the project's folder, and with no program in the compiler's place.
mkdir -p "$dir/copy/scripts" "$dir/copy/release-check/src" "$dir/shim"
cp "$here/../../scripts/own-folder" "$dir/copy/scripts/"
sed 's/x/x/' "$check" > "$dir/copy/scripts/release-check"; : > "$dir/copy/scripts/release-check-licences.toml"
: > "$dir/copy/release-check/Cargo.toml"; : > "$dir/copy/release-check/Cargo.lock"; : > "$dir/copy/release-check/src/main.rs"
printf '#!/bin/sh\necho "$PWD ${RUSTC_WRAPPER-unset}, ${RUSTC_WORKSPACE_WRAPPER-unset}." > "%s"\nexit 1\n' "$dir/built" > "$dir/shim/cargo"
chmod +x "$dir/shim/cargo"
set +e; env PATH="$dir/shim:$PATH" RUSTC_WRAPPER="$dir/planted" sh "$dir/copy/scripts/release-check" . > "$dir/out" 2>&1; set -e
# Below a /tmp for everybody nothing is built at all, and the run says so.
want="$dir/copy/release-check , ."
open=$(sh "$dir/copy/scripts/own-folder" --build "$dir/copy/release-check") || want="release-check: not built: others can write to $open,"
is "the build is started in the crate's folder, without a wrapper" \
    "$(cat "$dir/built" 2> /dev/null || sed 's/,.*/,/' "$dir/out")" "$want"

# --- What the repo's own settings name: a signature check, a file watcher, a hook.
repo config; git config log.showSignature true; git config gpg.program "$dir/planted"; git config core.fsmonitor "$dir/planted"
mkdir "$dir/hooks"; mv "$dir/planted" "$dir/hooks/post-index-change"; git config core.hooksPath "$dir/hooks"
git cat-file commit HEAD | awk '{ print } /^committer/ { print "gpgsig -----BEGIN PGP SIGNATURE-----\n \n x\n -----END PGP SIGNATURE-----" }' > "$dir/signed"
git -c core.hooksPath=/dev/null -c core.fsmonitor=false update-ref refs/heads/main "$(git hash-object -t commit -w "$dir/signed")"
if [ -e "$dir/ran" ]; then mv "$dir/ran" "$dir/ran.setup"; fi
sed -i "s|= $dir/planted|= $dir/hooks/post-index-change|" .git/config
run --only private-data,wording,identity,gate .; run --staged .
nothing_ran "a program the repo's settings name is not run"
mv "$dir/hooks/post-index-change" "$dir/planted"

# --- A commit does not rule on itself.
repo rules; git checkout -q -b theirs; echo 'write to someone@else.test' > b.md; printf 'accept\tmail\tb.md\t1\tmine\n' > .release-check; commit theirs
git checkout -q main; run --only private-data --rev theirs .
has "--rev: the commit's own accept row rules nothing" "FAIL mail tree b\.md:1"; is "  and it fails" "$st" 1
has "  which is said" "WARN setup the commit's \.release-check is not HEAD's; HEAD's rows apply"
run --only private-data --next theirs .; is "--next: one's own commit is ruled by its rows" "$st" 0; hasnt "  without a word" "setup"
printf 'accept\tmail\tb.md\t1\truled\n' > .release-check; commit ruling; run --only private-data --rev theirs .
has "--rev: HEAD's row rules it" "private data: 0 FAIL, .* 1 accepted"
run --rev theirs --next theirs .; is "--rev with --next: usage error" "$st" 2

# --- A contributor signs with a name of their own, once a row lets them in, and only where a merge brought the commit in.
as() { who=$1; shift; GIT_AUTHOR_NAME="${who% <*}" GIT_COMMITTER_NAME="${who% <*}" GIT_AUTHOR_EMAIL="${who##*<}" \
    GIT_COMMITTER_EMAIL="${who##*<}" GIT_AUTHOR_DATE='2026-01-02T10:00:00+0530' GIT_COMMITTER_DATE='2026-01-02T10:00:00+0530' "$@"; }
ada='Ada <7+ada@users.noreply.github.com'
repo guest; git checkout -q -b ada; echo a > ada.md; git add -A; as "$ada" git commit -q -m theirs; git checkout -q main
run --only identity .; is "a contributor's commit on a branch that is not merged fails" "$st $(grep -c '^FAIL' "$dir/out")" "1 4"
run --only identity --rev ada .; is "--rev: somebody new fails once" "$st $(grep -c '^FAIL' "$dir/out")" "1 1"
id=$(git rev-parse --short=12 ada); has "  with the row to add" "FAIL identity author $id: somebody new, .* contributor<TAB>$id<TAB><why>"
printf 'contributor\t0123456789ab\tnobody\n' > .release-check; commit nobody; run --only identity --rev ada .
has "a row for a commit that is not there fails" "FAIL identity \.release-check: the contributor row's 0123456789ab is no commit here"
# git reads the row's twelve digits as the name of a tag first: one called like it would let its own author in.
own=$(git rev-parse --short=12 main); git tag "$own" ada; printf 'contributor\t%s\ta fix\n' "$own" > .release-check; commit row
run --only identity --rev ada .; has "a tag called like a row lets nobody in" "FAIL identity author $id: somebody new, .*"
git tag -d "$own" > /dev/null; git tag "$id" main; printf 'contributor\t%s\ta fix\n' "$id" > .release-check; commit row
run --only identity --rev ada .; is "  and shuts nobody out" "$st" 0; git tag -d "$id" > /dev/null; git reset -q --hard HEAD~2
git checkout -q ada; printf 'contributor\t%s\tmyself\n' "$id" > .release-check; git add -A; as "$ada" git commit -q -m mine
git checkout -q main; run --only identity --rev ada .; has "a row the contributor brings lets nobody in" "FAIL identity author $id: .*"
git branch -q -f ada "$id"
printf 'contributor\t%s\ta fix\n' "$id" > .release-check; commit row
run --only identity --rev ada .; is "--rev: with the row it passes before its merge" "$st" 0
has "  and is listed once" "LIST identity author [0-9a-f]+: a contributor's, by a merge"; has "  and counted" "identity: 0 FAIL, 1 LIST"
run --only identity --next ada .; is "--next: as one's own it fails" "$st" 1
git merge -q --no-ff -m merge ada; run --only private-data,identity .; is "after its merge it passes" "$st" 0
has "  and is listed" "LIST identity author [0-9a-f]+: a contributor's, by a merge"
run --only identity --next HEAD .; is "  as the commit a hook is about to make too" "$st" 0
run --only identity --rev HEAD .; is "  and by --rev" "$st" 0
echo b > b.md; git add -A; as "$ada" git commit -q -m direct; run --only identity .
is "the same name on the owner's own line fails" "$st $(grep -c '^FAIL' "$dir/out")" "1 4"
n=0; for own in 'pubname <9+other@users.noreply.github.com' 'PubName <9+other@users.noreply.github.com' \
    'Else <pubhandle@users.noreply.github.com' 'Else <7+PUBHANDLE@users.noreply.github.com' 'Zorblax <9+other@users.noreply.github.com' \
    'Fixture Owner <9+other@users.noreply.github.com' 'Else <owner@fixturebox.test' 'Else <root@fixturebox'; do
    n=$((n + 1)); repo "own$n"; git checkout -q -b old; echo a > old.md; git add -A; as "$own" git commit -q -m old; git checkout -q main
    printf 'contributor\t%s\tan old name\n' "$(git rev-parse old)" > .release-check; commit row
    git merge -q --no-ff -m merge old; run --only identity .
    is "the owner under an old name fails, a merge or not ($n)" "$st $(grep -c '^FAIL' "$dir/out")" "1 4"
done
# Under an address that is nobody's, as scrub-history's `person` row writes it: a row lets it in, and no address is private.
repo renamed; git checkout -q -b mac; echo a > mac.md; git add -A; as 'mac user <macuser@app.invalid' git commit -q -m theirs
git checkout -q main; run --only private-data,identity --rev mac .
is "an address that is nobody's needs a contributor row too" "$st $(grep -c '^FAIL' "$dir/out") $(grep -c '^FAIL mail' "$dir/out")" "1 1 0"
printf 'contributor\t%s\ta fix, under another name\n' "$(git rev-parse mac)" > .release-check; commit row
git merge -q --no-ff -m merge mac; run --only private-data,identity .; is "  and passes with one" "$st" 0
repo ownzone; git checkout -q -b zone; echo a > z.md; git add -A
GIT_AUTHOR_DATE='2026-01-02T10:00:00+0530' git commit -q -m zone; git checkout -q main; git merge -q --no-ff -m merge zone
run --only identity .; is "the owner's own offset in a merged commit fails" "$st $(grep '^FAIL' "$dir/out" | cut -d' ' -f1-3)" "1 FAIL offset author"
repo real; git checkout -q -b ada; echo a > ada.md; git add -A
as 'Ada <ada@people.test' git commit -q -m theirs -m 'Signed-off-by: Ada <Ada@people.test>'; git checkout -q main
run --only private-data,identity --rev ada .; has "a contributor's real address is private data" "FAIL mail author $H"
has "  in the sign-off too" "FAIL mail message $H:3"
printf 'contributor\t%s\ta fix, their address is theirs to show\n' "$(git rev-parse ada)" > .release-check; commit row
run --only private-data,identity --rev ada .; is "  until a row lets them in" "$st" 0
git merge -q --no-ff -m merge ada; run --only private-data,identity .; is "  and after the merge" "$st" 0
git checkout -q -b more; echo 'ada@people.test' > more.md; git add -A
as 'Ada <ada@people.test' git commit -q -m 'ask ada@people.test' -m 'Reviewed-by: Bob <bob@people.test>'; git checkout -q main
run --only private-data --rev more .; has "the row is for who signs, not for a file" "FAIL mail tree more\.md:1"
has "  not for a message" "FAIL mail message $H:1"; has "  and for nobody else" "FAIL mail message $H:3"

# --- What a merge itself brings is read.
repo merge; mark=$(git rev-parse HEAD); printf 'read-through\t%s\t2026-01-03\n' "$mark" > .release-check; commit record
git checkout -q -b side; printf 'x\n' > .auditer-stamp; commit side; git checkout -q main
git merge -q --no-ff --no-commit side > /dev/null 2>&1; echo new > brought.md; git add brought.md; git commit -q -m merge
run --only gate .; has "gate: a file that came with the merge commit asks a read-through" "FAIL gate commits after the read-through record change more.*"
git checkout -q side; echo y >> .auditer-stamp; commit side; git checkout -q main; git merge -q --no-ff --no-commit side > /dev/null 2>&1
git rm -q -f brought.md; git commit -q -m gone; run --only gate .
has "  and one that is gone again too" "FAIL gate commits after the read-through record change more.*"
repo tagged; mark=$(git rev-parse --short=12 HEAD); echo new > new.md; commit new; git tag "$mark"
printf 'read-through\t%s\t2026-01-03\n' "$mark" > .release-check; commit record; run --only gate .
has "gate: a tag called like the record does not move it" "FAIL gate commits after the read-through record change more.*"
repo merged; mark=$(git rev-parse HEAD); printf 'read-through\t%s\t2026-01-03\n' "$mark" > .release-check; commit record
git checkout -q -b side "$mark"; printf 'x\n' > .auditer-stamp; commit side; git checkout -q main; git merge -q --no-ff -m merge side
run --only gate .; hasnt "gate: a merge that brings nothing new does not" "read-through"
repo names; git checkout -q -b side; echo b > b.md; commit side; git checkout -q main; git merge -q --no-ff --no-commit side > /dev/null 2>&1
cp a.md zorblax.md; git add zorblax.md; git commit -q -m merge
git checkout -q side; echo c > c.md; commit side; git checkout -q main; git merge -q --no-ff --no-commit side > /dev/null 2>&1
git rm -q -f zorblax.md; git commit -q -m gone; run --only private-data .
has "a file name that only a merge had is read" "FAIL token:1 path-name path#[0-9]+"

# --- A submodule with the id of a file, in a tree made by hand: it holds nothing, and the file is read all the same.
repo twin; id=$(printf '| a | |---| | 1 |\n' | git hash-object -w --stdin)
tree=$(printf '100644 blob %s\tb.md\n' "$id" | git mktree)
tree=$({ printf '160000 a.md\000'; git cat-file tree "$tree" | tail -c 20; git cat-file tree "$tree"; } | git hash-object -t tree -w --literally --stdin)
run --only presence --rev "$(git commit-tree "$tree" -p HEAD -m twin)" .
has "a submodule does not answer for a file with its id" "WARN presence b\.md:1: a table wrapped into text, .*"
hasnt "  and has no lines of its own" "presence a\.md"

# --- Bytes that move the reader to another field or line.
repo tab
git cat-file commit HEAD | sed 's/<[^>]*>/<1234567+Pubhandle@users.noreply.github.com\t+0000\t1234567+Pubhandle@users.noreply.github.com\t+0000>/' > "$dir/tabs"
git update-ref refs/heads/main "$(git hash-object -t commit -w --literally "$dir/tabs")"; run --only identity .
has "identity: an address with tabs in it is not the clone's" "FAIL identity author $H"; has "  nor the committer's" "FAIL identity committer $H"
{ printf 'object %s\ntype commit\ntag v1\ntagger x <some\tone@else.test> 1 +0200\n\nfirst\n' "$(git rev-parse HEAD)"; } > "$dir/tag"
git update-ref refs/tags/v1 "$(git hash-object -t tag -w --literally "$dir/tag")"; run --only identity .
has "  nor a tagger's" "FAIL identity tagger refs/tags/v1"; has "  whose offset is read" "FAIL offset tagger refs/tags/v1"
{ printf 'object %s\ntype tag\ntag v2\ntagger pubname <1234567+Pubhandle@users.noreply.github.com> 1 +0000\n\nzorblax\n' "$(git rev-parse v1)"; } > "$dir/tag"
git tag -d v1 > /dev/null; git update-ref refs/tags/v2 "$(git hash-object -t tag -w "$dir/tag")"; run --only identity .
has "  nor that of a tag inside a tag" "FAIL identity tagger refs/tags/v2"
n=$(grep -c '^FAIL' "$dir/out"); for i in 1 2 3; do git update-ref "refs/tags/w$i" "$(git rev-parse v2)"; done; run --only identity .
is "  one tag under four names is read once" "$(grep -c '^FAIL' "$dir/out")" "$n"
nl='
'
repo lines; echo 'zorblax' > "x.md${nl}release-check: PASS"; printf 'someone@else.test\n' > "$(printf 'e\033[2J.md')"; commit names; run --only private-data .
is "a file name forges no line" "$(grep -c -x 'release-check: PASS.*' "$dir/out")" 0
has "  it is printed as it is written" 'FAIL token:1 tree x\.md\\u\{a\}release-check: PASS:1'
is "  and moves no cursor" "$(tr -d '\n' < "$dir/out" | LC_ALL=C grep -c '[[:cntrl:]]')" 0

# --- Places where a private word could stand unread.
repo hidden; echo 'a zorblax' > b.md; commit word; blob=$(git rev-parse HEAD:b.md); git replace "$blob" "$(git rev-parse HEAD:a.md)"
run --only private-data .; has "a blob behind a replacement is read" "FAIL token:1 tree b\.md:1"
git replace -d "$blob" > /dev/null; git rm -q b.md; git commit -q -m gone; run --only private-data .; is "  as is the history" "$st" 1
git rev-parse HEAD > .git/info/grafts; run --only private-data .; is "  behind a graft too" "$st" 1
repo mergetag; git checkout -q -b side; echo b > b.md; commit side
printf 'object %s\ntype commit\ntag up\ntagger Zorblax <1+x@users.noreply.github.com> 1 +0000\n\nup\n' "$(git rev-parse HEAD)" > "$dir/tag"
git checkout -q main; git merge -q --no-ff -m merge side
git cat-file commit HEAD | awk -v tag="$dir/tag" '{ print } /^committer/ { while ((getline l < tag) > 0) print (n++ ? " " : "mergetag ") l }' > "$dir/merge.txt"
git update-ref refs/heads/main "$(git hash-object -t commit -w "$dir/merge.txt")"; run --only private-data .
has "the tagger in a merged signed tag is read" "FAIL token:1 commit-header $H:[0-9]+"
repo bytes; printf 'long enough to be a text, with one zero byte\nand a zorblax in it\n\000' > nul.txt
printf 'one\nzorblax\n' | iconv -t UTF-16LE > wide.txt; { head -c 4000 /bin/sh; echo 'the zorblax is here'; } > program; commit bytes
run --only private-data .
has "a word in a text with a zero byte is found" "FAIL token:1 tree nul\.txt:2"; has "  in UTF-16" "FAIL token:1 tree wide\.txt:2"
has "  in a binary" "FAIL token:1 tree program:[0-9]+"
c=$(grep -c '^LIST binary' "$dir/out"); is "  and each is listed as a binary" "$c" 3
printf 'GIF89a\000' > new.gif; git add new.gif; run --staged .
is "--staged: the binaries that are new are listed" "$(grep '^LIST' "$dir/out" | cut -d' ' -f5 | tr '\n' ' ')" "new.gif "
repo row; echo 'someone@else.test' > zorblax.md; printf 'accept\tmail\tzorblax.md\t3\tno\naccept\twording\tzorblax.md\t2\tno\n' > .release-check; commit row
run --only private-data,wording .; has "a private word in a path is withheld in an accept row's line" "FAIL accept-mismatch mail a name withheld.*: ruled 3, found 1"
has "  and in wording's" "FAIL accept-mismatch wording a name withheld.*"; hasnt "  and never printed" "zorblax"
exit "$rc"
