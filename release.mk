# release.mk - the release tools' targets. `include release.mk` from the project Makefile.
# Sets no default goal: the project's own `help` stays the default. PUBLIC_RELEASE_STANDARD is
# the directory that holds the tools' scripts/; set it before the include if it is not the one
# below. GPL-3.0-or-later.
# With a $(shell ...) in the Makefile the include goes above the first one: make 4.4 hands TAG to each, and works it out.
PUBLIC_RELEASE_FOUND := $(if $(filter undefined,$(origin PUBLIC_RELEASE_STANDARD)),../llm_slop_rules)
PUBLIC_RELEASE_STANDARD ?= ../llm_slop_rules/release
# A folder that nobody named, only found: its programs are started when it is a real folder of yours, and nobody else can write
# to it or in it, or put another in its place. `ours` is that of scripts/own-folder. A link has to be named.
PUBLIC_RELEASE_OURS = ours() ( set -f; CDPATH=; \
	u=$$(id -u); n=$$(id -un); k=$$(id -g); g=; s=; e=; w='^.....w....[+]'; \
	case $$(uname) in Linux) ;; Darwin) e=e; w='^ +[0-9]+: .* allow ' ;; *) w='^..........[+]' ;; esac; \
	[ -n "$$n" ] && [ "$$n" != "$$u" ] && [ "$$(id -gn)" = "$$n" ] && { getent group "$$k"; getent passwd; :; } 2>/dev/null | \
	awk -F: -v k="$$k" -v n="$$n" 'NF == 4 && $$3 == k && $$4 != "" && $$4 != n || \
	NF == 7 && $$4 == k && $$1 != n && $$3 { x = 1 } END { exit x }' && g="! -group $$k"; \
	free() { p=$$1; shift; { \
	find "$$p" "$$@" '(' ! -user 0 ! -user "$$u" -o $$s '(' -perm -0002 -o -perm -0020 $$g ')' ')' -print || echo "$$p"; \
	find "$$p" "$$@" $$s -exec ls -ld$$e {} + | awk -v w="$$w" '!/^ +[0-9]+: / { l = $$0 } \
	$$0 ~ w { for (i = 0; i < 8; i++) sub(/^[^ ]+ +/, "", l); print l; exit }'; \
	} 2>/dev/null | head -n 1; }; \
	[ "$$2" = build ] || [ -n "$$(find "$$1" -prune -type d -user "$$u" 2>/dev/null)" ] || exit 1; \
	a=$$(cd -P "$$1" 2>/dev/null && pwd -P) || exit 1; \
	if [ "$$2" = alone ]; then o=$$(free "$$a" -prune); \
	else o=$$(free "$$a" -path '*/.git/objects' -prune -o ! -type l); fi; \
	[ "$$2" = build ] || s='! -perm -1000'; \
	while [ -z "$$o" ]; do [ "$$a" != / ] || exit 0; a=$$(dirname "$$a"); o=$$(free "$$a" -prune); done; \
	printf %s "$$o" | LC_ALL=C tr -c ' -~' '?'; exit 1 \
	); \
	d='$(PUBLIC_RELEASE_FOUND)'; [ -z "$$d" ] || [ -e "$$d" ] || { \
	echo "$@: $$d not found; name the release/ of llm_slop_rules in PUBLIC_RELEASE_STANDARD" >&2; exit 1; }; \
	[ -z "$$d" ] || \
	o=$$(ours "$$d" '') || { \
	echo "$@: $$d is not used: $${o:+others can write to }$${o:-it is a link, or not yours};" \
		"shut it, chmod -R go-w $$d, or name its release/ in PUBLIC_RELEASE_STANDARD" >&2; exit 1; }
.PHONY: release-check release-files
release-check: ## what must not go out or is missing before a release; lists every failure, exit 1 on any
	@$(PUBLIC_RELEASE_OURS); rc='$(PUBLIC_RELEASE_STANDARD)/scripts/release-check'; \
	if [ -x "$$rc" ]; then "$$rc"; else \
		echo "release-check: $$rc not found: PUBLIC_RELEASE_STANDARD is wrong" >&2; \
		exit 1; fi
# The tag as it is typed: git takes a quote in one, and make runs a $(shell ...) in a value of its command line where
# it is used, and where it hands the variable on to a recipe, which the unexport ends.
ifneq ($(filter release-files,$(MAKECMDGOALS)),)
unexport TAG
endif
release-files: export PUBLIC_RELEASE_TAG = $(value TAG)
release-files: ## TAG=vX.Y.Z: the signed tag's source archive, SBOM and SHA256SUMS, into dist/
	@[ -n "$$PUBLIC_RELEASE_TAG" ] || { echo "release-files: name the tag, TAG=vX.Y.Z" >&2; exit 2; }
	@$(PUBLIC_RELEASE_OURS); '$(PUBLIC_RELEASE_STANDARD)/scripts/release-files' "$$PUBLIC_RELEASE_TAG" .
