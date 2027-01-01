#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# test.sh - scripts/release-check on the synthetic fixture, then the .release-check rows.
#
#   sh tests/release-check/test.sh
#
# Prints one line per assertion, `ok` or `FAIL`; exit 1 on any FAIL.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
check="$here/../../scripts/release-check"
dir=$(mktemp -d); trap 'rm -rf -- "$dir"' EXIT INT TERM
export GIT_CONFIG_NOSYSTEM=1 HOME="$dir/home"; mkdir -p "$HOME"
unset XDG_CONFIG_HOME 2>/dev/null || true
git config --global user.name 'Fixture Owner'; git config --global user.email owner@fixturebox.test
sh "$here/fixture.sh" "$dir/f" "$HOME" >/dev/null
f="$dir/f"; r="$f/source"
export PUBLIC_RELEASE_TOKENS="$f/tokens" PUBLIC_RELEASE_LABELS="$f/labels.tsv" RELEASE_CHECK_HOST=fixturebox
# A stub of auditer's verify call: STUB_STAMP picks the answer; a call of another shape
# exits 2.
export PUBLIC_RELEASE_AUDITER="$dir/aud" STUB_STAMP=ok
mkdir -p "$dir/aud/fuguhiki"; : > "$dir/aud/fuguhiki/__init__.py"
cat > "$dir/aud/fuguhiki/__main__.py" <<'EOF'
import os, sys
if sys.argv[1:5] != ["own", "stamp", "verify", "--repo"] or len(sys.argv) != 6 or not os.path.isdir(sys.argv[5]):
    sys.exit(2)
mode = os.environ["STUB_STAMP"]
if mode == "ok":
    sys.exit(0)
if mode == "bad":
    print("stamp: no .auditer-stamp at HEAD", file=sys.stderr)
    print("stamp: mac does not hold", file=sys.stderr)
    sys.exit(1)
