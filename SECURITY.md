# Security policy

llm_slop_rules reads its user's own files and never touches a network by itself. It does read other projects on the same
PC, and `release-check` reads commits from strangers, so a crafted file, name or commit is what a report is most likely
about.

## How to report
Privately, with the form at https://git.pulec.foo/llm_slop_rules/issue-new.html: choose the private report. It is encrypted
when it arrives and is never published. No account is needed. Please open no public issue for it.

Include what you found, how to reproduce it (a file, a name or a commit that triggers it), and which version (`cat VERSION`
in your clone, or the `Standard:` line of your CLAUDE.md).

## What happens next
- A reply that the report was seen; no fix time is promised. The code was vibecoded and may be dangerous by design (see the
  README's first block).
- The fix ships with a commit message that does not carry the recipe; a release follows, and its CHANGELOG entry names the
  hole under "Security", crediting you unless you ask not to be named.

Please do not publish the details before that release, or 90 days after your report, whichever comes first.
