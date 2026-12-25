# What happens to outside work

Case by case, what a public project does with a stranger's issue or pull request. "Open" marks what has no answer yet.

**The baseline every pull request meets, human or LLM:** tests (the suite passes, new logic has tests, the request names
what it ran); numbers before and after for any claim about speed, memory or size; how it was tested by hand, and on what
hardware; the issue and why this fix; origin and licence (own work or the source named, a compatible licence, every commit
signed off under the Developer Certificate of Origin). Quality decides, not who wrote it. Nothing is merged automatically.

## 1. A human writes a pull request by hand
It is judged on the baseline. If it meets it, it is merged as written, with the human's own commits, and no LLM rule is
asked of them. The owner's session writes the journal entry and any DESIGN change around the merge. If something is
missing, the reply names it. Credit: "by hand".

## 2. An LLM pull request that follows llm_slop_rules
The baseline plus the standard: `Reasoning:` and `Tier:` in commit bodies, a journal entry for tier 2 and up, a
`Co-Authored-By:` trailer naming the model. Decisions it proposes wait in the text of the request until the owner rules
them. Credit: "with <model>".
Open: its journal, decision and task numbers can clash with the owner's work in the meantime.

## 3. An LLM pull request that ignores the standard
The reply points the contributor's agent at `AGENTS.md`. Every claim in it counts as unverified until checked. It is not
merged before it meets the baseline and the standard.
Open: a request that looks LLM-made but does not say so.

## 4. Several pull requests for one issue
CONTRIBUTING asks for an issue to be claimed first, one request per issue. When two arrive anyway, the better result is
taken; the other author is linked to it and may add commits there.

## 5. A new dependency
It needs its own decision row in the project, and a licence compatible with the project's. For GPL-3.0-or-later: MIT, BSD,
Apache-2.0 and MPL-2.0 pass; GPL-2.0-only and proprietary ones do not. The request proposes the row, the owner rules it, and
`release-check` reads the licences.

## 6. Copied code
The request names the source. Code from a compatible project keeps its notice. A Stack Overflow answer (CC BY-SA 4.0) may
go into GPLv3 code with its attribution. Code of unknown or proprietary origin is refused, and so is anything from a leaked,
decompiled or datamined source, and code made from it. If such material was already merged, it leaves the history before
the first push (`scrub-history --drop`).
Open: model output that closely repeats a known project's code.

## 7. A new platform
Only the platforms the project has a decision for. A request may ask for another; the owner weighs the cost of testing and
supporting it.

## 8. A claim about speed, memory, size or hardware
It carries numbers before and after from the project's own benchmark, or names the hardware. No numbers, no merge.

## 9. A security report
SECURITY.md says where it goes, and names one place: private for a project that reads strangers' input or touches a network,
public issues for a local tool. For a private report the fix ships first and the advisory follows. No response time is promised;
an answer that it was seen is.
Open: a hole reported as a public issue on a project that asks for private reports.

## 10. LLM-written issue spam
CONTRIBUTING asks reporters to say when an LLM wrote the report, and to check first that it is true. A report that cannot be
reproduced or was never checked may be closed without more.

## 11. The contributor's own private data
`release-check --rev <their commit>`, started on your own branch, finds it before the merge by its general patterns (home paths,
private addresses, mail addresses, picture metadata), and the contributor is asked to fix their commits. Their name, their time
zone and the address they sign with are theirs to show, a real one too, once they know that it stays in the history for good: a
`contributor` row in `.release-check` lets them in after the owner's yes (`README.md`, part 3). Your list of private words does
not cover other people's.
Open: whether your session may clean a contributor's commit itself.

## 12. A fork carries the project on
The GPL keeps the fork free. CLAUDE.md, DESIGN and the journals tell the fork's agent why every part is the way it is.
CONTRIBUTING asks the fork to put its own name in the credit and to keep the first block's warning. That is a request; the
licence is the only obligation.

## 13. Your time and money
Every session costs money, and there may be one person behind the project. CONTRIBUTING says so: no response time, issues may
wait, nothing is a support contract, and a pull request may be closed unreviewed.
