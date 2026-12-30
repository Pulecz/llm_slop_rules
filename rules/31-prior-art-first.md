# Rule 31: the closest existing tool is searched for and read before the first spike

Section 1 of `DESIGN.md` lists its searches on a line starting `Searches:`, each with its query and date:
the web, the platform's package repository and the code hosts. Every tool a search names stays a row of the
comparison table, marked (R) until read, never dropped by hand. The closest one is read from its own
repository, and "why not <closest tool> plus a small extension" is answered in a research doc or a section
1 line, before the first spike or tier 2/3 work. Many unrelated hits (mods, clones, bots) become cluster
rows with the filter that formed them, the closest tools still a row each; where nothing comparable can
exist (an icon, one machine's config), the line reads `Searches: none run (<reason>)`. Where a person will look
at what a tool makes (a page, a report, a picture), they see one before the tool is chosen. `docs-check` notes a
spike's `RUN.md` or `RESULTS.md` being added while section 1 has no `Searches:` line (check 17).

## Why
An agent asked to build something builds it; it does not stop to ask whether it already exists.

## What happened
- 2026-10-21: the first web search of a new project named an existing tool among its most
  relevant leads; the session left it out of the table and never searched the package
  repository, where it was packaged. Five spikes ran before the owner found it; the tool already
  did what the project's first version planned.
- 2026-12-30: an agent picked a log viewer from its README and set it up. Then the human saw its pages: "the html it generates
  are extremely ugly".

## How it is checked
`docs-check` check 17 notes a spike's `RUN.md` or `RESULTS.md` being committed while section 1 has
no `Searches:` line.

## Feedback so far
Helped in 42 projects, hurt in 13, never applied in 32 (2026-12-08).
