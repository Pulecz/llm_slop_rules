# templates/

The files a public project carries for strangers, next to the ones llm_slop_rules gives it for its
sessions. GPL-3.0-or-later, like the rest of this repo. Copy each to where the table says, replace
every placeholder, delete what does not apply.

| template | goes to |
|---|---|
| `CONTRIBUTING.md` | `CONTRIBUTING.md` |
| `AGENTS.md` | `AGENTS.md` |
| `SECURITY-private.md` | `SECURITY.md`, for a project that reads strangers' files or input, listens on a network or runs as a web app or service |
| `SECURITY-public.md` | `SECURITY.md`, for a tool that reads only its user's own files |
| `github/pull_request_template.md` | `.github/pull_request_template.md` |
| `github/ISSUE_TEMPLATE/bug.md` | `.github/ISSUE_TEMPLATE/bug.md` |
| `github/ISSUE_TEMPLATE/config.yml` | `.github/ISSUE_TEMPLATE/config.yml`, for a project that takes security reports privately |
| `README-first-block.md` | the top of `README.md`, and its "Why not" section |
| `PKGBUILD` | the project's AUR repository, never its own |
| `disclosure.md` | read, not copied: the line for a change sent to another project |
| `release.mk` | `release.mk`, with `include release.mk` in the Makefile, above the first `$(shell ...)` |
| `release.just` | `release.just`, with `import 'release.just'` in the justfile |

`CONTRIBUTING.md` and `SECURITY-private.md` carry two texts for where a report goes: keep one, by the decision "where
issues go" (`../README.md`, part 1). With issues on a git host of the project's own, nothing of `github/` is copied, and the
first lines of the README link the form.

The project's own `DESIGN.md` says which SECURITY variant applies and why. `make release-files
TAG=vX.Y.Z` (or `just release-files vX.Y.Z`) makes the files of a signed release.

## Placeholders
The examples are those of an image viewer called `pictool`.

| placeholder | what goes there | example |
|---|---|---|
| `<project>` | the public name | pictool |
| `<public name>` | the owner's public name: the clone's `git config user.name` | the name on every commit |
| `<models>` | every model in the history's `Co-Authored-By` trailers, full names, most commits first | Claude Opus 5.6 and Claude Fable 5.2 |
| `<public address>` | the owner's GitHub noreply address | the address on every commit |
| `<llm_slop_rules URL>` | the public repo of the standard the project follows | its address |
| `<test command>` | the command that runs the whole test suite | `just test` |
| `<bench command>` | the benchmark command; drop the item where nothing is measured | `just bench` |
| `<docs-check command>` | the standard's docs check | `just docs-check` |
| `<version command>` | how a user reads the installed version | `pictool --version` |
| `<platform details>` | what else a report needs | the GPU driver, for display problems |
| `<licence>` | the project's licence | GPL-3.0-or-later |
| `<the project's own git host>`, `<issue form URL>` | the git host of the project's own and the page of its form; drop the lines that name it where GitHub is the only place | the repo's form there |
| `<GitHub URL>` | the project on GitHub | its address |
| `<Read for security up to ... / Nobody has ...>` | keep one of the two, and change it with each look | Read for security up to 0.7.0 (2026-01-02) by fuguhiki, and nothing that came after. |
| `<reads files or input from strangers / ...>` | SECURITY-private's reason, one of the three | reads image files from anywhere |

## Worked example
`pictool` opens images from anywhere, so it takes `SECURITY-private.md` and asks for private
reports. Its justfile adds `import 'release.just'` and gets `just release-check`. Its
CONTRIBUTING.md fills `<test command>` with `just test` and `<bench command>` with `just bench`,
and its AGENTS.md points Codex or Gemini CLI at the same CLAUDE.md its Claude sessions read.
