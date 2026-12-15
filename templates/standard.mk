# SPDX-License-Identifier: GPL-3.0-or-later
# standard.mk - llm_slop_rules targets. `include standard.mk` from the project
# Makefile, anywhere in it. Sets no default goal: it saves `.DEFAULT_GOAL` and restores it at
# its end, so the project's own first target (`help`) stays the default even when the include
# comes first (2.27.0, a stranger's dry run: a bare `make` ran docs-check). The target
# is `docs-check`, not `check`: it reads docs only and finishes in under a second. Chain it
# into your own `verify` if you like; never chain code checks into it.
# Settings live in `standard.toml` (2.22.0, README "Settings"): the width, typography, skip
# list, code files that keep their unicode, fork base, commit address, tier 1 bound, the close
# block, the space notes; the audit tool's checkout in the owner's global file. `make settings`
# prints what differs from the defaults. The STANDARD_* variables before 2.22.0 still count when
# set in the build file (after standard.toml, with a note), and `make hook` passes them on.
# The fast pass is auditer's, a separate audit tool (rule 17; its Python package is named
# fuguhiki): the hook runs it when `[auditer] path` in the global settings file names a
# checkout, and says it skipped it otherwise.
STANDARD_GOAL := $(.DEFAULT_GOAL)
STANDARD_OLD_VARS := SKIP WIDTH TYPOGRAPHY CODE_UNICODE COMMIT_EMAIL FORK_BASE TIER1_FILES TIER1_LINES
STANDARD_OLD = $(strip $(foreach v,$(STANDARD_OLD_VARS),$(if $(STANDARD_$(v)),STANDARD_$(v)='$(STANDARD_$(v))')))
.PHONY: docs-check hook fast-pass progress settings handoff-done
docs-check: ## docs consistency per llm_slop_rules; docs only, fails loudly
	@$(STANDARD_OLD) sh scripts/check-standard.sh

handoff-done: export STANDARD_HANDOFF_FILE = $(FILE)
handoff-done: export STANDARD_HANDOFF_SHA = $(SHA)
handoff-done: ## remove an applied handoff: FILE=<name> SHA=<its sha256 at the read applied from>; a changed file is kept
	@sh scripts/check-standard.sh --handoff-done "$$STANDARD_HANDOFF_FILE" "$$STANDARD_HANDOFF_SHA"

progress: ## how far the project is: TASKS rows by heading and in total, what waits, what no row covers yet
	@sh scripts/check-standard.sh --progress

settings: ## the standard's settings that differ from the defaults, and where each came from
	@$(STANDARD_OLD) sh scripts/check-standard.sh --settings

hook: ## install pre-commit (docs-check, fast pass) and commit-msg (tier 1 bound) hooks; refuses if one exists
	@git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "hook: not a git work tree" >&2; exit 1; }
	@hooks=$$(git rev-parse --git-path hooks); sub=./$$(git rev-parse --show-prefix); mkdir -p "$$hooks"; \
	for h in pre-commit commit-msg; do test ! -e "$$hooks/$$h" \
		|| { echo "hook: $$hooks/$$h exists, merge by hand (scripts/check-standard.sh, scripts/commit-msg.sh)" >&2; \
		     exit 1; }; done; \
	fix='case "$${GIT_INDEX_FILE:-/}" in /*) ;; *) GIT_INDEX_FILE=$$PWD/$$GIT_INDEX_FILE; export GIT_INDEX_FILE ;; esac'; \
	old="$(STANDARD_OLD)"; \
	printf '#!/bin/sh\n# llm_slop_rules docs-check (installed by make hook); git runs hooks from the repo root\n%s\n' \
		"$$fix" > "$$hooks/pre-commit"; \
	printf "[ -f '%sscripts/check-standard.sh' ] || exit 0\ncd '%s' || exit 1\n" "$$sub" "$$sub" >> "$$hooks/pre-commit"; \
	printf '%s\n' "$${old:+$$old }sh scripts/check-standard.sh || exit \$$?" \
		"e=\$$($${old:+$$old }sh scripts/check-standard.sh --setting commits.email) || exit 1" >> "$$hooks/pre-commit"; \
	printf '%s\n' 'if [ -n "$$e" ]; then' \
		'    [ "$$(git config user.email)" = "$$e" ] || { echo "pre-commit: commit as $$e" >&2; exit 1; }' \
		'    [ "$$(date +%z)" = "+0000" ] || { echo "pre-commit: commit with TZ=UTC" >&2; exit 1; }' 'fi' \
		'a=$$(sh scripts/check-standard.sh --setting auditer.path) || exit 1' \
		'if [ -z "$$a" ]; then echo "pre-commit: fast pass skipped ([auditer] path unset; README \"Settings\")" >&2' \
		'elif [ -d "$$a/fuguhiki" ]; then PYTHONPATH="$$a" python -P -m fuguhiki own fast --repo . || exit $$?' \
		'else echo "pre-commit: [auditer] path is $$a, which holds no fuguhiki/" >&2; exit 1; fi' \
		>> "$$hooks/pre-commit"; \
	printf '#!/bin/sh\n# llm_slop_rules tier 1 bound (installed by make hook)\n%s\n' "$$fix" > "$$hooks/commit-msg"; \
	printf "[ -f '%sscripts/commit-msg.sh' ] || exit 0\n" "$$sub" >> "$$hooks/commit-msg"; \
	printf 'case "$$1" in /*) msg=$$1 ;; *) msg=$$PWD/$$1 ;; esac\n' >> "$$hooks/commit-msg"; \
	printf "cd '%s' && exec %ssh scripts/commit-msg.sh \"\$$msg\"\n" "$$sub" "$${old:+env $$old }" >> "$$hooks/commit-msg"; \
	chmod +x "$$hooks/pre-commit" "$$hooks/commit-msg" && echo "hook: installed pre-commit and commit-msg in $$hooks"

fast-pass: ## the audit tool's fast pass over the staged index (rule 17); needs [auditer] path
	@a=$$(sh scripts/check-standard.sh --setting auditer.path) || exit 1; \
	test -n "$$a" || { echo "fast-pass: set [auditer] path in the global file first (README \"Settings\")" >&2; exit 1; }; \
	test -d "$$a/fuguhiki" || { echo "fast-pass: [auditer] path is $$a, which holds no fuguhiki/" >&2; exit 1; }; \
	PYTHONPATH="$$a" python -P -m fuguhiki own fast --repo .
.DEFAULT_GOAL := $(STANDARD_GOAL)
