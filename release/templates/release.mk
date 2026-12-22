# release.mk - the release tools' targets. `include release.mk` from the project Makefile.
# Sets no default goal: the project's own `help` stays the default. PUBLIC_RELEASE_STANDARD is
# the directory that holds the tools' scripts/; set it before the include if it is not the one
# below. GPL-3.0-or-later.
PUBLIC_RELEASE_STANDARD ?= ../llm_slop_rules/release
.PHONY: release-check release-files
release-check: ## what must not go out or is missing before a release; lists every failure, exit 1 on any
	@rc='$(PUBLIC_RELEASE_STANDARD)/scripts/release-check'; \
	if [ -x "$$rc" ]; then "$$rc"; else \
		echo "release-check: $$rc not found: PUBLIC_RELEASE_STANDARD is wrong" >&2; \
		exit 1; fi
release-files: ## TAG=vX.Y.Z: the signed tag's source archive, SBOM and SHA256SUMS, into dist/
	@[ -n '$(TAG)' ] || { echo "release-files: name the tag, TAG=vX.Y.Z" >&2; exit 2; }
	@'$(PUBLIC_RELEASE_STANDARD)/scripts/release-files' '$(TAG)' .