sys.exit(int(mode))
EOF
rc=0
say() { if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2"; rc=1; fi; }
is() { if [ "$2" = "$3" ]; then say ok "$1"; else say fail "$1: expected '$3', got '$2'"; fi; }
has() { if grep -q -x -E -e "$2" "$dir/out"; then say ok "$1"; else say fail "$1: no line matching '$2'"; fi; }
hasnt() { if grep -q -E -e "$2" "$dir/out"; then say fail "$1: a line matches '$2'"; else say ok "$1"; fi; }
run() { set +e; sh "$check" "$@" > "$dir/out" 2> "$dir/err"; st=$?; set -e; }
# runwith <VAR=value> <repo>: one run with one variable changed (env, so it does not stay set).
runwith() { set +e; env "$1" sh "$check" "$2" > "$dir/out" 2> "$dir/err"; st=$?; set -e; }

run "$r"
is "exit 1 on the fixture" "$st" 1
H='[0-9a-f]{12}'
has "a token in the tree" "FAIL token:1 tree a.md:1"
has "a token in a commit message" "FAIL token:2 message $H:1"
has "the host name" "FAIL host tree a.md:2"
has "the home directory in a removed line (history)" "FAIL home history $H notes.md:1"
has "git's global name in the author header" "FAIL git-name author $H"
has "git's global address in the author header" "FAIL git-email author $H"
has "another user's home" "FAIL path tree c.md:1"
has "a home-relative path warns" "WARN home-path tree c.md:2"
has "a mail address" "FAIL mail tree b.md:1"
has "a private IP warns" "WARN ip tree d.md:1"
has "a MAC address warns" "WARN mac tree d.md:2"
has "a binary is listed" "LIST binary binary $H logo.png"
has "a NUL past git's 8000-byte look is binary" "LIST binary binary $H late.bin"
has "a real \\001 byte is text, its lines read" "FAIL token:1 tree soh.md:2"
hasnt "a real \\001 byte is no binary" "LIST binary binary $H soh\.md"
hasnt "an escape's letter before @ is no address" "FAIL mail tree esc\.py:1$"
has "an address after an escape is one" "FAIL mail tree esc.py:2"
hasnt "RFC 2606's .invalid and .example are no address" "FAIL mail tree esc\.py:(3|4)$"
has "a .test address is one" "FAIL mail tree esc.py:5"
has "a map name before a version (stamp)" "FAIL name:3 tree e.md:1"
hasnt "a stamp name without a version, a kept name" "e\.md:2"
hasnt "a kept name that begins with a relabelled one, by _ and by -, in capitals, running on" "kept\.md:(1|2)$"
has "a relabelled name that begins with a kept one" "FAIL name:7 tree kept.md:3"
hasnt "  and only that one" "FAIL name:2 tree kept\.md:3$"
has "a relabelled name beside a kept one" "FAIL name:2 tree kept.md:4"
has "a token inside a kept name stays a hit" "FAIL token:3 tree kept.md:5"
has "a relabelled name running on into no kept one" "FAIL name:2 tree kept.md:6"
hasnt "a relabelled name at a kept one's end, and in a short kept one" "kept\.md:(7|9)$"
has "a kept name covers only where it starts a word" "FAIL name:2 tree kept.md:8"
has "a short kept name covers only where it ends a word" "FAIL name:10 tree kept.md:10"
has "a map name in a tag message" "FAIL name:2 tag-message refs/tags/v1:1"
has "a map name in a file name, masked" "FAIL name:2 path-name path#[0-9]+"
has "a map name in a ref name, masked" "FAIL name:2 ref-name ref#[0-9]+"
has "a hit inside a file whose name is masked" "FAIL host tree path#[0-9]+:1"
hasnt "a masked file name never printed" "zorblax"
hasnt "tokens inside longer words" "nearmiss\.md"
hasnt "the public name and its login in the headers are no hits" "FAIL (token|name):[0-9]+ (author|committer)"
has "the old address (identity)" "FAIL identity author $H"
has "the local offset" "FAIL offset author $H"
has "the tagger's offset" "FAIL offset tagger refs/tags/v1"
is "identity fails once per value (noreply commits pass)" "$(grep -c '^FAIL identity author' "$dir/out")" 1
has "planted hits without an accept row" "FAIL mail tree plants/fixture.txt:1"
has "no read-through record asks a candidate pass over the whole repo" "FAIL gate no read-through record in .release-check: a candidate pass over the whole repo, ruled by the owner"
hasnt "a stamp that holds passes" "FAIL gate auditer stamp"
has "no README at HEAD fails" "FAIL comparison README.md missing at HEAD"
has "a repo with no PKGBUILD and no ruling fails" "FAIL aur no PKGBUILD named.*"
has "a claim in prose" "FAIL wording tree w.md:1"
has "a claim wrapped over a line break, on the line holding I" "FAIL wording tree w.md:6"
has "a claim in a list item" "FAIL wording tree w.md:10"
has "a claim in a code comment" "FAIL wording tree w.sh:2"
has "a claim in a commit message body" "FAIL wording message $H:3"
hasnt "quotes, backticks, a blockquote, a fence, near misses pass" "FAIL wording tree w\.md:(2|3|4|5|7|8|9|11|12|13|14|15)$"
hasnt "a string literal in code passes" "FAIL wording tree w\.sh:3$"
hasnt "a quoted claim in a subject passes" "FAIL wording message $H:1$"
has "planted wording without an accept row" "FAIL wording tree plants/wording.md:1"
has "the wording summary" "wording: 6 FAIL, [0-9]+ LIST, 0 accepted"
leaked=0
while IFS= read -r p; do grep -q -i -F -e "$p" "$dir/out" && leaked=$((leaked + 1)); done < "$f/plants"
is "no planted string in the output" "$leaked" 0
grep -q -F 'private data:' "$dir/out" && say ok "a summary per check" || say fail "no private data summary"

# .release-check: accept rows at the exact count, the read-through record.
cd "$r"
g() { git -c commit.gpgsign=false "$@"; }    # the clone's own identity (fixture.sh)
head=$(git rev-parse HEAD)
printf 'accept\tmail\tplants/fixture.txt\t1\tfixture plant\naccept\tip\tplants/fixture.txt\t1\tfixture plant\naccept\twording\tplants/wording.md\t1\tfixture plant\nread-through\t%s\t2026-01-03\n' "$head" > .release-check
# The rulings are HEAD's: an uncommitted file rules nothing, and says so.
run "$r"
has "an uncommitted .release-check is named" "WARN setup \.release-check is not committed; no rows apply"
has "and its rows do not apply" "private data: [0-9]+ FAIL, [0-9]+ WARN, [0-9]+ LIST, 0 accepted"
g add .release-check; g commit -q -m 'release-check rows'
run "$r"
hasnt "accepted planted hits are not listed" "plants/(fixture\.txt|wording\.md)"
has "the summary counts them" "private data: [0-9]+ FAIL, [0-9]+ WARN, [0-9]+ LIST, 2 accepted"
has "a wording accept row counts apart" "wording: 5 FAIL, [0-9]+ LIST, 1 accepted"
hasnt "a record covers HEAD when only .release-check changed since" "no read-through|read-through record"
hasnt "a committed .release-check is no warning" "WARN setup"
# A commit gate's repo (a hook that checks a commit before it exists): no working tree, the
# objects through an alternates file, HEAD set by update-ref. HEAD's rows and files count there.
git init -q "$dir/c"
printf '%s\n' "$r/.git/objects" > "$dir/c/.git/objects/info/alternates"
git -C "$dir/c" update-ref HEAD "$(git rev-parse HEAD)"
git -C "$dir/c" config user.name "$(git config user.name)"; git -C "$dir/c" config user.email "$(git config user.email)"
is "the gate's repo has no working tree" "$(ls -A "$dir/c")" .git
run "$dir/c"
has "with no working tree, HEAD's accept rows apply" "private data: [0-9]+ FAIL, [0-9]+ WARN, [0-9]+ LIST, 2 accepted"
has "and its wording row" "wording: 5 FAIL, [0-9]+ LIST, 1 accepted"
has "the presence checks read HEAD's tree" "presence: 0 FAIL"
hasnt "and the read-through record" "no read-through|read-through record"
# An uncommitted edit in a checkout rules nothing, and is named.
printf 'accept\tmail\tb.md\t1\tan edit not committed\n' >> .release-check
run "$r"
has "an uncommitted edit of .release-check is named" "WARN setup \.release-check differs from HEAD's; HEAD's rows apply"
has "and does not apply" "FAIL mail tree b\.md:1"
has "HEAD's rows still do" "private data: [0-9]+ FAIL, [0-9]+ WARN, [0-9]+ LIST, 2 accepted"
git checkout -q -- .release-check
printf 'format = 1\n' > .auditer-stamp; g add .auditer-stamp; g commit -q -m 'auditer stamp'
run "$r"
hasnt "and when a later commit touches only .auditer-stamp" "no read-through|read-through record"
has "a holding stamp and a covering record leave the gate clean" "gate: 0 FAIL"
printf 'more planted: other@plant.test\n' >> plants/fixture.txt; g add -A; g commit -q -m 'one more plant'
run "$r"
has "one more hit than ruled fails again (every version counts)" "FAIL accept-mismatch mail plants/fixture.txt: ruled 1, found 3"
has "and its hits are listed" "FAIL mail tree plants/fixture.txt:2"
printf 'My code is here.\n' >> plants/wording.md; g add -A; g commit -q -m 'one more wording plant'
run "$r"
has "one more claim than ruled fails again" "FAIL accept-mismatch wording plants/wording.md: ruled 1, found 2"
has "and both claims are listed" "FAIL wording tree plants/wording.md:2"
has "a commit after the record that changes more fails the gate, naming the range to rule" "FAIL gate commits after the read-through record change more than .release-check and .auditer-stamp: a candidate pass over the lines added in $(git rev-parse --short=12 "$head")\.\.$(git rev-parse --short=12 HEAD)"
printf 'read-through\t%s\t2026-01-04\n' "$(git rev-parse HEAD)" >> .release-check; g add .release-check; g commit -q -m 'next record'
run "$r"
hasnt "a newer record covers the new HEAD: the newest row counts" "no read-through|read-through record"
printf 'nonsense row\n' >> .release-check; g add -A; g commit -q -m 'bad row'
run "$r"
has "an unknown .release-check row fails" "FAIL setup .release-check:6: not an accept, read-through, errata or aur row"
mkdir -p reference; printf 'x\n' > reference/upstream.txt; g add -A; g commit -q -m 'tracked reference'
run "$r"
has "a tracked reference/ directory fails" "FAIL presence 1 files tracked under a reference/ directory.*"
# The README's "Why not" section: fails without it, warns per claim.
printf '# x\n\n## Usage\nnothing here\n' > README.md; g add -A; g commit -q -m 'readme'
run "$r"
has "a README without a Why not section fails" 'FAIL comparison README.md has no "Why not" section'
cat > README.md <<'EOF'
# x
## Why not othertool
| tool | idle memory | source |
|---|---|---|
| othertool | 284 MiB | bench |
| othertool 1.4.2, 2026-01-05 | 284 MiB | bench:C-7 |
| text config | yes | no ([docs](https://othertool.test/config)) |
| othertool 1.4.2 | 300 MiB | bench:C-7 |
| reads old files | yes (D-912) | no ([docs](https://othertool.test/v2)) |
- othertool is bloated
- othertool has a plugin store; this one does not ([its page](https://othertool.test))
- a claim with no evidence
- betterment of the slowness, a near miss (D-901)
```text
slow inside a fence
```
## Next
- no evidence needed here, and better is fine
EOF
g add -A; g commit -q -m 'why not'
run "$r"
has "a number without version and date warns" "WARN comparison README.md:5: a number without the other tool's version and the date"
has "a version without the date warns" "WARN comparison README.md:8: a number without.*"
has "a table row without evidence warns" "WARN comparison README.md:5: a claim without a B-n, D-nnn, trust row or link"
has "a listed adjective warns" "WARN comparison README.md:10: a word from the comparison list"
has "a list item without evidence warns" "WARN comparison README.md:12: a claim without.*"
hasnt "the header row, a cited row, a linked row, ids and links as numbers, near misses, a fence, the next section" "README\.md:(3|4|6|7|9|11|13|14|15|16|17|18):"
has "the section's summary" "comparison: 0 FAIL, 6 WARN"
printf '# x\n## Why not something else\nNo prior art found.\n- searched "multi iso usb" on the AUR\n' > README.md; g add -A; g commit -q -m 'none'
run "$r"
has "no prior art without the searches' date fails" 'FAIL comparison README.md:3: "No prior art found" without the searches and their date'
hasnt "the searches need no evidence" "WARN comparison"
printf '# x\n## Why not something else\nNo prior art found.\n- searched "multi iso usb" on the AUR, 2026-01-06\n' > README.md; g add -A; g commit -q -m 'dated'
run "$r"
has "no prior art with dated searches passes" "comparison: 0 FAIL, 0 WARN"
# auditer's verify call: its reasons, its other exits, a missing checkout.
runwith STUB_STAMP=bad "$r"
is "a stamp that does not hold: exit 1" "$st" 1
has "each reason is one gate line" "FAIL gate auditer stamp: stamp: no \.auditer-stamp at HEAD"
has "the second reason too" "FAIL gate auditer stamp: stamp: mac does not hold"
runwith STUB_STAMP=2 "$r"
has "a usage error is a check that could not run" "FAIL gate auditer stamp: the verify call exited 2"
runwith STUB_STAMP=1 "$r"
has "exit 1 with no reason still fails" "FAIL gate auditer stamp: does not hold, no reason given"
runwith PUBLIC_RELEASE_AUDITER="$dir/noaud" "$r"
has "no auditer checkout fails" "FAIL gate auditer stamp: no auditer checkout \(PUBLIC_RELEASE_AUDITER\)"
# The folder auditer that nobody named, only found beside the kit: a real one of the user's, no link, not open to everybody.
mkdir -p "$dir/pg/kit"; ln -s "$(cd "$here/../.." && pwd)" "$dir/pg/kit/release"; cp -R "$dir/aud" "$dir/pg/auditer"
beside() { set +e; env -u PUBLIC_RELEASE_AUDITER sh "$dir/pg/kit/release/scripts/release-check" "$r" > "$dir/out" 2> "$dir/err"
    st=$?; set -e; }
beside; hasnt "the folder beside the kit is found" "FAIL gate auditer stamp"
chmod 777 "$dir/pg/auditer"; beside
none="FAIL gate auditer stamp: no auditer checkout \(PUBLIC_RELEASE_AUDITER\)"
has "  one that everybody can write to is not used" "$none"
is "  and the run says why" "$(grep -c "/pg/auditer is not used: others can write to /" "$dir/err")" 1
chmod 755 "$dir/pg/auditer"; chmod 777 "$dir/pg/auditer/fuguhiki"; beside; has "  nor one with an open folder in it" "$none"
is "  which is named" "$(grep -c "others can write to .*/pg/auditer/fuguhiki; shut it" "$dir/err")" 1
chmod 755 "$dir/pg/auditer/fuguhiki"; mv "$dir/pg/auditer" "$dir/pg/real"; ln -s real "$dir/pg/auditer"; beside
has "  nor a link" "$none"
runwith PUBLIC_RELEASE_AUDITER="$dir/pg/auditer" "$r"; hasnt "  a link that was named is" "FAIL gate auditer stamp"
# cargo obeys a settings file in every folder above the source: with one that others can write to, nothing is built, sticky or
# not. The rest of the way up is this computer's, so the first open folder is asked for by its name.
b=$(cd "$dir" && pwd -P)/up; mkdir -p "$b/a/kit/release/scripts" "$b/bin"; k=$b/a/kit/release
cp "$here/../../scripts/release-check" "$here/../../scripts/own-folder" "$here/../../scripts/release-check-licences.toml" "$k/scripts/"
mkdir -p "$k/release-check/src"; for x in Cargo.toml Cargo.lock src/main.rs; do : > "$k/release-check/$x"; done
printf '#!/bin/sh\necho "$PWD" >> "%s/built"\nmkdir -p target/release\ncp /bin/true target/release/release-check\n' "$b" > "$b/bin/cargo"
chmod +x "$b/bin/cargo"
build() { (PATH="$b/bin:$PATH"; set +e; sh "$k/scripts/release-check" "$r" > "$dir/out" 2> "$dir/err"; echo "$?") }
is_open() { sh "$k/scripts/own-folder" --build "$k/release-check" || :; }
for mode in 777 1777; do
    chmod "$mode" "$b"
    is "a folder three above the source is open ($mode): it is named" "$(is_open)" "$b"
    is "  nothing is built, exit 2" "$(build) $(ls "$b/built" 2> /dev/null)" "2 "
    is "  and the run says why" "$(grep -c "not built: others can write to $b, " "$dir/err")" 1
done
chmod 755 "$b"; chmod 666 "$k/release-check/src/main.rs"
is "a source that others can write to is named, and nothing is built" "$(is_open) $(build)" "$k/release-check/src/main.rs 2"
chmod 644 "$k/release-check/src/main.rs"; above=$(is_open)
is "shut again it is not the open one" "$(case $above in "$b"*) echo still ;; *) echo no ;; esac)" no
[ -n "$above" ] || is "  and it is built, in its own folder" "$(build) $(cat "$b/built")" "0 $k/release-check"
# A program that is newer than its source is started without a build. Who can write beside it is asked all the same, and who can
# write to the check script that it starts.
t=$k/release-check/target/release; mkdir -p "$t" "$b/a/kit/templates"; : > "$b/a/kit/templates/check-standard.sh"
printf '#!/bin/sh\necho ran >> "%s/ran"\n' "$b" > "$t/release-check"; chmod 755 "$t/release-check"
ran() { set -- "$(build)"; echo "$1 $(grep -c ran "$b/ran" 2> /dev/null)"; }
is "a program that is there already is started" "$(ran)" "0 1"
for open in "$t" "$t/release-check" "$b/a/kit/templates"; do
    chmod 777 "$open"; is "  not when others can write to ${open#"$b/a/kit/"}" "$(ran)" "2 1"
    is "  and the run says why" "$(grep -c "not started: others can write to $open, " "$dir/err")" 1; chmod 755 "$open"
done
is "  and shut again it is" "$(ran)" "0 2"
if [ -z "$above" ]; then # what it builds is shut, whatever the umask
    rm "$t/release-check"; printf '#!/bin/sh\numask > "%s/mask"\n' "$b" > "$b/bin/cargo"
    (umask 002; build > /dev/null); is "  a build takes no open umask" "$(cat "$b/mask")" 0022
fi
run --counts "$r"
hasnt "--counts prints no place" "^(FAIL|WARN|LIST) [a-z:0-9-]+ (tree|history|message|binary)"
has "--counts prints the class counts" "count mail [0-9]+"
(export PUBLIC_RELEASE_TOKENS="$dir/none"; run "$r")
has "a missing tokens file fails (a check that could not run)" "FAIL setup tokens file missing or unreadable"
# The public identity is the clone's: unset, not noreply, or listed fails setup.
printf 'zorblax secret\npubname\n' > "$dir/tok-name"; runwith PUBLIC_RELEASE_TOKENS="$dir/tok-name" "$r"
has "the public name on the tokens list fails" "FAIL setup the clone's public name or login is on the tokens list or the label map"
is "  once" "$(grep -c '^FAIL setup the clone' "$dir/out")" 1
printf 'pubhandle\n' > "$dir/tok-login"; runwith PUBLIC_RELEASE_TOKENS="$dir/tok-login" "$r"
has "the noreply login on the tokens list fails" "FAIL setup the clone's public name or login.*"
{ cat "$f/labels.tsv"; printf 'pubname\ta label\t\n'; } > "$dir/map-name"; runwith PUBLIC_RELEASE_LABELS="$dir/map-name" "$r"
has "the public name relabelled in the map fails" "FAIL setup the clone's public name or login.*"
run "$r"
hasnt "the clone's own identity raises no setup failure" "FAIL setup (git config|the clone)"
git config user.email someone@fixturebox.test; run "$r"; git config user.email 1234567+Pubhandle@users.noreply.github.com
has "a user.email not noreply fails" "FAIL setup the clone's user.email is not a GitHub noreply address"
git config --unset user.email; runwith GIT_CONFIG_GLOBAL=/dev/null "$r"; git config user.email 1234567+Pubhandle@users.noreply.github.com
has "an unset user.email fails" "FAIL setup git config user.name or user.email unset in this clone"
# --only: the named checks alone, nothing of the others started, and a verdict that says so.
mkdir "$dir/shim"; printf '#!/bin/sh\n: > "%s"\nexit 1\n' "$dir/started" | tee "$dir/shim/python" > "$dir/shim/cargo-deny"
chmod +x "$dir/shim/python" "$dir/shim/cargo-deny"
set +e; env PATH="$dir/shim:$PATH" sh "$check" --only private-data,identity "$r" > "$dir/out" 2> "$dir/err"; st=$?; set -e
is "--only: its checks' failures fail" "$st" 1
is "--only: the summary lines of the named checks" "$(sed -n 's/^\([a-z][a-z ]*\): [0-9].*/\1/p' "$dir/out" | tr '\n' ',')" "private data,identity,"
has "--only: the verdict names them" "release-check: FAIL \([0-9]+\), only private-data, identity"
is "--only: no program of another check is started" "$(ls "$dir/started" 2>/dev/null)" ""
n="$dir/clean"; git init -q "$n"; git -C "$n" config user.name pubname
git -C "$n" config user.email 1234567+Pubhandle@users.noreply.github.com
c() { TZ=UTC git -C "$n" "$@"; }
printf 'plain\n' > "$n/a.md"; c add a.md; c commit -q -m first
run --only private-data,identity "$n"
has "--only: a clean repo passes, and the verdict is no plain PASS" "release-check: PASS, only private-data, identity"
is "  exit 0" "$st" 0
for bad in nonsense private-data,nonsense ''; do run --only "$bad" "$r"; is "--only '$bad': usage error" "$st" 2; done
run --authors --only credit "$r"; is "--authors with --only: usage error" "$st" 2
# --rev: a commit no branch has, as a commit hook builds it. HEAD and the branches beside it are not read.
printf 'a zorblax secret\n' > "$n/a.md"; c add a.md; new=$(echo candidate | c commit-tree "$(c write-tree)" -p HEAD)
run --only private-data,identity --rev "$new" "$n"
is "--rev: a planted word in the candidate fails" "$st" 1
has "  by its place" "FAIL token:1 tree a\.md:1"
run --only private-data,identity "$n"; is "  and HEAD stays clean" "$st" 0
c update-ref refs/heads/kip "$new"
run --only private-data,identity "$n"; is "  a branch beside HEAD is read" "$st" 1
run --only private-data,identity --rev HEAD "$n"; is "--rev: a branch beside the commit is not read" "$st" 0
c tag -a -m 'a zorblax secret' v1; run --only private-data,identity --rev HEAD "$n"
has "--rev: a tag is" "FAIL token:1 tag-message refs/tags/v1:1"
c tag -d v1 > /dev/null
c tag -a -m plain zorblax-player; c tag v1 zorblax-player; c tag -d zorblax-player > /dev/null; run --only private-data,identity --rev HEAD "$n"
has "--rev: the name inside a tag, which a copy under a new one keeps" "FAIL name:2 tag-header refs/tags/v1"
c tag -d v1 > /dev/null
nul=$({ c cat-file commit HEAD; printf '\000a zorblax secret\n'; } | c hash-object -t commit -w --literally --stdin)
run --only private-data --rev "$nul" "$n"
has "--rev: what follows a zero byte in a message" "FAIL token:1 message-as-stored $H:2"
# From a hook of another repo: the one that is named is read.
git init -q "$dir/hook"; set +e; GIT_DIR="$dir/hook/.git" GIT_WORK_TREE="$dir/hook" GIT_INDEX_FILE="$dir/hook/.git/index" \
    sh "$check" --only private-data,identity --rev HEAD "$n" > "$dir/out" 2> "$dir/err"; st=$?; set -e
is "a GIT_DIR handed down does not win over the repo that is named" "$st $(cat "$dir/err")" "0 "
c tag side "$new"; run --only private-data --rev HEAD "$n"
has "--rev: a commit only a tag leads to is read" "FAIL token:1 history $H a\\.md:1"
c tag -d side > /dev/null
run --only gate --rev "$new" "$n"
has "--rev: the stamp is HEAD's, so it did not run" "FAIL gate auditer stamp: it is verified at HEAD, and --rev names another commit"
run --only gate --rev HEAD "$n"; hasnt "  but for HEAD itself" "FAIL gate auditer stamp"
# settings: the standard's own check script is asked, in a folder with the commit's standard.toml alone; the owner's
# file is the one it knows.
own="$HOME/.config/llm_slop_rules"; mkdir -p "$own"; printf '[commits]\nemail = "a@example.org"\n[close]\ncommits = "count"\n' > "$own/config.toml"
printf '[commits]\n' > "$n/standard.toml"; c add standard.toml; c commit -q -m settings; run --only settings "$n"
has "settings: one from the owner's own file fails" "FAIL settings commits\.email is not from standard\.toml: .*"
has "  and only that one, without its value" "settings: 1 FAIL"
printf '[commits]\nemail = "b@example.org"\n' > "$n/standard.toml"; run --only settings "$n"
has "  the commit counts, not the working tree" "settings: 1 FAIL"
c commit -q -a -m own; run --only settings "$n"; has "  in standard.toml it passes" "settings: 0 FAIL"
printf '[auditer]\npath = "/x"\n' >> "$n/standard.toml"; c commit -q -a -m path; run --only settings "$n"
has "settings: a path of this machine in standard.toml fails" "FAIL settings standard\.toml is refused; .*"
c rm -q standard.toml; mkdir -p "$n/scripts"; echo ': > "$HOME/ran"' > "$n/scripts/check-standard.sh"; c add scripts; c commit -q -m old
run --only settings "$n"; has "settings: a script from before them has none" "settings: 0 FAIL"
echo '    --settings) : ;;' >> "$n/scripts/check-standard.sh"; c commit -q -a -m newer; run --only settings "$n"
has "  and a newer one without the file is asked for" "settings: 1 FAIL"; is "  and never run" "$(ls "$HOME/ran" 2>/dev/null)" ""
mv "$own/config.toml" "$dir/"
# --staged: what the next commit would hold, for a pre-commit hook. The history and the working tree are not read.
printf 'plain\n' > "$n/a.md"; printf 'a zorblax secret\n' > "$n/b.md"; c add a.md b.md; printf 'plain\n' > "$n/b.md"
run --staged "$n"
is "--staged: a private word fails" "$st" 1
has "  by its place, as it is staged" "FAIL token:1 tree b\.md:1"
has "  the verdict says what was read" "release-check: FAIL \(1\), only private-data in what is staged"
cp "$n/.git/index" "$dir/index"; c rm -q -f --cached b.md; run --staged "$n"; is "  taken out again it passes" "$st" 0
set +e; (cd "$n" && GIT_INDEX_FILE=../index sh "$check" --staged) > "$dir/out" 2> "$dir/err"; st=$?; set -e
has "--staged: the index a hook hands down is the one that is read" "FAIL token:1 tree b\\.md:1"
printf 'a zorblax secret\n' > "$n/b.md"; c add b.md
c commit -q -m 'a zorblax secret'; c rm -q --cached b.md
printf 'GIF89a\000' > "$n/p.gif"; c add p.gif
began=$(date +%s%N); run --staged "$n"; took=$((($(date +%s%N) - began) / 1000000))
is "--staged: a clean index passes, whatever the history holds" "$st" 0
has "  the new binary is listed" "LIST binary binary $H p\.gif"; has "  and counted" "private data: 0 FAIL, 1 WARN, 1 LIST, 0 accepted"
if [ "$took" -lt 1000 ]; then say ok "  in under a second"; else say fail "  in under a second: $took ms"; fi
c add b.md; printf 'accept\ttoken:1\tb.md\t2\tplanted\n' > "$n/.release-check"; c add .release-check; run --staged "$n"
is "--staged: an accept row's count is the most there may be" "$st" 0
printf 'a zorblax secret\n%.0s' 1 2 3 > "$n/b.md"; c add b.md; run --staged "$n"; is "  and one more fails" "$st" 1
c rm -q --cached b.md .release-check; mv "$n/b.md" "$n/.release-check" "$dir/"
run --staged --only gate "$n"; is "--staged with --only: usage error" "$st" 2
# wording: a claim in a line only the history still has is listed, once, and fails nothing.
printf 'x\nI wrote this\nand here I\nbuilt more\nI made it, "I coded it"\n' > "$n/w.md"; c add w.md; c commit -q -m old
printf '1\n' >> "$n/w.md"; c commit -q -a -m 'a second version'
run --only wording "$n"; has "wording: in HEAD the three fail" "wording: 3 FAIL, 0 LIST, 0 accepted"
printf 'x\nand here I\nread\n"I made it", "I coded it"\n' > "$n/w.md"; c commit -q -a -m reworded; run --only wording "$n"
is "wording: a reworded HEAD passes" "$st" 0
has "  the old claims are listed, each once" "wording: 0 FAIL, 3 LIST, 0 accepted"
is "  by place" "$(sed -n 's/^LIST wording history [0-9a-f]\{12\} //p' "$dir/out" | sort | tr '\n' ' ')" "w.md:2 w.md:3 w.md:5 "
hasnt "  never by text" "wrote|built|made"
run --only private-data,wording "$n"; has "  the same when the private-data check reads the history for both" \
    "wording: 0 FAIL, 3 LIST, 0 accepted"
printf 'x\n```\nI wrote this\n```\n' > "$n/w.md"; c commit -q -a -m quoted; run --only wording "$n"
has "  a line HEAD has in a quotation is not listed" "wording: 0 FAIL, 2 LIST, 0 accepted"
# presence: a film nobody can pause is noted, and a GIF in its place is not.
printf '# x\n![demo](film.gif)\n' > "$n/README.md"; c add README.md; c commit -q -m film; run --only presence "$n"
has "a GIF in the README is noted" "WARN presence README\.md:2: a GIF, which nobody can pause: .*"
fails=$(sed -n 's/^presence: //p' "$dir/out")
printf '# x\n[![demo](film.gif)](film.webm)\n' > "$n/README.md"; c commit -q -a -m linked; run --only presence "$n"
hasnt "  one that links to the film is not" "GIF"
is "  and no FAIL is counted for it" "$(sed -n 's/^presence: //p' "$dir/out")" "$fails"
# With no tag a README promises what is not there; and a table that a tool wrapped shows as text, in each document.
printf '# tool\n`tool` is in the AUR\n' > "$n/README.md"; printf '| a | |---| | 1 |\n' > "$n/t.md"
c add README.md t.md; c commit -q -m promise; run --only presence "$n"
has "a package before the first tag is noted" "WARN presence README\.md:2: a package, a release page or a version .*"
has "a wrapped table is noted" "WARN presence t\.md:1: a table wrapped into text, .*"
is "  and no FAIL is counted for them" "$(sed -n 's/^presence: //p' "$dir/out")" "$fails"
# Each content is read once and by one git, however many names it has, and no more than twenty lines of it are named.
awk 'BEGIN { for (i = 0; i < 25; i++) print "| a | |---| | 1 |" }' > "$n/t.md"; mkdir "$n/same" "$dir/count"
for i in 1 2 3 4 5 6 7 8 9; do for j in 1 2 3 4 5 6 7 8 9; do cp "$n/t.md" "$n/same/$i$j.md"; done; done
cp "$n/t.md" "$n/same/pyproject.toml"; c add t.md same; c commit -q -m same
printf '#!/bin/sh\ncase "$*" in *cat-file*) echo x >> "%s" ;; esac\nexec %s "$@"\n' "$dir/count/n" "$(command -v git)" > "$dir/count/git"
chmod +x "$dir/count/git"; (PATH="$dir/count:$PATH"; run --only presence,dependencies "$n")
hasnt "  a hundred documents are all named" "more documents"
has "  a document with many is cut short" "WARN presence same/42\.md: 5 more lines like these"
is "  each line of the others is there" "$(grep -c '^WARN presence same/..\.md:[0-9]*: a table' "$dir/out")" 1620
if [ "$(wc -l < "$dir/count/n")" -lt 10 ]; then say ok "  and git is started a few times, not for each"
else say fail "  git was started $(wc -l < "$dir/count/n") times"; fi
cp -R "$n/same" "$n/more"; c add more; c commit -q -m more; run --only presence "$n"
has "  after a hundred documents the others are a number" "WARN presence 6[45] more documents with lines like these"
awk 'BEGIN { for (i = 0; i < 300000; i++) print "![a](a.gif)" }' > "$n/more/README.md"; c add more; c commit -q -m many
set +e; timeout 20 sh "$check" --only presence "$n" > "$dir/out" 2>&1; set -e
has "  the lines of many pictures are counted once" "WARN presence more/README\.md:20: a GIF, .*"
c rm -q -r same more; printf '| a | |---| | 1 |\n' > "$n/t.md"; c commit -q -a -m less
c tag -a -m v0.1.0 v0.1.0; run --only presence "$n"; hasnt "  with a tag the package may be named" "README\.md:2: a package"
c tag -d v0.1.0 > "$dir/out"
# Tags that lead to one another: each is read once, not once for each name that leads there.
export GIT_COMMITTER_DATE='1767225600 +0200'; c tag -a -m x chain0; i=0
while [ "$i" -lt 40 ]; do c tag -a -m x "chain$((i + 1))" "chain$i" 2> /dev/null; i=$((i + 1)); done
unset GIT_COMMITTER_DATE
run --only identity "$n"; was=$(grep -c "^FAIL offset tagger refs/tags/chain" "$dir/out" || :)
is "a row of tags is read once" "$was" 41
c tag -l 'chain*' > "$dir/chain"; while read -r t; do c tag -d "$t" > "$dir/none"; done < "$dir/chain"
# --names: the label map's names in files; with none named, in every tracked file as the working tree holds it.
printf 'one zorblax-player\n' > "$n/a.md"; printf 'one zorblax-player\n' > "$n/untracked.md"
names() { set +e; (cd "$n" && sh "$check" --names "$@") > "$dir/out" 2> "$dir/err"; st=$?; set -e; }
names; is "--names: a tracked file with a relabelled name fails" "$st" 1
is "  by place, and an untracked one is not read" "$(cut -d' ' -f3- "$dir/out" | tr '\n' ' ')" "tree a.md:1 "
names untracked.md; is "--names: a named file is read" "$(cut -d' ' -f3- "$dir/out")" "tree untracked.md:1"
c checkout -q a.md; names; is "--names: none is there" "$st" 0
run --rev nosuch "$n"; is "--rev: no such commit ends the run" "$st" 2
run --rev --counts "$n"; is "--rev without a commit: usage error" "$st" 2
cd "$dir"; run "$dir/nothere"
is "not a repo: usage error" "$st" 2

[ "$rc" -eq 0 ] && echo "test: PASS" || echo "test: FAIL"
exit "$rc"
