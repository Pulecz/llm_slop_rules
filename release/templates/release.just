# release.just - the release tools' recipes. Add `import 'release.just'` to the project justfile;
# the project's own default recipe (`help`) stays. PUBLIC_RELEASE_STANDARD is the directory that
# holds the tools' scripts/; set it if it is not the one below. GPL-3.0-or-later.

PUBLIC_RELEASE_STANDARD := env("PUBLIC_RELEASE_STANDARD", "../llm_slop_rules/release")

# what must not go out or is missing before a release; lists every failure, exit 1 on any
release-check:
    #!/bin/sh
    rc={{quote(PUBLIC_RELEASE_STANDARD)}}/scripts/release-check
    if [ -x "$rc" ]; then exec "$rc"; fi
    echo "release-check: $rc not found: PUBLIC_RELEASE_STANDARD is wrong" >&2
    exit 1

# the signed tag's source archive, SBOM and SHA256SUMS, into dist/
release-files tag:
    {{quote(PUBLIC_RELEASE_STANDARD)}}/scripts/release-files {{quote(tag)}} .
