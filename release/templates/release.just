# release.just - the release tools' recipes. Add `import 'release.just'` to the project justfile;
# the project's own default recipe (`help`) stays. PUBLIC_RELEASE_STANDARD is the directory that
# holds the tools' scripts/; set it if it is not the one below. GPL-3.0-or-later.

PUBLIC_RELEASE_STANDARD := env("PUBLIC_RELEASE_STANDARD", "../llm_slop_rules/release")
PUBLIC_RELEASE_NAMED := env("PUBLIC_RELEASE_STANDARD", "")

# A folder that nobody named, only found: its programs are started when it is a real folder of yours, and nobody else can write
# to it or in it, or put another in its place. `ours` is that of scripts/own-folder. A link has to be named.
[private]
release-standard-is-yours:
    #!/bin/sh
    [ -z {{quote(PUBLIC_RELEASE_NAMED)}} ] || exit 0
    [ {{quote(PUBLIC_RELEASE_STANDARD)}} = ../llm_slop_rules/release ] || exit 0
    [ -e ../llm_slop_rules ] || { echo "release: ../llm_slop_rules not found; name the release/ of llm_slop_rules in" \
        "PUBLIC_RELEASE_STANDARD" >&2; exit 1; }
    ours() ( set -f; CDPATH=;
    u=$(id -u); n=$(id -un); k=$(id -g); g=; s=; e=; w='^.....w....[+]';
    case $(uname) in Linux) ;; Darwin) e=e; w='^ +[0-9]+: .* allow ' ;; *) w='^..........[+]' ;; esac;
    [ -n "$n" ] && [ "$n" != "$u" ] && [ "$(id -gn)" = "$n" ] && { getent group "$k"; getent passwd; :; } 2>/dev/null |
    awk -F: -v k="$k" -v n="$n" 'NF == 4 && $3 == k && $4 != "" && $4 != n ||
    NF == 7 && $4 == k && $1 != n && $3 { x = 1 } END { exit x }' && g="! -group $k";
    free() { p=$1; shift; {
    find "$p" "$@" '(' ! -user 0 ! -user "$u" -o $s '(' -perm -0002 -o -perm -0020 $g ')' ')' -print || echo "$p";
    find "$p" "$@" $s -exec ls -ld$e {} + | awk -v w="$w" '!/^ +[0-9]+: / { l = $0 }
    $0 ~ w { for (i = 0; i < 8; i++) sub(/^[^ ]+ +/, "", l); print l; exit }';
    } 2>/dev/null | head -n 1; };
    [ "$2" = build ] || [ -n "$(find "$1" -prune -type d -user "$u" 2>/dev/null)" ] || exit 1;
    a=$(cd -P "$1" 2>/dev/null && pwd -P) || exit 1;
    if [ "$2" = alone ]; then o=$(free "$a" -prune);
    else o=$(free "$a" -path '*/.git/objects' -prune -o ! -type l); fi;
    [ "$2" = build ] || s='! -perm -1000';
    while [ -z "$o" ]; do [ "$a" != / ] || exit 0; a=$(dirname "$a"); o=$(free "$a" -prune); done;
    printf %s "$o" | LC_ALL=C tr -c ' -~' '?'; exit 1
    )
    o=$(ours ../llm_slop_rules '') && exit 0
    echo "release: ../llm_slop_rules is not used: ${o:+others can write to }${o:-it is a link, or not yours};" \
        "shut it, chmod -R go-w ../llm_slop_rules, or name its release/ in PUBLIC_RELEASE_STANDARD" >&2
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
