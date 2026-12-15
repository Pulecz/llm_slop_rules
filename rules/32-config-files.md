# Rule 32: a human-edited config file has a chosen format, and rules whatever it is

TOML is recommended, not required; the repo's choice is a `D-nnn` with its case against. Whatever the
format:
- It takes comments. Plain JSON does not: it is for machine exchange and state files.
- It parses strictly: an unknown key, a wrong type or a duplicate key stops the program at start with the
  file, the line and the key (rule 8).
- A seeded or `.example` template is the defaults reference: every setting at its default and commented
  out, `##` before an explanation and `# ` before a setting (deleting those two characters turns it on),
  said in the file's first lines, with a test that turns them all on and gets exactly the program's
  defaults.
- It is ASCII (rule 11).

In TOML a `[section]` holds one feature. A record (a rule, an entry, a preset: their number and order are
the user's) is an `[x.NAME]` block, NAME used once in its file, read in file order by a parser that keeps
it, and a test with names out of alphabetical order proves it; a program may still read the older `[[x]]`
list, one form a file, and writes or seeds only `[x.NAME]`. YAML is not used for a file the repo owns and
people edit; where an outside tool requires it, it follows the YAML 1.2 core schema, with every value quoted
that is not plainly a number or a boolean. No check reads this rule: nothing tells a human-edited config from
data.

## Why
Config is where the human and the program meet. A format with no comments, a parser that guesses,
or a template whose prose and settings look alike each costs the human an evening.

## What happened
- 2026-11-15: a project's seeded config of more than 500 lines marked prose and settings both with
  `#`.
- 2026-11-21: the same project asked for records as `[entry.item1]` instead of `[[entry]]`.
- 2026-11-22: ruled by the owner on a measurement: one list of traps run through 26 parsers;
  PyYAML returned 11 silently wrong values, a YAML 1.2 parser 6, twelve parsers (TOML among them)
  none.

## How it is checked
No check: nothing tells a human-edited config from data. This kit's own `standard.toml` follows the
rule.

## Feedback so far
Helped in 8 projects, hurt in 1, never applied in 32 (2026-12-08).
