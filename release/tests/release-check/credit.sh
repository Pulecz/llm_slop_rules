#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# credit.sh - release-check's credit, dependencies, metadata and AUR checks, each on
# a small repo of its own: one that passes, then one planted fault at a time.
#
#   sh tests/release-check/credit.sh [nawk]    with `nawk`, every awk is the one-true-awk
#
# Prints one line per assertion, `ok` or `FAIL`; exit 1 on any FAIL. Runs the real cargo-deny,
# exiftool and makepkg, offline.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
check="$here/../../scripts/release-check"
dir=$(mktemp -d); trap 'rm -rf -- "$dir"' EXIT INT TERM
export LC_ALL=C GIT_CONFIG_NOSYSTEM=1 HOME="$dir/home" TMPDIR="$dir/tmp" CARGO_NET_OFFLINE=true
mkdir -p "$HOME" "$TMPDIR"
unset XDG_CONFIG_HOME PUBLIC_RELEASE_PKGBUILD 2>/dev/null || true
git config --global user.name 'Fixture Owner'; git config --global user.email owner@fixturebox.test
printf 'zorblax secret\nplantcrate\n' > "$dir/tokens"; printf '# none\n' > "$dir/labels.tsv"
export PUBLIC_RELEASE_TOKENS="$dir/tokens" PUBLIC_RELEASE_LABELS="$dir/labels.tsv" RELEASE_CHECK_HOST=fixturebox PUBLIC_RELEASE_AUDITER="$dir/noaud"
rc=0
say() { if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2"; rc=1; fi; }
is() { if [ "$2" = "$3" ]; then say ok "$1"; else say fail "$1: expected '$3', got '$2'"; fi; }
has() { if grep -q -x -E -e "$2" "$dir/out"; then say ok "$1"; else say fail "$1: no line matching '$2'"; fi; }
hasnt() { if grep -q -E -e "$2" "$dir/out"; then say fail "$1: a line matches '$2'"; else say ok "$1"; fi; }
run() { set +e; sh "$check" "$@" > "$dir/out" 2> "$dir/err"; set -e; [ ! -s "$dir/err" ] || { say fail "stderr: $(head -n 1 "$dir/err")"; }; }
runpkg() { PUBLIC_RELEASE_PKGBUILD="$1"; export PUBLIC_RELEASE_PKGBUILD; run "$r"; unset PUBLIC_RELEASE_PKGBUILD; }
if [ "${1:-}" = nawk ]; then
    mkdir "$dir/nawk"; ln -s "$(command -v nawk || echo /nonexistent/nawk)" "$dir/nawk/awk"; PATH="$dir/nawk:$PATH"; export PATH
    is "every awk is the one-true-awk" "$(awk --version 2>&1 | cut -c1-12 | head -n 1)" "awk version "
fi

r="$dir/demo"; git init -q -b main "$r"; cd "$r"
git config user.name pubname; git config user.email 1234567+Pubhandle@users.noreply.github.com
export GIT_COMMITTER_DATE='2026-01-02T10:00:00+0000' GIT_AUTHOR_DATE='2026-01-02T10:00:00+0000'
git config commit.gpgsign false; git config tag.gpgsign false
MA='Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>'; MB='Co-Authored-By: Claude Fable 5.1 (1M context) <noreply@anthropic.com>'
commit() { git add -A; git commit -q "$@"; }
printf 'GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007\n' > LICENSE

# --- The README's first block, and AUTHORS.
printf '# demo\n\nIt was **vibecoded**: pubname had it\nwritten by Claude Opus 5 and Claude Fable 5.1, following [llm_slop_rules](https://x.test).\nIt may contain hallucinated code.\n\n## Usage\n' > README.md
printf 'aur\tnone\tthe fixture has no package\n' > .release-check
commit -m start -m "$MA"; echo b > b; commit -m two -m "$MB"
run "$r"
has "credit: a first block with the four parts and both models passes" "credit: 0 FAIL, 2 models, 0 outside contributors"
has "aur: an \`aur none\` row passes" "aur: 0 FAIL"
has "dependencies: a repo with none passes" "dependencies: 0 FAIL, 0 accepted, 0 Cargo.lock"
block() { printf '# demo\n\n%s\n\n## Usage\nvibecoded llm_slop_rules hallucinated\n' "$1" > README.md; commit -m block -m "$MA"; run "$r"; }
block 'pubname had it written by Claude Opus 5 and Fable 5.1.'
has "credit: no \"vibecoded\" fails (a later section does not count)" "FAIL credit README.md's first block: \"vibecoded\" is missing.*"
has "credit: no standard fails" "FAIL credit README.md's first block: the standard is not named.*"
has "credit: no \"hallucinated\" fails" "FAIL credit README.md's first block: \"hallucinated\" is missing.*"
hasnt "credit: a model without the vendor's name counts" "model [0-9] of"
block 'Vibecoded, llm_slop_rules, hallucinated. pubname had it written by Claude Opus 5.5. <!-- and Claude Fable 5.1 -->'
has "credit: \"Opus 5.5\" does not name \"Opus 5\"" "FAIL credit README.md's first block: model 1 of \`release-check --authors\` is not named.*"
has "credit: a comment does not count" "FAIL credit README.md's first block: model 2 of.*"
block 'Claude Opus 5, Claude Fable 5.1: vibecoded, llm_slop_rules, hallucinated. Someone wrote it.'
has "credit: no \"had it written by\" fails" "FAIL credit README.md's first block: \"<public name> had it written by\" is missing.*"
good='Vibecoded, llm_slop_rules, hallucinated. pubname had it written by Claude Opus 5'
printf 'aur\tnone\tno package\nerrata\tClaude Fable 5.1\tthe trailer was wrong\n' > .release-check; block "$good."
has "credit: an errata row takes a wrong model out" "credit: 0 FAIL, 1 models, 0 outside contributors"
outside() { echo "$1" >> work; git add -A; git commit -q --author "$1 <$1@people.test>" -m "work by $1" ${2:+-m "$2"}; }
outside Ada; outside Bo "$MA"; block "$good, with contributions from Ada (by hand)."
has "credit: a contributor not named fails, by number" "FAIL credit README.md's first block: contributor 2 of \`release-check --authors\` is not named"
hasnt "credit: no contributor's name is printed" "Ada|Bo "
block "$good, with contributions from Ada (by hand) and Bo (with Claude Opus 5)."
has "credit: up to three contributors named pass" "credit: 0 FAIL, 1 models, 2 outside contributors"
outside Cy; outside Di; block "$good, with many contributions."
has "credit: four contributors need AUTHORS" "FAIL credit AUTHORS missing with 4 outside contributors.*"
has "credit: and the first block says so" "FAIL credit README.md's first block: more than three contributors.*"
printf '# demo\n\n%s, with contributions from 4 people (AUTHORS).\n' "$good" > README.md
sh "$check" --authors "$r" > "$dir/authors"; cp "$dir/authors" AUTHORS; commit -m authors -m "$MA"; run "$r"
has "credit: the generated AUTHORS passes" "credit: 0 FAIL, 1 models, 4 outside contributors"
is "authors: how each worked" "$(grep -c -x -e '  Ada (by hand)' -e '  Bo (with Claude Opus 5)' -e '  Claude Opus 5' AUTHORS)" 3
is "authors: no address in it" "$(grep -c @ AUTHORS || true)" 0
echo '  Eve (by hand)' >> AUTHORS; commit -m edited -m "$MA"; run "$r"
has "credit: an edited AUTHORS fails" "FAIL credit AUTHORS is not what \`release-check --authors\` prints"
cp "$dir/authors" AUTHORS; commit -m restored -m "$MA"; outside Flo; run "$r"
has "credit: a stale AUTHORS fails" "FAIL credit AUTHORS is not what.*"

# --- Dependencies: the crates' licences.
crate() { mkdir -p "$1/src"; : > "$1/src/lib.rs"; printf '[package]\nname = "%s"\nversion = "1.0.0"\nedition = "2021"\n%s\n' "$(basename "$1")" "$2" > "$1/Cargo.toml"; }
app() { mkdir -p app/src; echo 'fn main() {}' > app/src/main.rs
    { printf '[package]\nname = "app"\nversion = "1.0.0"\nedition = "2021"\nlicense = "GPL-3.0-or-later"\n[workspace]\n[dependencies]\n'
      for d in "$@"; do echo "$d = { path = \"libs/$d\" }"; done; } > app/Cargo.toml
    (cd app && cargo generate-lockfile --offline -q); commit -m app; run "$r"; }
crate app/libs/fits 'license = "MIT OR GPL-2.0-only"'; crate app/libs/gpl2 'license = "GPL-2.0-only"'
crate app/libs/plantcrate 'license = "CDDL-1.0"'; crate app/libs/agpl 'license = "AGPL-3.0-or-later"'
app fits
has "licences: a fitting set passes, the lock not at the root" "dependencies: 0 FAIL, 0 accepted, 1 Cargo.lock"
app fits gpl2 agpl
has "licences: GPL-2.0-only fails, by crate" "FAIL licence app/Cargo.lock:gpl2: GPL-2.0-only: not a licence the FSF lists.*"
has "licences: AGPL-3.0 fails in a GPL project" "FAIL licence app/Cargo.lock:agpl:.*"
hasnt "licences: a fitting crate is not listed" "FAIL licence app/Cargo.lock:(fits|app)"
printf 'aur\tnone\tno package\naccept\tlicence\tapp/Cargo.lock:gpl2\t1\truled for the fixture\n' > .release-check
printf 'GNU AFFERO GENERAL PUBLIC LICENSE\nVersion 3, 19 November 2007\n' > LICENSE; app fits gpl2 agpl
has "licences: an accept row by crate, and AGPL-3.0 in an AGPL project" "dependencies: 0 FAIL, 1 accepted, 1 Cargo.lock"
app fits plantcrate
has "licences: a row that matches nothing any more fails" "FAIL accept-mismatch licence app/Cargo.lock:gpl2: ruled 1, found 0"
has "licences: a crate whose name is a private token is withheld" "FAIL licence a place withheld: its name holds a private token"
hasnt "licences: and never printed" "plantcrate"
printf 'aur\tnone\tno package\n' > .release-check; echo 'gpl2 = { path = "libs/gpl2" }' >> app/Cargo.toml; commit -m stale; run "$r"
has "licences: a stale lock could not be checked" "FAIL licence app/Cargo.lock: cargo-deny exited 1: a check that could not run.*"
git rm -q -r app; crate spikes/s1/x 'license = "CDDL-1.0"'; crate tool ''; echo '{}' > package.json; commit -m others; run "$r"
has "licences: a Cargo.toml with no lock fails" "FAIL licence tool/Cargo.toml: no Cargo.lock at or above it.*"
has "licences: another language's manifest fails" "FAIL licence package.json: dependencies of a language no check reads yet.*"
hasnt "licences: a spike's manifest is left out" "spikes/"
git rm -q -r tool package.json spikes; commit -m clean
# A pyproject.toml passes only when it says outright that it has no dependency.
pyproject() { printf '%b' "$2" > pyproject.toml; git add pyproject.toml; commit -m pyproject; run "$r"
    if [ "$3" = pass ]; then has "pyproject: $1 passes" "dependencies: 0 FAIL, .*"
    else has "pyproject: $1 fails" "FAIL licence pyproject.toml: dependencies of a language no check reads yet.*"; fi; }
none='[project]\nname = "x"\nversion = "1"\ndependencies = []\n'
pyproject "an empty dependency list" "$none" pass
pyproject "no list, a build backend and a tool table" '[build-system]\nrequires = ["setuptools"]\n[project]\nname = "x"\n[tool.ruff]\nline-length = 120\n' pass
pyproject "a dependency" '[project]\nname = "x"\ndependencies = ["requests"]\n' fail
pyproject "an extra" "$none"'[project.optional-dependencies]\nall = ["rich"]\n' fail
pyproject "a dependency group" "$none"'[dependency-groups]\ndev = ["pytest"]\n' fail
pyproject "a list left to the backend" '[project]\nname = "x"\ndynamic = ["dependencies"]\n' fail
pyproject "a list in a tool's own table" "$none"'[tool.poetry.dependencies]\nrequests = "*"\n' fail
pyproject "a group in a tool's own table" "$none"'[tool.poetry.group.dev]\nx = 1\n' fail
pyproject "no project table" '[tool.ruff]\nline-length = 120\n' fail
pyproject "a file that does not parse" "$none"'dependencies = [\n' fail
mkdir "$dir/badpy"; printf '#!/bin/sh\nexit 1\n' > "$dir/badpy/python"; chmod +x "$dir/badpy/python"
set +e; env PATH="$dir/badpy:$PATH" sh "$check" "$r" > "$dir/out" 2> "$dir/err"; set -e
has "pyproject: a python that cannot read it is a check that could not run" "FAIL licence pyproject.toml: python exited 1: a check that could not run.*"
git rm -q pyproject.toml; commit -m clean

# --- Vendored code.
mkdir -p vendor/lib/src vendor/ok/src third_party static
echo x > vendor/lib/src/a.c; echo x > vendor/ok/src/a.c; echo MIT > vendor/ok/COPYING.txt
echo x > third_party/one.h; printf '/* Copyright 2020 A */\n' > third_party/two.h; echo x > static/x.min.js; commit -m vendored; run "$r"
has "vendored: a directory without a licence file" "FAIL vendored vendor/lib: vendored without its licence notice"
has "vendored: a file with no notice" "FAIL vendored third_party/one.h:.*"
has "vendored: a minified file" "FAIL vendored static/x.min.js:.*"
hasnt "vendored: a licence file, or a notice in the file, passes" "vendored (vendor/ok|third_party/two)"
echo ISC > vendor/lib/LICENSE; echo MIT > third_party/LICENSE-one; echo MIT > static/x.LICENSE; commit -m notices; run "$r"
has "vendored: all with their notices pass" "dependencies: 0 FAIL, 0 accepted, 0 Cargo.lock"

# --- Metadata: files made of bytes, so the test needs no encoder. A PNG's IHDR and IEND only.
png() { printf '\211PNG\r\n\032\n\000\000\000\015IHDR\000\000\000\001\000\000\000\001\010\002\000\000\000\220wS\336\000\000\000\000IEND\256B`\202' > "$1"; }
# An ID3v2.3 tag: TIT2 and TENC, the text in UTF-16, so the raw bytes never hold it.
id3() { # id3 <file> <title letter pair...>: "z" "o" ... each a UTF-16LE letter
    f=$1; t=$2; n=$(printf %s "$t" | wc -c); len=$((n * 2 + 3)); tot=$((len + 10))
    { printf 'ID3\003\000\000\000\000\000'; printf "\\$(printf %03o "$tot")"; printf 'TIT2\000\000\000'; printf "\\$(printf %03o "$len")"; printf '\000\000\001\377\376'
      printf %s "$t" | sed 's/./&\n/g' | while IFS= read -r c; do [ -z "$c" ] || printf '%s\000' "$c"; done
      printf '\377\373\220\000'; printf '%0400d' 0; } > "$f"; }
mkdir media; png media/clean.png; id3 media/clean.mp3 "a plain title"; commit -m media; run "$r"
hasnt "metadata: clean files pass" "metadata"
png media/gps.png; exiftool -q -overwrite_original -EXIF:GPSLatitude=1.5 -EXIF:GPSLatitudeRef=N -EXIF:SerialNumber=X1 "-EXIF:Artist=A Person" -XMP:CreateDate='2026:01:02 10:00:00+02:00' media/gps.png
png media/word.png; exiftool -q -overwrite_original "-PNG:Comment=the zorblax secret" "-XMP:Software=ok 1.0" media/word.png
id3 media/word.mp3 "zorblax secret"; commit -m plants; run "$r"
B='[0-9a-f]{12}'
has "metadata: a position" "FAIL metadata metadata $B media/gps.png:GPSLatitude"
has "metadata: a serial number" "FAIL metadata metadata $B media/gps.png:SerialNumber"
has "metadata: a picture's artist" "FAIL metadata metadata $B media/gps.png:Artist"
has "metadata: a time-zone offset warns" "WARN metadata-offset metadata $B media/gps.png:CreateDate"
has "metadata: a private token in a picture" "FAIL token:1 metadata $B media/word.png:Comment"
is "metadata: the title is not in the raw bytes" "$(grep -c zorblax media/word.mp3 || true)" 0
has "metadata: a private token in a UTF-16 title" "FAIL token:1 metadata $B media/word.mp3:Title"
hasnt "metadata: the value is never printed" "zorblax|A Person"
git rm -q media/gps.png media/word.png; commit -m removed; run "$r"
has "metadata: a removed file stays in the history" "FAIL metadata metadata $B media/gps.png:GPSLatitude"
n=$(grep -c '^FAIL metadata metadata' "$dir/out"); printf 'aur\tnone\tno package\naccept\tmetadata\tmedia/gps.png\t%s\tfixture plants\n' "$n" > .release-check; commit -m ruled; run "$r"
hasnt "metadata: an accept row rules the file" "FAIL metadata"
# A cover inside a FLAC keeps its own EXIF: a STREAMINFO block, then a PICTURE block with the PNG.
png "$dir/cover.png"; exiftool -q -overwrite_original "-EXIF:OwnerName=A Person" "$dir/cover.png"
be() { printf "\\$(printf %03o $(($1 / 16777216)))\\$(printf %03o $(($1 / 65536 % 256)))\\$(printf %03o $(($1 / 256 % 256)))\\$(printf %03o $(($1 % 256)))"; }
s=$(wc -c < "$dir/cover.png")
{ printf 'fLaC\000\000\000\042'; printf '\020\000\020\000\000\000\000\000\000\000\013\270\000\360\000\000\000\000'; printf '%016d' 0
  printf '\206'; be $((s + 41)) | tail -c 3; be 3; be 9; printf 'image/png'; be 0; be 1; be 1; be 24; be 0; be "$s"; cat "$dir/cover.png"; } > media/a.flac
commit -m cover; run "$r"
has "metadata: the EXIF of a cover inside an audio file" "FAIL metadata metadata $B media/a.flac:OwnerName"
mkdir "$dir/nobin"; for c in sh git awk sed grep sort cut tr cat dirname basename mktemp mkdir rm uname head tail wc cmp cp ls python tar sha256sum env; do ln -s "$(command -v $c)" "$dir/nobin/$c"; done
set +e; env PATH="$dir/nobin" sh "$check" "$r" > "$dir/out" 2> "$dir/err"; set -e
has "metadata: no exiftool is a check that could not run" "FAIL metadata exiftool not found: a check that could not run.*"

# --- The AUR package.
p="$dir/aur"; mkdir "$p"
pkgbuild() { # pkgbuild <source> <sum> <pkgdesc> <comment>
    { printf '# Vibecoded: %s\n' "$4"
      printf 'pkgname=demo\npkgver=1.0\npkgrel=1\npkgdesc="%s"\narch=(any)\nurl="https://github.com/x/demo"\nlicense=(GPL-3.0-or-later)\nmakedepends=(git)\n' "$3"
      printf 'source=("%s"\n)\nsha256sums=(%s)\npackage() { true; }\n' "$1" "$2"; } > "$p/PKGBUILD"; runpkg "$p/PKGBUILD"; }
credit='pubname had it written by Claude Opus 5 and Claude Fable 5.1, following llm_slop_rules; it may hold hallucinated code.'
printf '# nothing ruled\n' > .release-check; commit -m norow; run "$r"
has "aur: no PKGBUILD and no row fails" "FAIL aur no PKGBUILD named.*"
# The fixture's literal $url and $pkgver are makepkg's to fill in.
# shellcheck disable=SC2016
pkgbuild 'git+$url.git#tag=v$pkgver' "'<by updpkgsums>'" 'A demo (vibecoded)' "$credit"
has "aur: before the tag, the sums only warn" "WARN aur the tag v<pkgver> does not exist yet:.*"
has "aur: a missing .SRCINFO warns" "WARN aur no .SRCINFO beside the PKGBUILD.*"
has "aur: and nothing fails" "aur: 0 FAIL"
git tag -a v1.0 -m one
# shellcheck disable=SC2016
pkgbuild 'git+$url.git#branch=main' "'<by updpkgsums>'" "$(printf '%081d' 0)" "$credit"
has "aur: a branch source fails" "FAIL aur a source follows a branch or a commit, not the tag"
has "aur: with the tag, a sum not filled in fails" "FAIL aur 1 sums are no sums yet.*"
has "aur: a description without (vibecoded) fails" "FAIL aur pkgdesc does not end in \"\(vibecoded\)\""
has "aur: a description over 80 characters fails" "FAIL aur pkgdesc is 81 characters, over 80"
# shellcheck disable=SC2016
pkgbuild '$url/releases/download/demo-bin.tar.gz' SKIP 'A demo (vibecoded)' 'by somebody, for the zorblax secret'
has "aur: an archive not of the tag fails" "FAIL aur a source is not from the tag v<pkgver>"
has "aur: SKIP fails" "FAIL aur 1 sums are SKIP"
has "aur: the credit is asked of its opening comment" "FAIL credit the PKGBUILD's opening comment: \"<public name> had it written by\" is missing.*"
has "aur: the file is scanned for private data" "FAIL token:1 aur PKGBUILD:1"
echo '# stale' > "$p/.SRCINFO"
# shellcheck disable=SC2016
pkgbuild 'git+$url.git#tag=v$pkgver' "'$(printf %064d 7)'" 'A demo (vibecoded)' "$credit"
has "aur: a sum that is not the tag's fails" "FAIL aur no sha256 sum is the tag's"
has "aur: a stale .SRCINFO fails" "FAIL aur .SRCINFO is not what makepkg --printsrcinfo prints"
echo 'exit 3' > "$p/PKGBUILD"; runpkg "$p/PKGBUILD"
has "aur: a PKGBUILD makepkg cannot read could not be checked" "FAIL aur makepkg cannot read the PKGBUILD:.*"
# The template in templates/, filled in, passes with the tag's own sum.
sum=$(git -c core.abbrev=no archive --format=tar v1.0 | sha256sum | cut -d' ' -f1)
sed -e 's/<public name>/pubname/g' -e 's/<models>/Claude Opus 5 and Claude Fable 5.1/' -e 's/<<public address>>/<1+x@users.noreply.github.com>/' -e 's/<project>/demo/' -e 's/<x.y.z>/1.0/' \
    -e 's/<What it does, at most 68 characters>/A demo/' -e 's|<GitHub URL>|https://github.com/x/demo|' -e 's/(<\.\.\.>)/()/' -e "s/'git' <\.\.\.>/'git'/" \
    -e "s/<written by updpkgsums>/$sum/" -e 's/<build command>\|<test command>/true/' -e 's/<install commands[^>]*>/true/' "$here/../../templates/PKGBUILD" > "$p/PKGBUILD"
is "aur: the template has no placeholder left" "$(grep -c '<[a-z]' "$p/PKGBUILD" || true)" 0
(cd "$p" && makepkg --printsrcinfo > .SRCINFO); runpkg "$p/PKGBUILD"
has "aur: the template passes" "aur: 0 FAIL"
hasnt "aur: with no warning either" "WARN aur"
is "nothing is left in TMPDIR" "$(ls -A "$TMPDIR" | wc -l)" 0
[ "$rc" -eq 0 ] && echo "test: PASS" || echo "test: FAIL"
exit "$rc"
