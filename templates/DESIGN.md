# <Project> - Design

Living design record + decision ledger. Source of truth for WHAT this is, WHY it is that
way, and what is still UNDECIDED. When "why does it not do X" comes up, the answer is here
or gets added here.

Related documents: `POSTMORTEM.md` (lessons), `JOURNAL.md` + `docs/journal/` (per-chunk
teaching entries with ledgers), `spikes/` (PASS/FAIL prototypes), `RESEARCH_<tool>.md`
(findings; verdicts only here), `TASKS.md` (work from rulings), `CLAUDE.md` (session rules),
`README.md` (must never claim more than this file backs).

Status legend: DECIDED (D-nnn, date), PROTOTYPE (exists, unvalidated), UNDECIDED (open
question or spike named), REJECTED (reason), TO FILL (owner input needed).

## 1. Why this exists, honestly
The gap, with an honest comparison table against existing tools. Mark claims that need a
research doc with (R). State the "why not <closest existing tool> plus a small extension"
claim as something research must confirm or refute.
List the searches on one line starting `Searches:`, each with its query and date: the web, the
platform's package repository, code hosts. Every tool they name stays a row, (R) until read;
the closest one is read from its own repository before the first spike (rule 31). Many
unrelated hits become cluster rows with the filter that formed them; where nothing comparable
can exist, the line reads `Searches: none run (<reason>)`.

## 2. Place in the ecosystem, non-goals
Who it is for, at what scale, what it will never be. One principle for where the complexity
budget goes.

## 3. Owner constraints (TO FILL by the owner)
The real data / fleet / hardware / scale. Every capacity claim elsewhere cites this section.

## 4. Design principles
Numbered, each one sentence plus the reason. Include: fail loudly; owner runs real-data
work; no code without a section here; no risky code without a PASS spike.

## 5. <Domain model> (trust model, data model, whatever the project's core contract is)

## 6. Architecture
One table: block | location | tag (KEEP / RETHINK / UNVALIDATED / REJECTED) | notes. Below
it a numbered known-defect list, ids `Dn` (no hyphen; `D-nnn` is a decision), each with
its evidence (`path:line` or command output) or marked UNVERIFIED; each defect becomes a
task or a spike, none fixed silently.

## 7..N. Subsystem sections
One per subsystem. Each states DECIDED items with their D-nnn, UNDECIDED items with the
spike or question id that resolves them.

## Scope ladder
v0.1 = the one validation that matters. Then one risky thing per minor version. Features
that ride along "only when a milestone needs them" listed explicitly.

## Walkthroughs
Code profile (a research repo deletes this section): groups of features the owner asked to walk by
hand, on test copies (rule 38). Status: `waits on T-nnn, ...` / `ready` / `walking H-n` /
`passed YYYY-MM-DD` / `failed YYYY-MM-DD, waits on T-nnn, ...` / `dropped YYYY-MM-DD (D-nnn)`. Each
group's jobs (rule 4's steps: the action first, the text to type alone in a fenced block, "you should
see:") and its pass line go below the table.
| id | status | what it walks | test copies and config |
|---|---|---|---|

## Risk register -> spike targets
Blocks is a milestone id (`v0.1`) or `-`, never prose; a spike that blocks a milestone has a
PASS before that tag is cut.
| Risk | Spike | Who runs | Blocks |
|---|---|---|---|
| | S1 | owner / LLM | v0.1 |

## Research program
Which tools, what each RESEARCH doc must answer, in what order, and that verdicts go into
the parity section below.

## Open questions ledger (LIVING)
- Q-n: owner questions (OPEN / RESOLVED with the ruling and date).
- O-n: design questions raised by this file (which spike or research resolves each).
- Resolved block kept so the reasoning is not lost.

## Decisions ledger (LIVING, append only)
One row per ruling; ids never reused. Superseded rows stay, marked `superseded by D-mmm`.
| id | date | decision (one line) | section | from (Q-n / O-n / Sn / RESEARCH ref) |
|----|------|---------------------|---------|-------------------------------------|
| D-001 | YYYY-MM-DD | | | |

## Parity verdicts (from RESEARCH_*.md)
Per area: research section, finding, PROPOSED, RULING (D-nnn, date), task id.

## Conventions
ASCII in code; no invented abbreviations; commits with Reasoning and tier; journal with code;
tests with logic; docs-sync same commit and `docs-check` before a docs commit; decisions cite
D-nnn; Makefile/justfile default target = help.
