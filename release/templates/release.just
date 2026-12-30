# release.just - the release tools' recipes. Add `import 'release.just'` to the project justfile;
# the project's own default recipe (`help`) stays. PUBLIC_RELEASE_STANDARD is the directory that
# holds the tools' scripts/; set it if it is not the one below. GPL-3.0-or-later.

PUBLIC_RELEASE_STANDARD := env("PUBLIC_RELEASE_STANDARD", "../llm_slop_rules/release")
PUBLIC_RELEASE_NAMED := env("PUBLIC_RELEASE_STANDARD", "")

# A folder that nobody named, only found: its programs are started when it is a real folder of yours, and nobody else can write
# to it or put another in its place. `ours` is that of scripts/own-folder. A link has to be named.
[private]
release-standard-is-yours:
    #!/bin/sh
    [ -z {{quote(PUBLIC_RELEASE_NAMED)}} ] || exit 0
    [ {{quote(PUBLIC_RELEASE_STANDARD)}} = ../llm_slop_rules/release ] || exit 0
    [ -e ../llm_slop_rules ] || { echo "release: ../llm_slop_rules not found; name the release/ of llm_slop_rules in" \
        "PUBLIC_RELEASE_STANDARD" >&2; exit 1; }
    ours() (
    u=$(id -u); g=; [ "$(id -gn)" != "$(id -un)" ] || g="-o -group $(id -g)";
    s="! -perm -0002 ( ! -perm -0020 $g )";
    [ -n "$(find "$1" -prune -type d -user "$u" $s 2>/dev/null)" ] && a=$(cd -P "$1/.." && pwd -P) || exit 1;
    while [ -n "$(find "$a" -prune '(' -user 0 -o -user "$u" ')' '(' -perm -1000 -o $s ')' 2>/dev/null)" ]; do
    [ "$a" != / ] || exit 0; a=$(dirname "$a"); done; exit 1
    )
    ours ../llm_slop_rules && exit 0
    echo "release: ../llm_slop_rules is not used: it is a link, not yours, or others can write to it or to a folder above it;" \
        "name its release/ in PUBLIC_RELEASE_STANDARD" >&2
    exit 1

# what must not go out or is missing before a release; lists every failure, exit 1 on any
release-check: release-standard-is-yours
    #!/bin/sh
    rc={{quote(PUBLIC_RELEASE_STANDARD)}}/scripts/release-check
    if [ -x "$rc" ]; then exec "$rc"; fi
    echo "release-check: $rc not found: PUBLIC_RELEASE_STANDARD is wrong" >&2
    exit 1

# the signed tag's source archive, SBOM and SHA256SUMS, into dist/
release-files tag: release-standard-is-yours
    {{quote(PUBLIC_RELEASE_STANDARD)}}/scripts/release-files {{quote(tag)}} .
