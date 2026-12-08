# Written by `make adopt` of llm_slop_rules. Bare `make` prints help.
.DEFAULT_GOAL := help
# The standard's settings (prose width, a fork's skip list, ...) live in standard.toml.
include standard.mk

.PHONY: help
help: ## list targets (default; builds nothing)
	@grep -hE '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | \
		awk '{ printf "  %-10s %s\n", substr($$0, 1, index($$0, ":") - 1), substr($$0, index($$0, " ## ") + 4) }'
