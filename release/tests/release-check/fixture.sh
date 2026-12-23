#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# fixture.sh - a synthetic repo for scripts/release-check's tests, every string invented.
#
#   sh tests/release-check/fixture.sh <empty dir> <home directory the check will run under>
#
# Writes <dir>/source (the repo), <dir>/tokens and <dir>/labels.tsv
# and <dir>/plants (every planted string, one per line: none may reach the output).
set -eu
[ $# -eq 2 ] || { echo "usage: sh fixture.sh <empty dir> <home directory>" >&2; exit 2; }
dir=$1; check_home=$2; mkdir -p "$dir"
[ -z "$(ls -A "$dir")" ] || { echo "fixture: $dir is not empty" >&2; exit 2; }
dir=$(cd "$dir" && pwd)
export HOME="$dir/home" GIT_CONFIG_NOSYSTEM=1
unset XDG_CONFIG_HOME GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE 2>/dev/null || true
mkdir -p "$HOME"
tab=$(printf '\t')

# Line 3 is short (it must end a word too). The public identity is synthetic too.
printf 'zorblax secret\nQuentin Vexmoor\nkip\n' > "$dir/tokens"
cat > "$dir/labels.tsv" <<EOF
# name${tab}label${tab}flag
zorblax-player${tab}a music player${tab}
kitbag_${tab}kitbag_kit${tab}stamp
publicproj${tab}publicproj${tab}
zorblax-player_view${tab}zorblax-player_view${tab}
Zorblax-player-lens${tab}Zorblax-player-lens${tab}
zorblax-player_view_pro${tab}a viewer add-on${tab}
kip-reader${tab}kip-reader${tab}
my-zorblax-player${tab}my-zorblax-player${tab}
zed${tab}an editor${tab}ruled
zed-x${tab}zed-x${tab}
EOF
cat > "$dir/plants" <<EOF
zorblax secret
Quentin Vexmoor
zorblax-player
$check_home/notes
fixturebox
Fixture Owner
owner@fixturebox.test
/home/otheruser
someone@private.test
192.168.1.10
aa:bb:cc:dd:ee:ff
~/Music
parser over a weekend
loader too fast
built by me
EOF

r="$dir/source"
git init -q -b main "$r"; cd "$r"
git config user.name pubname; git config user.email 1234567+Pubhandle@users.noreply.github.com
g() { git -c commit.gpgsign=false -c tag.gpgsign=false -c core.autocrlf=false "$@"; }
who() { export GIT_AUTHOR_NAME="$1" GIT_AUTHOR_EMAIL="$2" GIT_COMMITTER_NAME="$1" GIT_COMMITTER_EMAIL="$2"; }
when() { export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"; }
commit() { g add -A; g commit -q -m "$1"; }

# The old identity, local offset: identity and offset fail once per value.
who 'Fixture Owner' owner@fixturebox.test; when '2026-01-01T10:00:00+0200'
printf 'GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007\n' > LICENSE
printf '# CLAUDE.md\n' > CLAUDE.md; printf '# DESIGN\n' > DESIGN.md; printf '# JOURNAL\n' > JOURNAL.md
mkdir -p docs/journal; printf '# 0000\n' > docs/journal/0000-start.md
printf 'the zorblax secret plan\nbuilt on fixturebox\n' > a.md
printf 'notes in %s/notes\n' "$check_home" > notes.md
commit 'start'
# A line removed later stays in the history.
printf 'notes moved\n' > notes.md
commit 'move the notes; thanks Quentin Vexmoor'

who pubname 1234567+Pubhandle@users.noreply.github.com; when '2026-01-02T10:00:00+0000'
printf 'mail someone@private.test, not a@example.com or x@users.noreply.github.com\n' > b.md
printf 'see /home/otheruser/x, not /home/user/x\nkeep ~/Music here\n' > c.md
printf 'lan 192.168.1.10, not 8.8.8.8\nmac aa:bb:cc:dd:ee:ff\n' > d.md
printf 'Standard: kitbag_ 1.2.0\na kitbag_ or other repo, publicproj too\n' > e.md
mkdir -p docs plants; printf 'player notes from fixturebox\n' > docs/zorblax-player.md
printf 'xfixturebox, a kipper, skip it\n' > nearmiss.md
# Names kept as they are that begin with a relabelled one (1, 2), a longer relabelled one (3), the
# relabelled one beside a kept one (4), a token inside a kept name (5), the relabelled one running on
# (6), a relabelled one at a kept one's end (7), the same where the kept one starts no word (8), a
# short kept one (9), and running on, which a short one may not (10).
printf '%s\n' 'zorblax-player_view, public' 'Zorblax-Player-Lens, public, zorblax-player_view_test.py too' \
    'zorblax-player_view_pro' 'zorblax-player_view beside zorblax-player' 'a kip-reader' 'zorblax-players' \
    'my-zorblax-player' 'xmy-zorblax-player' 'zed-x' 'zed-xy' > kept.md
printf 'planted: fake@plant.test and 10.0.0.1\n' > plants/fixture.txt
printf '\211PNG\r\n\032\n\000\000\001' > logo.png
# Binary means a NUL byte, under every awk: a real \001 byte is text and its lines are
# read; a NUL past git's 8000-byte look is binary.
printf 'a control \001 byte\nthe zorblax secret again\n' > soh.md
# Mail: an escape's letter before @ is no address (line 1), a real one after it is
# (line 2); RFC 2606's .invalid and .example are skipped (3, 4), .test stays a hit (5).
printf '%s\n' 's = "x = 1\n@app.route('"'"'/a'"'"')\n"' 't = "a\nreal@host.zz"' 'u = "real@example.invalid"' \
    'v = "doc@mail.example"' 'w = "lab@nas.test"' > esc.py
{ printf '%09000d' 0; printf '\000 the zorblax secret\n'; } > late.bin
commit 'more files'
# Wording: claims at w.md:1, 6 (wrapped onto 7), 10, w.sh:2 and plants/wording.md:1; a
# claim on the commit message's line 3; quotations, a blockquote, a fence and near misses pass;
# the stray inch mark on line 9 must not pair with line 10's quote (a list item starts afresh).
printf '%s\n' 'I wrote this parser over a weekend.' '' \
    "The owner's rule, quoted: \"I wrote\" is never written; 'I built it' neither; \`my code\` neither." \
    '> I designed this protocol, wrote the original author.' '' 'and then I' 'wrote the rest.' '' \
    'We built the tests on a 5" screen; my project is small; the AI wrote docs.' \
    '- Patches to my own code are welcome, "really".' \
    '```' 'I made this in a fence' '' 'I made this too' '```' > w.md
printf '%s\n' '#!/bin/sh' '# I implemented this hack' 'echo "I wrote this"' > w.sh
printf 'This was built by me.\n' > plants/wording.md
g add -A; g commit -q -m 'docs: drop "I wrote" from the README' -m 'i coded the loader too fast'
g checkout -q -b zorblax-player-dev; printf 'dev\n' > dev.txt; commit 'dev'; g checkout -q main
who 'Fixture Owner' owner@fixturebox.test; when '2026-01-03T10:00:00+0200'
g tag -a v1 -m 'release for zorblax-player'
echo "fixture: $(git rev-list --all --count) commits in $r"
