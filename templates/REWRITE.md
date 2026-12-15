# <Project> - Rewrite record

The standard's rule 40: a rewrite starts at an entry gate. Append-only after the gate closes. Not
read whole at session start: grep it, cite it.

## Entry gate
- [ ] Prototype tagged: `<name>-prototype-final` at `<commit>`
- [ ] POSTMORTEM entry naming why the rewrite: `<POSTMORTEM heading>`
- [ ] Rewrite-or-refactor questions answered: `<D-nnn>`
- [ ] Target language: `<language>`, `<D-nnn>`
- [ ] Location, a branch or a sibling repo: `<where>`, `<D-nnn>`
- [ ] v1 feature list ruled by the owner: `<DESIGN section>`
- [ ] Pitfalls harvested and carry-over ruled (sections below)

## Prototype metrics
<Measured at the tag; each number with the command that produced it and the date.>

| metric | value | command |
|--------|-------|---------|
| source lines (non-test) | | |
| test lines | | |
| 10 largest functions (lines) | | |
| hub files: dispatcher, event loop, renderer (lines) | | |
| share of code commits touching the most-touched file, and that file | | |
| median file size (lines) | | |
| doc lines (*.md) | | |
| tests (count) | | |
| commits | | |

## Pitfalls
<One row per fix, bug, race, regression or revert commit, POSTMORTEM entry or hard rule of the
prototype. Status: test <path::name>, not applicable <D-nnn>, or open.>

| source (commit or doc) | what the prototype learned | status |
|------------------------|----------------------------|--------|

## Carry-over ledger
<One row per prototype module ported instead of rewritten: its field bugs in the log (expect
none), its tests, its size.>

| module | evidence | D-nnn |
|--------|----------|-------|

## Size reports
<One subsection per milestone, appended, never edited: the metrics above next to the
prototype's; a sentence of justification per file past three times the prototype's median and
per function past 100 lines.>

### <milestone> - YYYY-MM-DD
