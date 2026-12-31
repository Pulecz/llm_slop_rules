#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# test.sh - scripts/release-files on a throwaway repo, with a throwaway SSH key.
#
#   sh tests/release-files/test.sh
#
# Prints one line per assertion, `ok` or `FAIL`; exit 1 on any FAIL. Runs the real syft.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tool="$here/../../scripts/release-files"
dir=$(mktemp -d); trap 'rm -rf -- "$dir"' EXIT INT TERM
export LC_ALL=C GIT_CONFIG_NOSYSTEM=1 HOME="$dir/home" TMPDIR="$dir/tmp"; mkdir -p "$HOME" "$TMPDIR"
unset XDG_CONFIG_HOME XDG_CACHE_HOME 2>/dev/null || true
git config --global user.name fixture; git config --global user.email fixture@example.com
git config --global init.defaultBranch main
rc=0
say() { if [ "$1" = ok ]; then echo "ok    $2"; else echo "FAIL  $2"; rc=1; fi; }
is() { if [ "$2" = "$3" ]; then say ok "$1"; else say fail "$1: expected '$3', got '$2'"; fi; }
run() { set +e; sh "$tool" "$@" > "$dir/out" 2> "$dir/err"; st=$?; set -e; }

r=$dir/demo; git init -q "$r"
printf '[[package]]\nname = "itoa"\nversion = "1.0.11"\nsource = "registry+https://github.com/rust-lang/crates.io-index"\n' > "$r/Cargo.lock"
printf 'hello\n' > "$r/README.md"
git -C "$r" add -A; git -C "$r" commit -q -m start
ssh-keygen -q -t ed25519 -N '' -C fixture -f "$dir/key"
git -C "$r" tag light
git -C "$r" tag -a v0.9.0 -m unsigned
git -C "$r" -c gpg.format=ssh -c user.signingkey="$dir/key" tag -s v1.0.0 -m signed
git config --global user.signingKey "$dir/key"
{ echo text; git -C "$r" cat-file tag v1.0.0 | sed -n '/^-----BEGIN/,$p'; } > "$dir/forged"
git -C "$r" tag -a --cleanup=verbatim -F "$dir/forged" v0.9.1
printf 'not committed\n' >> "$r/README.md"; printf 'stray\n' > "$r/stray.txt"

run light "$r"; is "a lightweight tag is refused" "$st $(cat "$dir/err")" "1 release-files: light is not an annotated tag"
run v0.9.0 "$r"; is "an unsigned tag is refused" "$st $(cat "$dir/err")" "1 release-files: v0.9.0 is not signed with an SSH key"
run v0.9.1 "$r"; is "a tag whose text only looks signed is refused" "$st $(cut -d: -f1,2 "$dir/err")" "1 release-files: the signature of v0.9.1 does not hold"
ssh-keygen -q -t ed25519 -N '' -C other -f "$dir/other"
git -C "$r" config user.signingKey "$dir/other"; run v1.0.0 "$r"; is "a tag somebody else signed is refused" "$st" 1
git -C "$r" config --unset user.signingKey; git config --global --unset user.signingKey; run v1.0.0 "$r"
is "with no key to check it against it is refused" "$st $(cut -d: -f1,2 "$dir/err")" "1 release-files: the signature of v1.0.0 cannot be checked"
sed 's/^/fixture@example.com /' "$dir/key.pub" > "$dir/signers"; git config --global gpg.ssh.allowedSignersFile "$dir/signers"
is "a refusal writes nothing" "$(ls "$r/dist" 2>/dev/null | wc -l)" 0
git -C "$r" tag v2.0.0 v1.0.0; run v2.0.0 "$r"
is "a signed tag under a new name is refused" "$st $(cat "$dir/err")" \
    "1 release-files: v2.0.0 is another tag under a new name: the signed one is called v1.0.0"
