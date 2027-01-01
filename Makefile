# SPDX-License-Identifier: GPL-3.0-or-later
# LLM vibecoding standard - helper targets. Bare `make` prints this help.
.DEFAULT_GOAL := help
SHELL := /bin/sh

# DEST, FILE, SHA and TAG name things of another repo. make reads `$(` in a value as a command, and runs it at every
# $(shell ...) too, since it hands the values of its command line on: so this block stands above the first one. DEST is
# taken as it is written, and one that make or the recipes' shell would read once more is refused (2.41.0, auditer's
# review). A leading ~/ is the home folder (2.29.0, the owner's walk: zsh hands make `DEST=~/x` with the ~ unexpanded).
unexport FILE SHA TAG
define NEWLINE


endef
override DEST := $(value DEST)
DEST_ODD := $(findstring $$,$(DEST))$(findstring `,$(DEST))$(findstring ",$(DEST))$(findstring \,$(DEST))$(findstring $(NEWLINE),$(DEST))
ifneq ($(DEST_ODD),)
$(error DEST holds a $$, a backtick, a double quote, a backslash or a line break, which make or the shell reads as more \
	than a name: rename the folder, or give a path without it)
endif
override DEST := $(subst $(NEWLINE),,$(subst $(NEWLINE)~/,$(HOME)/,$(NEWLINE)$(DEST)))

# The same Makefile runs in the public standard's repo (README "Publishing", 2.26.0), which carries a
# subset of the tools and templates: every list here is a wildcard, and adopt copies
# the templates that exist. Inbound handoffs and requests are other repos' text, never checked here.
DOCS := $(filter-out %_handoff.md %_request.md,$(wildcard *.md)) $(wildcard docs/journal/*.md rules/*.md) \
	$(wildcard templates/*.md) $(wildcard tools/*.sh tools/*.py tools/research/*.sh tools/research/*.py) \
	$(wildcard contrib/claude-code/*/hooks/*.tsx) $(wildcard contrib/claude-code/*/hooks/*.ts) \
	$(wildcard contrib/claude-code/*/types/*.d.ts) $(wildcard contrib/claude-code/*/README.md) \
	$(wildcard contrib/claude-code/*/*.py) \
	templates/standard.mk templates/standard.just templates/standard.toml templates/check-standard.sh templates/commit-msg.sh
WIDTH := 128
VERSION := $(shell cat VERSION)
# PROFILE=code (default) | research: no spikes/, spike and test blocks stripped from
# CLAUDE.md, width = 0 in standard.toml. README section "Profiles". light (2.40.0): README "Full or light".
PROFILE ?= code
# ONLY=tooling: adopt copies standard.mk, check-standard.sh, commit-msg.sh, standard.toml (and
# standard.just for a justfile repo) and touches no doc - for pre-1.0 repos that already have the docs.
# ONLY=spikes: adopt creates spikes/README.md and touches nothing else - for a research
# profile repo turning to code (2.10.0, README "Profiles").
ONLY ?=
# MERGE=1: a file DEST already has gets the template beside it as <name>.standard, stamped as the
# original would be, for a hand merge; without it adopt refuses (2.24.0, an adopter's handoff: an
# existing CLAUDE.md or TASKS.md had no way in but a scratch directory and a copy by hand).
MERGE ?=
# RULES="2 4 16": CLAUDE.md keeps only those rules' text and standard.toml adopts them; unset, every rule
# (2.27.0, tools/adopt-rules.sh).
RULES ?=
# FORCE=1: upgrade overwrites a tooling file it cannot verify (no tag and no sum for the stamped version in
# this checkout, as in a clone without tags); without it upgrade refuses (2.27.0, a stranger's dry run).
FORCE ?=
ADOPT_SEL = $(if $(filter tooling,$(ONLY)),$(filter templates/standard.mk:% templates/check-standard.sh:% \
	templates/commit-msg.sh:% templates/standard.toml:%,$(ADOPT)),$(if $(filter spikes,$(ONLY)),templates/spikes-README.md:spikes/README.md,$(ADOPT)))

# template -> destination (relative to DEST). Per-tool and per-spike templates
# (RESEARCH_tool.md, spike-RUN.md, spike-RESULTS.md) and REWRITE.md are copied by hand when needed;
# request.md is filed by hand in ANOTHER repo (the producer's), never adopted.
# templates/Makefile is special: written only when DEST has no Makefile.
ADOPT_ALL := \
	templates/DESIGN.md:DESIGN.md \
	templates/TASKS.md:TASKS.md \
	templates/TODO_human.md:TODO_human.md \
	templates/POSTMORTEM.md:POSTMORTEM.md \
	templates/JOURNAL.md:JOURNAL.md \
	templates/CLAUDE.md:CLAUDE.md \
	templates/rules.md:docs/rules.md \
	$(if $(filter research,$(PROFILE)),,templates/spikes-README.md:spikes/README.md) \
	templates/journal-entry.md:docs/journal/TEMPLATE.md \
	templates/standard.mk:standard.mk \
	templates/standard.toml:standard.toml \
	templates/check-standard.sh:scripts/check-standard.sh \
	templates/commit-msg.sh:scripts/commit-msg.sh
ADOPT := $(foreach p,$(ADOPT_ALL),$(if $(wildcard $(firstword $(subst :, ,$(p)))),$(p)))

.PHONY: help adopt upgrade check selftest tag
# The fleet targets (status, handoff, feedback) read the repos under PLAYGROUND (~/playground, the folder of your
# projects); the public repo carries them since 2.27.0.
-include fleet.mk
# The standard's own targets (docs-check, progress, settings, hook, fast-pass) where the repo adopted itself: this
# repo since 2.30.0, through a symlink to templates/standard.mk (DESIGN D-015, D-016).
-include standard.mk
# This repo's release steps (bump, release, release-tag; 2.30.0, DESIGN D-019), a file the public cut never carries.
-include release-steps.mk
# The release check (rule 27, `release/README.md`): the public repo carries the folder `release/` and a release.mk since
# 2.36.0, read only where the check is there (2.27.0); the private standard has no release.mk and is never released.
# The public release.mk is release/templates/release.mk itself, so no repair of one is missing in the other (2.43.3).
PUBLIC_RELEASE_STANDARD ?= release
ifneq ($(wildcard $(PUBLIC_RELEASE_STANDARD)/scripts/release-check),)
-include release.mk
endif

help: ## list targets (default; builds nothing)
	@grep -h -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | \
		awk '{ printf "  %-10s %s\n", substr($$0, 1, index($$0, ":") - 1), substr($$0, index($$0, " ## ") + 4) }'
	@echo "  adopt needs DEST=<repo root>. Not copied: RESEARCH_tool.md, spike-RUN.md,"
	@echo "  spike-RESULTS.md (copy per tool / per spike), request.md (file it in the"
	@echo "  producer repo as <consumer>_request.md), REWRITE.md (copy when a rewrite starts, rule 40)."
	@echo "  Options: adopt PROFILE=light (one block of text, see README), PROFILE=research, RULES=\"2 4 16\" (those"
	@echo "  rules only), MERGE=1, ONLY=tooling; upgrade FORCE=1, PROFILE=light or code (switches);"
	@echo "  status and handoff PLAYGROUND=<folder of your projects>; handoff DRY=1."

ifeq ($(PROFILE),light)
adopt:
	@test -d "$(DEST)" || { echo "adopt: DEST=<repo root> is required, and has to be there" >&2; exit 1; }
	@test -z "$(ONLY)$(MERGE)$(RULES)" || { echo "adopt: light keeps the files that are there and has its own rules:" \
		"no ONLY, MERGE or RULES" >&2; exit 1; }
	@sh tools/light.sh adopt "$(DEST)"
else
adopt: ## copy templates into DEST, stamp the version; refuses to overwrite (MERGE=1: <name>.standard beside it)
	@test -n "$(DEST)" || { echo "adopt: DEST=<repo root> is required" >&2; exit 1; }
	@test -d "$(DEST)" || { echo "adopt: $(DEST) is not a directory" >&2; exit 1; }
	@test "$(PROFILE)" = code || test "$(PROFILE)" = research \
		|| { echo "adopt: PROFILE must be code, light or research, not $(PROFILE)" >&2; exit 1; }
	@test -z "$(ONLY)" || test "$(ONLY)" = tooling || test "$(ONLY)" = spikes \
		|| { echo "adopt: ONLY must be tooling or spikes, not $(ONLY)" >&2; exit 1; }
	@test -z "$(MERGE)" || test "$(MERGE)" = 1 || { echo "adopt: MERGE must be 1 or unset, not $(MERGE)" >&2; exit 1; }
	@test -z "$(RULES)" || test "$(ONLY)" != spikes || { echo "adopt: RULES does not go with ONLY=spikes" >&2; exit 1; }
	@sh tools/adopt-rules.sh --check $(RULES)
	@set --; for pair in $(ADOPT_SEL); do set -- "$$@" "$${pair#*:}" "$${pair#*:}.standard"; done; \
	sh tools/dest-check.sh adopt "$(DEST)" "$$@" standard.just standard.just.standard Makefile docs/rules.md docs/rules.md.standard
	@for pair in $(ADOPT_SEL); do \
		dst="$(DEST)/$${pair#*:}"; \
		if [ "$(MERGE)" = 1 ]; then \
			test ! -e "$$dst.standard" || { echo "adopt: refusing to overwrite $$dst.standard (merge it first)" >&2; exit 1; }; \
		else test ! -e "$$dst" \
			|| { echo "adopt: refusing to overwrite $$dst (MERGE=1 writes $$dst.standard beside it)" >&2; exit 1; }; fi; \
	done
	@for pair in $(ADOPT_SEL); do \
		src="$${pair%%:*}"; dst="$(DEST)/$${pair#*:}"; \
		if [ -e "$$dst" ]; then dst="$$dst.standard"; m=" (merge it by hand into $${dst%.standard}, then delete it)"; else m=; fi; \
		mkdir -p "$$(dirname "$$dst")" && cp "$$src" "$$dst" && echo "$$src -> $$dst$$m" || exit 1; \
	done
ifeq ($(ONLY),spikes)
	@echo "adopt: spikes/ created; move the planned spikes from DESIGN's risk register into"
	@echo "    spikes/README.md and drop '(profile: research)' from the stamp in the same commit"
else
	@c="$(DEST)/CLAUDE.md"; { [ "$(MERGE)" = 1 ] && [ -e "$$c.standard" ]; } && c="$$c.standard"; \
	if [ "$(ONLY)" != tooling ]; then n=$$(mktemp); \
		sed 's/<STANDARD_VERSION>/$(VERSION)$(if $(filter research,$(PROFILE)), (profile: research))/' "$$c" \
		| awk -v keep=$(if $(filter research,$(PROFILE)),0,1) \
		'/^<!-- profile:code -->$$/ { skip = !keep; next } /^<!-- \/profile -->$$/ { skip = 0; next } !skip' \
		> "$$n" && cat "$$n" > "$$c"; rm -f "$$n"; \
		grep -qxF 'Standard: llm_slop_rules v$(VERSION)$(if $(filter research,$(PROFILE)), (profile: research))' "$$c" \
		|| { echo "adopt: the stamp in $$c was not written" >&2; exit 1; }; fi
	@if [ -e "$(DEST)/justfile" ] || [ -e "$(DEST)/Justfile" ]; then \
		j="$(DEST)/standard.just"; { [ "$(MERGE)" = 1 ] && [ -e "$$j" ]; } && j="$$j.standard"; \
		test ! -e "$$j" || { echo "adopt: refusing to overwrite $$j" >&2; exit 1; }; \
		cp templates/standard.just "$$j" && echo "templates/standard.just -> $$j" || exit 1; \
		echo "adopt: justfile exists, left untouched. Add this line to it:"; \
		echo "    import 'standard.just'"; \
	fi
	@if [ -e "$(DEST)/Makefile" ]; then \
		echo "adopt: $(DEST)/Makefile exists, left untouched. Add this line to it, above the first \$$(shell ...) if it"; \
		echo "    has one (its first target stays the default):"; \
		echo "    include standard.mk"; \
		echo "    Its help lists the standard's targets when it reads \$$(MAKEFILE_LIST), not the Makefile alone."; \
		g=$$(sed -n 's/^\.DEFAULT_GOAL *:*= *\([^ ]*\).*/\1/p' "$(DEST)/Makefile" | tail -n 1); \
		[ -n "$$g" ] || g=$$(awk '/^[A-Za-z0-9_][A-Za-z0-9_.\/-]*[ \t]*:/ && !/:=/ { sub(/[ \t]*:.*/, ""); print; exit }' \
			"$(DEST)/Makefile"); \
		[ -z "$$g" ] || [ "$$g" = help ] || printf '%s\n' "adopt: note: bare make here runs '$$g', not help; the standard's \
CLAUDE.md asks that bare make builds nothing: make help the first target, or set .DEFAULT_GOAL := help" \
			| sh tools/plain.sh; \
	elif [ -e "$(DEST)/justfile" ] || [ -e "$(DEST)/Justfile" ]; then :; \
	else \
		cp templates/Makefile "$(DEST)/Makefile" && echo "templates/Makefile -> $(DEST)/Makefile"; \
	fi
	@t="$(DEST)/standard.toml"; { [ "$(MERGE)" = 1 ] && [ -e "$$t.standard" ]; } && t="$$t.standard"; \
	test "$(PROFILE)" != research || { n=$$(mktemp); sed 's/^# width = 128$$/width = 0/' "$$t" > "$$n" \
		&& cat "$$n" > "$$t"; rm -f "$$n"; grep -qx 'width = 0' "$$t"; } \
		|| { echo "adopt: width = 0 was not written to $$t" >&2; exit 1; }; \
	c="$(DEST)/CLAUDE.md"; { [ "$(MERGE)" = 1 ] && [ -e "$$c.standard" ]; } && c="$$c.standard"; \
	sh tools/adopt-rules.sh "$(if $(filter tooling,$(ONLY)),,$$c)" "$$t" $(RULES) || exit 1; \
	r="$(DEST)/docs/rules.md"; { [ "$(MERGE)" = 1 ] && [ -e "$$r.standard" ]; } && r="$$r.standard"; \
	test "$(ONLY)" = tooling || sh tools/rules-doc.sh "$$r" "$(PROFILE)" "$$t"
endif
endif

# PROFILE=light or PROFILE=code on upgrade's command line switches the repo, after the upgrade itself.
SWITCH = $(if $(filter command,$(origin PROFILE)),$(PROFILE))
upgrade: ## DEST=<repo>: refresh tooling, bump the stamp; refuses if the repo edited the tooling
	@case "$(SWITCH)" in '' | light | code) ;; *) echo "upgrade: PROFILE switches to light or code, not $(SWITCH)" >&2; \
		exit 1 ;; esac
	@test -n "$(DEST)" || { echo "upgrade: DEST=<repo root> is required" >&2; exit 1; }
	@test -f "$(DEST)/CLAUDE.md" || { echo "upgrade: $(DEST)/CLAUDE.md missing" >&2; exit 1; }
	@sh tools/dest-check.sh upgrade "$(DEST)" CLAUDE.md standard.toml standard.mk standard.just scripts/check-standard.sh \
		scripts/commit-msg.sh docs/rules.md standard_handoff.md
	@$(if $(SWITCH),FORCE="$(FORCE)" sh tools/light.sh ready "$(DEST)" "$(SWITCH)")
	@v=$$(grep -o '^Standard: \(llm_vibecoding_standard\|llm_slop_rules\) v[0-9.]*' "$(DEST)/CLAUDE.md" | grep -o '[0-9][0-9.]*$$' | head -n 1); \
	test -n "$$v" || { echo "upgrade: no stamp in $(DEST)/CLAUDE.md; pre-1.0 repos use: make adopt ONLY=tooling DEST=..." >&2; exit 1; }; \
	test "$$v" != "$(VERSION)" || { echo "upgrade: $(DEST) already at $(VERSION)"; exit 0; }; \
	rc=0; \
	for pair in standard.mk:standard.mk scripts/check-standard.sh:check-standard.sh scripts/commit-msg.sh:commit-msg.sh standard.just:standard.just; do \
		dst="$(DEST)/$${pair%%:*}"; tpl="templates/$${pair#*:}"; \
		[ -f "$$dst" ] || continue; \
		! cmp -s "$$tpl" "$$dst" || continue; \
		k=0; sh tools/known-tooling.sh "$$v" "$${pair#*:}" "$$dst" || k=$$?; \
		[ $$k -ne 2 ] || [ "$(FORCE)" = 1 ] || { echo "upgrade: cannot tell whether $$dst was edited:" \
			"v$$v has no tag or sum for $${pair#*:} in this checkout; FORCE=1 overwrites it" >&2; rc=1; continue; }; \
		[ $$k -ne 2 ] || continue; \
		[ $$k -eq 0 ] || { echo "upgrade: $$dst differs from the v$$v template; merge by hand against $$tpl:" >&2; \
			git show "v$$v:$$tpl" 2>/dev/null | diff - "$$dst" | sh tools/plain.sh >&2; rc=1; }; \
	done; \
	rd="$(DEST)/docs/rules.md"; rk=0; [ ! -f "$$rd" ] || sh tools/rules-doc.sh --verify "$$rd" || rk=$$?; \
	[ $$rk -ne 2 ] || [ "$(FORCE)" = 1 ] || { echo "upgrade: $$rd is not the standard's (no sum line);" \
		"move it aside, or FORCE=1 overwrites it" >&2; rc=1; }; \
	[ $$rk -ne 1 ] || [ "$(FORCE)" = 1 ] || { echo "upgrade: $$rd was edited (its sum does not match); a project's" \
		"rules go in CLAUDE.md or DESIGN; FORCE=1 overwrites it" >&2; rc=1; }; \
	light=; ! grep -q '^Standard: .*(profile: light)$$' "$(DEST)/CLAUDE.md" || light=1; \
	[ -z "$$light" ] || [ "$(FORCE)" = 1 ] || sh tools/light.sh verify "$(DEST)" || { rc=1; \
		echo "upgrade: the block in $(DEST)/CLAUDE.md was edited; move your lines below it, or FORCE=1 drops them" >&2; }; \
	[ $$rc -eq 0 ] || exit 1; \
	end=; if git rev-parse -q --verify "refs/tags/v$(VERSION)" >/dev/null 2>&1; then \
		if git diff --quiet "v$(VERSION)" -- templates/; then end="v$(VERSION)"; \
		else echo "upgrade: note: this checkout's templates differ from v$(VERSION) (changes not released yet); they are installed as they are, under that stamp"; fi; \
	fi; \
	[ -n "$$end" ] || ! git diff --quiet HEAD -- templates/ 2>/dev/null || end=$$(git rev-parse --short HEAD); \
	df="upgrade: step 2's diff: git -C $(CURDIR) diff v$$v $${end:+$$end }-- templates/"; \
	git rev-parse -q --verify "refs/tags/v$$v" >/dev/null 2>&1 \
		|| df="upgrade: step 2's diff: none, v$$v has no tag here; compare the docs with $(CURDIR)/templates/ by hand"; \
	mkdir -p "$(DEST)/scripts" && cp templates/check-standard.sh "$(DEST)/scripts/check-standard.sh" \
		&& cp templates/commit-msg.sh "$(DEST)/scripts/commit-msg.sh" || exit 1; \
	mig=$$(sh tools/migrate-settings.sh "$(DEST)" templates/standard.toml) || exit 1; \
	mig=$$(printf '%s\n' "$$mig" | sh tools/plain.sh); printf '%s\n' "$$mig"; \
	new=; [ -f "$$rd" ] || new=1; p=code; grep -q '^Standard: .*(profile: research)' "$(DEST)/CLAUDE.md" && p=research; \
	if [ -n "$$light" ]; then new=; sh tools/light.sh block "$(DEST)" || exit 1; \
	else sh tools/rules-doc.sh "$$rd" "$$p" "$(DEST)/standard.toml" || exit 1; fi; \
	test -z "$$new" || [ "$(SWITCH)" = light ] || echo "upgrade: wrote $$rd, the adopted rules' full text; CLAUDE.md's rule blocks become one" \
		"line each, as in the template (rule 42); standard_handoff.md says how"; \
	if [ -f "$(DEST)/standard.mk" ] || { [ ! -e "$(DEST)/justfile" ] && [ ! -e "$(DEST)/Justfile" ]; }; then \
		cp templates/standard.mk "$(DEST)/standard.mk" || exit 1; fi; \
	if [ -f "$(DEST)/standard.just" ] || [ -e "$(DEST)/justfile" ] || [ -e "$(DEST)/Justfile" ]; then \
		cp templates/standard.just "$(DEST)/standard.just" || exit 1; fi; \
	hk=$$(cd "$(DEST)" && sh "$(CURDIR)/templates/check-standard.sh" --hook renew) \
		|| { echo "upgrade: the hooks were not renewed (above)" >&2; exit 1; }; \
	hk=$$(printf '%s\n' "$$hk" | sed 's/^/upgrade: /' | sh tools/plain.sh); \
	n=$$(mktemp); c="$(DEST)/CLAUDE.md"; \
	sed -E 's/^(Standard: (llm_vibecoding_standard|llm_slop_rules) v)[0-9.]*/\1$(VERSION)/' "$$c" \
		> "$$n" && cat "$$n" > "$$c"; rm -f "$$n"; \
	grep -qE '^Standard: (llm_vibecoding_standard|llm_slop_rules) v$(subst .,\.,$(VERSION))([^0-9.]|$$)' "$$c" \
		|| { echo "upgrade: tooling refreshed, but the stamp in $$c does not read v$(VERSION); set it by hand" >&2; \
			exit 1; }; \
	df=$$(printf '%s\n' "$$df" | sh tools/plain.sh); printf '%s\n%s\n' "$$df" "$$hk"; \
	held=no; [ ! -f "$(DEST)/standard_handoff.md" ] || held=$$(sh tools/held.sh "$(DEST)" standard_handoff.md); \
	if [ "$$held" = yes ]; then \
		echo "upgrade: standard_handoff.md is tracked by git there, so it came with a commit (rule 24): nothing noted in it" >&2; \
	elif [ "$$held" != no ]; then \
		echo "upgrade: git cannot say whether standard_handoff.md there came with a commit: nothing noted in it" >&2; \
	elif [ -f "$(DEST)/standard_handoff.md" ]; then \
		printf '\nStep 1 ran on %s (UTC) (`make upgrade`): tooling refreshed, stamp v%s -> v%s.\n%s\n%s\n%s\n%s\n' \
			"$$(date -u +%F)" "$$v" '$(VERSION)' "$$mig" "$$df" "$$hk" \
			'Steps 2 onward still to do; the stamp no longer shows how far the docs are.' >> "$(DEST)/standard_handoff.md"; \
		echo "upgrade: noted step 1 in $(DEST)/standard_handoff.md"; \
		if command -v sha256sum >/dev/null 2>&1; then hs=$$(sha256sum < "$(DEST)/standard_handoff.md"); \
		else hs=$$(shasum -a 256 < "$(DEST)/standard_handoff.md"); fi; \
		echo "upgrade: standard_handoff.md now has sha256 $${hs%% *}; the note changed it, so make handoff-done takes this one"; \
	fi; \
	grep -qsE 'standard\.(mk|just)' "$(DEST)/Makefile" "$(DEST)/makefile" "$(DEST)/GNUmakefile" "$(DEST)/justfile" \
		"$(DEST)/Justfile" || echo "upgrade: note: no build file here includes standard.mk or imports standard.just;" \
		"nothing runs the tooling until one does" >&2; \
	echo "upgrade: $(DEST) $$v -> $(VERSION) (tooling refreshed, stamp bumped;" \
		"$$({ [ -n "$$light" ] || [ "$(SWITCH)" = light ]; } && echo 'light: nothing left to do but the commit)' || echo 'template text in docs is yours to merge)')"
	@$(if $(SWITCH),LIGHT_READY=1 FORCE="$(FORCE)" sh tools/light.sh switch "$(DEST)" "$(SWITCH)")

selftest: ## run every check against planted fixtures in a temp dir (needs git, make)
	@sh tools/selftest.sh

check: ## fail on non-ASCII, wide lines, bad shell syntax, shellcheck in shipped scripts, version mismatch, a relabelled name
	@rc=0; \
	sh -n templates/check-standard.sh templates/commit-msg.sh $(wildcard tools/*.sh tools/research/*.sh) || rc=1; \
	if [ -f tools/names-check.sh ]; then n=0; sh tools/names-check.sh || n=$$?; \
		[ $$n -ne 3 ] || echo "check: note: project names were not checked (above)" >&2; \
		[ $$n -eq 0 ] || [ $$n -eq 3 ] \
		|| { echo "check: a tracked file names a relabelled project (lines above)" >&2; rc=1; }; fi; \
	if [ -f DESIGN.md ]; then sh templates/check-standard.sh \
		|| { echo "check: docs-check on this repo itself failed (above)" >&2; rc=1; }; fi; \
	if [ -f docs/rules.md ]; then r=$$(mktemp); sh tools/rules-doc.sh "$$r" code standard.toml; \
		cmp -s "$$r" docs/rules.md || { echo "check: docs/rules.md is not what templates/rules.md makes;" \
			"sh tools/rules-doc.sh docs/rules.md code standard.toml rewrites it (D-016)" >&2; rc=1; }; \
		rm -f "$$r"; fi; \
	if [ -f tools/rules-mirror.py ]; then python -I -B tools/rules-mirror.py . \
		|| { echo "check: a rule's title differs from its templates/rules.md block (above; D-022)" >&2; rc=1; }; fi; \
	if command -v shellcheck >/dev/null; then \
		shellcheck -s sh -S warning $(wildcard templates/*.sh) \
			|| { echo "check: shellcheck findings above in a script adopters get" >&2; rc=1; }; \
	else echo "check: shellcheck is not installed (its package is shellcheck; on Arch the AUR's" \
		"shellcheck-bin is the same tool without the haskell libraries)" >&2; rc=1; fi; \
	if command -v just >/dev/null; then \
		just -f templates/standard.just --list >/dev/null || { echo "check: templates/standard.just does not parse" >&2; rc=1; }; \
	else echo "check: just is not installed (its package is just); templates/standard.just not parsed" >&2; rc=1; fi; \
	grep -q '^Version: $(VERSION) ' README.md \
		|| { echo "check: README header is not 'Version: $(VERSION)'" >&2; rc=1; }; \
	grep -q '^## \[$(VERSION)\] - [0-9]' CHANGELOG.md \
		|| { echo "check: CHANGELOG.md top entry is not [$(VERSION)]" >&2; rc=1; }; \
	if LC_ALL=C awk '/[\200-\377]/ { printf "%s:%d: non-ASCII\n", FILENAME, FNR; bad=1 } \
		END { exit bad }' $(DOCS); then :; else echo "check: non-ASCII above" >&2; rc=1; fi; \
	if awk -v w=$(WIDTH) 'length > w && $$0 !~ /^[ \t]*\|/ { print FILENAME ":" FNR ": " length " cols"; bad=1 } \
		END { exit bad }' $(DOCS); then :; else echo "check: lines over $(WIDTH) above" >&2; rc=1; fi; \
	exit $$rc

tag: check ## annotated tag vVERSION on a clean tree; same step as the version commit
	@test -z "$$(git status --porcelain)" || { echo "tag: tree not clean" >&2; exit 1; }
	@TZ=UTC git tag -a "v$(VERSION)" -m "llm_slop_rules v$(VERSION)" && echo "tagged v$(VERSION)"
