# release.just - the release tools' recipes. Add `import 'release.just'` to the project justfile;
# the project's own default recipe (`help`) stays. PUBLIC_RELEASE_STANDARD is the directory that
# holds the tools' scripts/; set it if it is not the one below. GPL-3.0-or-later.

PUBLIC_RELEASE_STANDARD := env("PUBLIC_RELEASE_STANDARD", "../llm_slop_rules/release")
PUBLIC_RELEASE_NAMED := env("PUBLIC_RELEASE_STANDARD", "")

# A folder that nobody named, only found: its programs are started when it is a real folder of yours that not everybody can
# write to. A link has to be named.
[private]
release-standard-is-yours:
    #!/bin/sh
    [ -z {{quote(PUBLIC_RELEASE_NAMED)}} ] || exit 0
    [ {{quote(PUBLIC_RELEASE_STANDARD)}} = ../llm_slop_rules/release ] || exit 0
    [ -e ../llm_slop_rules ] || { echo "release: ../llm_slop_rules not found; name the release/ of llm_slop_rules in" \
        "PUBLIC_RELEASE_STANDARD" >&2; exit 1; }
    [ -z "$(find ../llm_slop_rules -prune -type d -user "$(id -u)" ! -perm -0002 2>/dev/null)" ] || exit 0
    echo "release: ../llm_slop_rules is not used: it is a link, not yours, or open for everybody to write to;" \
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
