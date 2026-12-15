# Rule 40: a rewrite starts at an entry gate

Trial. When the owner rules that a prototype the session wrote is rewritten, the rewrite carries
`REWRITE.md` (`templates/REWRITE.md` of llm_slop_rules), and none of its code is written before the
gate in it closes: the prototype tagged `<name>-prototype-final`; a POSTMORTEM entry naming why it is rewritten; the
rewrite-or-refactor questions answered in a `D-nnn` (does the structure provably block the features, is the
prototype small, how many fixes its history holds, does the owner use it daily, is DESIGN complete, more
than six weeks of part-time work, is the cost of one more change rising, does one failure keep coming back);
the language and where the rewrite lives each a `D-nnn`; the v1 feature list ruled by the owner. The
standard never picks the scope, and no gate may be one only a rewrite can pass. Every fix, bug, race,
regression and revert commit of the prototype is a pitfall line, later covered by a test or ruled not
applicable; a module is ported only on evidence (no field bugs, its own tests, a sane size), and the rest is
written fresh. The first feature is the smallest slice through every layer that the owner can run by hand,
before any foundation (plugins, undo, i18n). The prototype's docs stay behind and are read through its tag.
Each milestone appends a size report led by the largest functions and the hub files (the file the most code
commits touch, which may not be the largest; the dispatcher, event loop and renderer); a file past three
times the prototype's median or a function past 100 lines gets a sentence of justification, and a feature
owns its dialogs while central files only route. A change is reviewed by a second session or the owner,
never by its writer; v1.0.0 waits for a feature freeze, the owner's daily use and one other person's real
task.

## Why
An agent extends whatever pattern is already there, so a prototype's size gathers in a few hub
functions, and a rewrite that only reads the spec loses the fixes its history holds. A rewrite
also dies of paperwork when its process asks for more than a slice.

## What happened
- 2026-06-16: a rewrite under a heavier first method (a generated constitution, requirements per
  feature, a walkthrough per dependency) had written 13.9k lines of docs and 4.7k lines of code in
  four weeks, and stalled before its first slice worked.
- 2026-09-24: a 71k-line prototype measured against Midnight Commander: each feature's own files
  were no larger than mc's, but 28% of its copy and move code sat in central files against mc's
  2%, one dispatch function had grown to 4,988 lines, and 80% of its commits touched one file.
  An engine that went through many fix rounds was 1.5 times a fresh one written from the fixed
  behaviour.
- 2026-12-15: the same prototype's largest file had become another one, touched by 51% of its code
  commits, while the old hub still took 55%; two other agent-built apps put 64% and 34% through one
  file, three controls in Go and Python 22 to 34%. The hub is the file the most commits touch.

## How it is checked
Not by `docs-check` yet: `REWRITE.md`'s checklist is the gate, read by the session and the human.
A trial rule until the projects now rewriting report how it worked.

## Feedback so far
New in 2.27.0; no reports yet.
