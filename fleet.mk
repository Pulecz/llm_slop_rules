# SPDX-License-Identifier: GPL-3.0-or-later
# fleet.mk - the targets that read every repo under PLAYGROUND, the folder that holds your projects
# (default ~/playground): included by the Makefile when present (2.26.0); public since 2.27.0.
.PHONY: status handoff feedback

status: ## which repos under PLAYGROUND (~/playground) run which version, and which are due to adopt; read-only
	@sh tools/status.sh

handoff: ## drop standard_handoff.md into every repo behind, rewrite stale ones; DRY=1 lists only
	@sh tools/handoff.sh $(if $(DRY),--dry)

feedback: ## print every "## Standard feedback" journal section across adopters; read-only
	@sh tools/feedback.sh
