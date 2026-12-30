# The release folder's own targets. Bare `make` prints help.
.DEFAULT_GOAL := help
.PHONY: help
help: ## list targets (default; builds nothing)
	@grep -hE '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | \
		awk '{ printf "  %-14s %s\n", substr($$0, 1, index($$0, ":") - 1), substr($$0, index($$0, " ## ") + 4) }'

# The parts share nothing (each its own mktemp dir), so they run at the same time. They are not .PHONY:
# a name in TESTS without a recipe would then pass, having run nothing.
TESTS := test-scrub test-files test-check test-credit test-strangers test-unit
.PHONY: test
test: ## run the tools' tests, on made-up repos, all parts at the same time
	@sh scripts/release-check --names Makefile > /dev/null || [ $$? -eq 1 ] # built once, before two tests need it
	@$(MAKE) --no-print-directory -j$(words $(TESTS)) --output-sync=target $(TESTS)
test-scrub:
	sh tests/scrub-history/test.sh
test-files:
	sh tests/release-files/test.sh
test-check:
	sh tests/release-check/test.sh
test-credit:
	sh tests/release-check/credit.sh
test-strangers:
	sh tests/release-check/strangers.sh
test-unit:
	@open=$$(sh scripts/own-folder --build release-check) || { \
		echo "test-unit: not built: others can write to $$open, and cargo obeys a settings file there" >&2; exit 1; }
	cargo test --quiet --locked --manifest-path release-check/Cargo.toml --target-dir release-check/target