# A stand-in for a PGP keyring in which some key made the signature: only SSH is asked.
printf '#!/bin/sh\n: > "%s"\nprintf "\\n[GNUPG:] GOODSIG 0123456789ABCDEF x\\n"\n' "$dir/asked" > "$dir/gpg"; chmod +x "$dir/gpg"
for key in gpg.program gpg.openpgp.program gpg.x509.program; do git -C "$r" config "$key" "$dir/gpg"; done
for kind in 'PGP SIGNATURE' 'PGP MESSAGE' 'SIGNED MESSAGE'; do
    printf 'text\n-----BEGIN SSH SIGNATURE-----\n-----BEGIN %s-----\nx\n-----END %s-----\n' "$kind" "$kind" > "$dir/other-kind"
    git -C "$r" tag -f -a --cleanup=verbatim -F "$dir/other-kind" v0.9.2 > /dev/null; run v0.9.2 "$r"
    is "a $kind beside the words of an SSH one is refused" "$st $(cut -d: -f1,2 "$dir/err")" \
        "1 release-files: the signature of v0.9.2 does not hold"
    is "  and no other program is asked" "$(ls "$dir/asked" 2>/dev/null)" ""
done
git init -q "$dir/hook"; set +e; GIT_DIR="$dir/hook/.git" sh "$tool" light "$r" > "$dir/out" 2> "$dir/err"; set -e
is "the repo asked for is read, whatever a hook hands down" "$(cat "$dir/err")" "release-files: light is not an annotated tag"
run v1.0.0 "$r"; is "a signed tag passes" "$st" 0
o=$r/dist/release-v1.0.0
is "the three files" "$(ls "$o" | tr '\n' ' ')" "SHA256SUMS demo-1.0.0.spdx.json demo-1.0.0.tar.gz "
is "the sums hold" "$(cd "$o" && sha256sum -c SHA256SUMS 2>&1 | grep -c ': OK$')" 2
is "the archive holds the tag's files, not the working tree's" "$(tar -tzf "$o/demo-1.0.0.tar.gz" | grep -v '/$' | sort | tr '\n' ' ')" "demo-1.0.0/Cargo.lock demo-1.0.0/README.md "
is "and the tag's text" "$(tar -xzOf "$o/demo-1.0.0.tar.gz" demo-1.0.0/README.md)" hello
is "the SBOM names the locked dependency" "$(grep -c '"name": *"itoa"' "$o/demo-1.0.0.spdx.json" || true)" 1
is "the SBOM holds no path of this machine" "$(grep -c -F "$dir" "$o/demo-1.0.0.spdx.json" || true)" 0
# The templates hand a tag over as one word: git takes one with a quote in it.
for t in 'v1;touch${IFS}ran' "v1'\$(touch\${IFS}ran)'"; do
    git -C "$r" tag "$t"; p="$dir/p"; mkdir -p "$p/std/scripts"; printf '#!/bin/sh\nprintf "%%s\\n" "$1"\n' > "$p/std/scripts/release-files"
    chmod +x "$p/std/scripts/release-files"; printf 'include release.mk\n' > "$p/Makefile"; printf "import 'release.just'\n" > "$p/justfile"
    cp "$here/../../templates/release.mk" "$here/../../templates/release.just" "$p/"
    is "release.mk: a tag with a quote is one word" "$(cd "$p" && make -s release-files PUBLIC_RELEASE_STANDARD=std TAG="$t")" "$t"
    is "release.just: too" "$(cd "$p" && PUBLIC_RELEASE_STANDARD=std just release-files "$t" 2> /dev/null)" "$t"
