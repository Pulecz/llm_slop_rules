#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# fixture.sh - a synthetic repo for scripts/scrub-history's tests, every string invented.
#
#   sh tests/scrub-history/fixture.sh <empty dir> <home directory the scrub will run under>
#
# Writes <dir>/source (the repo), <dir>/labels.tsv, <dir>/owners (the owner's
# addresses), <dir>/foreign (another repo's commit map), <dir>/drops (a drop list) and
# <dir>/facts (`key value` lines the test asserts on).
set -eu
[ $# -eq 2 ] || { echo "usage: sh fixture.sh <empty dir> <home directory>" >&2; exit 2; }
dir=$1; scrub_home=$2; mkdir -p "$dir"
[ -z "$(ls -A "$dir")" ] || { echo "fixture: $dir is not empty" >&2; exit 2; }
dir=$(cd "$dir" && pwd)
export HOME="$dir/home" GIT_CONFIG_NOSYSTEM=1
unset XDG_CONFIG_HOME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE 2>/dev/null || true
mkdir -p "$HOME"

tab=$(printf '\t')
# Rows: a long name and its prefix, a short name, a name kept as is, a contributor's name, a home
# path, a short name inside its own label, a kit flagged `stamp`, two kept names that begin with a
# relabelled one, and a relabelled name that begins with a kept one.
cat > "$dir/labels.tsv" <<EOF
# name${tab}label${tab}flag
zorblax-player${tab}a music player${tab}
zorblax${tab}a photo tool${tab}ruled
kip${tab}a kit${tab}ruled
publicproj${tab}publicproj${tab}
Quentin Vexmoor${tab}a contributor${tab}
/home/fixtureuser${tab}~${tab}
tune${tab}a tune finder${tab}ruled
kitbag_${tab}kitbag_kit${tab}stamp
zorblax_view${tab}zorblax_view${tab}
zorblax-lens${tab}zorblax-lens${tab}
zorblax_view_pro${tab}a viewer add-on${tab}
EOF
printf '%s\n' owner@fixturebox.test OLDNICK@fixturebox.test 1234567+Pubhandle@users.noreply.github.com > "$dir/owners"
foreign_old=1111111111111111111111111111111111111111
foreign_new=2222222222222222222222222222222222222222
echo "$foreign_old $foreign_new" > "$dir/foreign"
: > "$dir/facts"
fact() { echo "$*" >> "$dir/facts"; }
# Third-party material to drop: a directory, a file, a line replaced (a name in the
# replacement, so the name rewrite runs after it), a line removed, a CRLF line.
cat > "$dir/drops" <<EOF
# drop list
path${tab}third/leaked/
path${tab}derived.gd
line${tab}gravity.json${tab}  "note": "zorblax source 80000/30000",${tab}  "note": "tuned by hand for zorblax",
line${tab}turn.json${tab}  "_from": "4/(2*pi) in the leak",
line${tab}crlf-note.txt${tab}leaked line${tab}clean line
EOF

r="$dir/source"
git init -q -b main "$r"; cd "$r"
git config user.name pubname; git config user.email 1234567+Pubhandle@users.noreply.github.com    # the public identity
g() { git -c commit.gpgsign=false -c tag.gpgsign=false -c core.autocrlf=false "$@"; }
who() { export GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" GIT_COMMITTER_NAME="$1" GIT_COMMITTER_EMAIL="$2"; }
when() { export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"; }
commit() { g add -A; g commit -q -m "$1"; g rev-parse HEAD; }
short() { echo "$1" | cut -c1-"$2"; }

who 'Fixture Owner' owner@fixturebox.test; when '2026-01-01T10:00:00+0200'
printf 'fixture for publicproj\n' > README.md
printf 'a kipper and a skip, kipling, tunes\n' > nearmiss.md
printf '\211PNG\r\n\032\n\000\000\001zorblax' > logo.png
printf 'line one\r\nline two\r\n' > crlf.txt
mkdir -p third/leaked; printf 'analysis of the leaked source\n' > third/leaked/analysis.md
printf 'func f():\n\treturn 80000\n' > derived.gd
c_root=$(commit 'init')
fact readme_blob "$(git rev-parse HEAD:README.md)"
fact nearmiss_blob "$(git rev-parse HEAD:nearmiss.md)"
fact logo_blob "$(git rev-parse HEAD:logo.png)"
fact crlf_blob "$(git rev-parse HEAD:crlf.txt)"

printf 'the zorblax-player and zorblax, kip time, tune in\npath /home/fixtureuser/music\n' > notes.md
mkdir -p docs; printf 'zorblax notes\n' > docs/zorblax-notes.md
printf 'Zorblax opens, ZORBLAX shouts.\nKIP, Kip-1 and skip, Tune in, Publicproj\n' > Zorblax-Player.md
printf 'zorblax' > nonl.txt
ln -s docs/zorblax-notes.md link
printf '\treturn 30000\n' >> derived.gd
printf '{\n  "g": 9.8,\n  "note": "zorblax source 80000/30000",\n  "x": 1\n}\n' > gravity.json
printf '{\n  "bleed": 0.6,\n  "_from": "4/(2*pi) in the leak",\n  "y": 2\n}\n' > turn.json
printf 'keep\r\nleaked line\r\nkeep\r\n' > crlf-note.txt
c_x=$(commit 'notes for zorblax')
fact cited "$c_x"

who oldnick OLDNICK@fixturebox.test; when '2026-01-02T10:00:00+0100'
printf '# journal\nfixed in %s\nsee %s and %s\nupstream at %s\nnot a hash: deadbeefcafe\n%s opens this line\n' \
    "$c_x" "$(short "$c_x" 7)" "$(short "$c_x" 10)" "$(short "$foreign_old" 7)" "$(short "$c_x" 7)" > journal.md
printf 'Standard: kitbag_ 1.2.0\nStandard: kitbag_ v2\na kitbag_ or other repo skips this\n' > stamp.md
printf 'built in %s/src, not in %sz/src\n' "$scrub_home" "$scrub_home" > build.md
printf 'more of the analysis\n' >> third/leaked/analysis.md
printf 'zorblax_view and zorblax-lens, zorblax, zorblax_view_pro\nzorblax_view_test.py, xzorblax_view\n' > zorblax_view-notes.md
c_j=$(commit "journal; follow-up to $(short "$c_x" 7)

$(short "$c_x" 7) opens this body line.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>")
# Two lines of messages to drop: one replaced (a name in both, its commit cited later), one removed.
{ printf 'message\t%s\tnotes for zorblax\tfirst notes for zorblax\n' "$(short "$c_x" 12)"
  printf 'message\t%s\t%s opens this body line.\n' "$c_j" "$(short "$c_x" 7)"; } >> "$dir/drops"

# An outside contributor, kept as is, offset included.
who 'Ada Contributor' ada@example.org; when '2026-01-03T10:00:00-0500'
printf 'contribution\n' > contrib.md
c_ada=$(commit 'contribution by hand')
fact contributor "$c_ada"

# A child dated before its parent: date order is not parent order.
who 'Fixture Owner' owner@fixturebox.test; when '2025-12-01T10:00:00+0200'
printf 'older clock, mentions Quentin Vexmoor\n' > clock.md
commit 'older clock' >/dev/null

# A merge whose resolution adds a file; a branch never merged; names in ref names.
when '2026-01-04T10:00:00+0200'
g checkout -q -b feat
printf 'feature\n' > f.txt; commit 'feature' >/dev/null
g checkout -q main
printf 'main\n' > g.txt; commit 'main side' >/dev/null
g merge -q --no-ff --no-commit feat 2>/dev/null
printf 'resolved for zorblax\n' > merge.txt
commit 'merge feat' >/dev/null
g checkout -q -b zorblax-player-dev
printf 'dev\n' > dev.txt; commit 'dev work' >/dev/null
printf '\treturn 1\n' >> derived.gd; commit 'only the derived file

notes for zorblax' >/dev/null
g checkout -q main
g branch -D feat >/dev/null

# Tags: annotated by the owner with a name in its name and message, and lightweight.
g tag -a zorblax-1.0 -m 'release of zorblax'
g tag light-1
echo "fixture: $(git rev-list --all --count) commits in $r"
