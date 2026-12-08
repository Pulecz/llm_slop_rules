# release.mk - public_release_standard targets. `include release.mk` from the project Makefile.
# Sets no default goal: the project's own `help` stays the default. PUBLIC_RELEASE_STANDARD is
# where that standard is checked out; set it before the include if it is not the sibling
# directory. GPL-3.0-or-later.
PUBLIC_RELEASE_STANDARD ?= ../public_release_standard
.PHONY: release-check
release-check: ## release precheck per public_release_standard; lists every failure, exit 1 on any
	@rc='$(PUBLIC_RELEASE_STANDARD)/scripts/release-check'; \
	if [ -x "$$rc" ]; then "$$rc"; else \
		echo "release-check: $$rc not found: not written yet (public_release_standard T-002), or PUBLIC_RELEASE_STANDARD is wrong" >&2; \
		exit 1; fi