done
make -s -C "$p" release-files PUBLIC_RELEASE_STANDARD=std TAG='$(shell touch ran)' > "$dir/out"
is "release.mk: a tag make could work out is not worked out" "$(cat "$dir/out")" '$(shell touch ran)'
is "  and nothing ran" "$(ls "$p" | tr '\n' ' ')" "Makefile justfile release.just release.mk std "
# The kit that nobody named, only found beside the project: a real folder of the user's, no link, not open to everybody.
q=$dir/beside; mkdir -p "$q/llm_slop_rules/release/scripts"; cp -R "$p" "$q/project"
cp "$p/std/scripts/release-files" "$q/llm_slop_rules/release/scripts/"
cp "$p/std/scripts/release-files" "$q/llm_slop_rules/release/scripts/release-check"
by() { # by <make|just>: what the two targets say, on one line
    set +e
    if [ "$1" = make ]; then env -u MAKEFLAGS -u MFLAGS make -s -C "$q/project" release-files release-check TAG=v9 PUBLIC_RELEASE_PKGBUILD=x
    else (cd "$q/project" && just release-files v9 && just release-check); fi 2>&1 | grep -v -e '^error:' -e 'scripts/release-files' | tr '\n' ' '; set -e
}
not_used='llm_slop_rules is not used: [io]'
for how in make just; do
    has_run=$(by "$how"); case $has_run in 'v9 '*) say_ok=v9 ;; *) say_ok=$has_run ;; esac
    is "release.$how: the kit beside the project is used" "$say_ok" v9
    chmod 777 "$q/llm_slop_rules"
    is "  not one that everybody can write to" "$(by "$how" | grep -c "$not_used")" 1
    chmod 755 "$q/llm_slop_rules"; chmod 777 "$q"
    is "  nor one that everybody can swap for another" "$(by "$how" | grep -c "$not_used")" 1
    chmod 755 "$q"; chmod 777 "$q/llm_slop_rules/release/scripts"
    is "  nor one with an open folder in it, which is named" "$(by "$how" | grep -c 'write to .*/release/scripts; shut it')" 1
    chmod 755 "$q/llm_slop_rules/release/scripts"
    chmod 1777 "$q"; is "  a sticky folder above is fine" "$(by "$how" | cut -c1-2)" v9; chmod 755 "$q"
    mv "$q/llm_slop_rules" "$q/real"; ln -s real "$q/llm_slop_rules"
    is "  nor a link" "$(by "$how" | grep -c "$not_used")" 1
    is "  and nothing of it ran" "$(by "$how" | grep -c v9)" 0
    is "  a link that was named is" "$(export PUBLIC_RELEASE_STANDARD=../llm_slop_rules/release; by "$how" | cut -c1-2)" v9
    unlink "$q/llm_slop_rules"; ln -s nowhere "$q/llm_slop_rules"
    is "  one that is not there, or a link to nothing, is not found" "$(by "$how" | grep -c 'llm_slop_rules not found; name')" 1
    is "  and no program is started by its path" "$(by "$how" | grep -c 'scripts/release-check not found')" 0
    unlink "$q/llm_slop_rules"; mv "$q/real" "$q/llm_slop_rules"
done
# Entered over a link, the project has the kit beside itself and not beside the link, and that one's folder above is asked.
mkdir -p "$q/shut/llm_slop_rules" "$q/open"
mv "$q/project" "$q/llm_slop_rules" "$q/open/"; ln -s ../open/project "$q/shut/door"
over() { ( cd "$q/shut/door" && if [ "$1" = make ]
    then env -u MAKEFLAGS -u MFLAGS make -s release-files TAG=v9; else just release-files v9; fi ) 2>&1 |
    grep -v -e '^error:' -e 'scripts/release-files' | tr '\n' ' ' || :; }
for how in make just; do
    is "release.$how: a project entered over a link has its kit" "$(over "$how" | cut -c1-2)" v9
    chmod 777 "$q/open"
    is "  and the folder that holds the kit is asked, not that of the link" "$(over "$how" | grep -c "$not_used")" 1
    chmod 755 "$q/open"
done
run v1.0.0 "$r"; is "an existing output is never overwritten" "$st" 1
is "nothing is left in TMPDIR" "$(ls -A "$TMPDIR" | wc -l)" 0
[ "$rc" -eq 0 ] && echo "test: PASS" || echo "test: FAIL"
exit "$rc"
