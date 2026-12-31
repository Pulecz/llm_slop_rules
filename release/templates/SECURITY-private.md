# Security policy

<project> <reads files or input from strangers / listens on a network / runs as a web app>,
so a vulnerability in it can hurt someone who only opened a file or a page. Report one privately
first; the fix ships, then the details are published.

## How to report
<!-- One place, so that none is overlooked: the one where the issues go. The second item only where
     that host's form can keep a report private. -->
- On GitHub: the Security tab, "Report a vulnerability" (<GitHub URL>/security/advisories/new).
- With the form on <the project's own git host>: <issue form URL>. Choose the private report; it is
  encrypted when it arrives and is never published.

Include what you found, how to reproduce it (a file or a request that triggers it), and which
version (`<version command>`).

## What happens next
- A reply that the report was seen; no fix time is promised. The code was vibecoded and may be
  dangerous by design (see the README's first block).
- The fix ships with a commit message that does not carry the recipe; a release follows.
- About a week after the release the details are published as an advisory, crediting you unless
  you ask not to be named.

<Read for security up to <version> (<date>) by <who, or which tool>, and nothing that came after. / Nobody has read this code
for security yet.>

Please do not publish the details before the advisory, or 90 days after your report, whichever
comes first.
