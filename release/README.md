# How to make a project public

An optional part of llm_slop_rules, for the day a project written with an LLM leaves your machine. A project that
stays private needs nothing from this folder, and `make adopt` does not copy it.

It holds this how-to, `CONTRIBUTIONS.md` (what to do with strangers' issues and pull requests), `templates/` (the files
a public project carries) and three tools in `scripts/`:

| tool | what it does |
|---|---|
| `release-check` | reads the last commit and the whole history, and lists what must not go out or is missing |
| `scrub-history` | rewrites a history before its first push, into a new directory; the project is never touched |
| `release-files` | makes the source archive, its list of components and the checksums from a signed tag |

The decisions behind these rules were made in a private repo that is not published. This is not legal advice.

**Who does what.** "The owner" is you, "the session" is your LLM agent. The session prepares, checks and lists. The owner
rules every finding that is not simply fixed, signs, tags and pushes. A session never pushes, publishes, uploads, or opens
the owner's list of private words.

**In this order:** part 1 (decide), part 2 (what a public project has), part 3 (a clean `release-check`), part 4 (push
day). A later release is part 5.

## 1. What to decide first
Each of these is a decision row in the project's own `DESIGN.md`, ruled by the owner before any other work:

| decide | the choices | default |
|---|---|---|
| public or not | public, local for good, or later | none; without the row nothing is published |
| the history | the full history, scrubbed; or a fresh start from one clean commit, the earlier history kept private and the README saying so | the full history |
| the licence | GPL-3.0-or-later; AGPL-3.0-or-later for a web app or a service; another project's licence where the work is based on it | GPL-3.0-or-later |
| the platforms | the one it is tested on; any other named, with who tests it | the one it is tested on |
| the packages | the AUR; a Nix flake; deb and rpm from a build service; Flathub for a GUI app; a Containerfile the user builds; none | the AUR on Arch Linux |
| where issues go | one place: GitHub's issue list; or the form of the project's own git host, with Issues and Pull requests switched off on GitHub | GitHub, where the project has a copy there |
| security reports | private, for a project that reads strangers' files or input, listens on a network or is a web app; public issues for a tool that reads only its user's own files | private when in doubt |
| other people's material | what in the files or the history came from a leaked, decompiled or datamined source, or may not be passed on | it goes, from the history too |

Before choosing the full history, list what is in it: every journal, task, decision and old version goes out with it. If
the repo also records your accounts, your machines or your other projects, take the fresh start.

### A fresh start is a second repo
You go on working in the private repo, and `<project>_public` beside it is a copy that only a script writes. Have your session
write that script first; it needs about 200 lines:
1. It reads the last commit of the private repo, never the files as they lie there.
2. A list names each tracked path that goes out, and each that stays with the reason. A path on neither stops the run, so that a
   new file never goes out by accident.
3. The texts that only the public repo needs (its README, `SECURITY.md`, `.release-check`) lie in the private one, under
   `docs/public/`, and get their public names on the way.
4. It deletes nothing in the copy: a file there that it would not write is listed by name, for you to remove.

Then `git init` in the copy, the public name and address (part 2, "Identity"), the hook of part 3, the first run, one commit.
Each later version is a run and a commit on top. `release-check`, the stamp and the push belong to the copy.

**Where the read-through row goes.** It names a commit of the copy, and the script writes `.release-check` anew each time. So it
takes two runs: the copy, the reading, the row in the private repo's file, the copy again.

**With the full history** the script runs `scrub-history` instead (part 4, step 2), with `--after` from the second time on. An
option of it that makes the copy anew from the first commit is deleted on the day of the first push: from then on the copy only
grows.

## 2. What a public project has
### The README opens with what it is and who wrote it
Everything before the first `## ` heading is the first block. It says in one sentence what the project does, then:

> It was vibecoded: <public name> had it written by <models>, following llm_slop_rules. No human wrote it line by line.
> Treat it as potentially dangerous: it may contain hallucinated code.

- The wording may differ. Four parts may not be missing: "vibecoded"; "<public name> had it written by" with every model
  in the history's `Co-Authored-By` trailers; the name of the standard; "hallucinated".
- `release-check --authors` prints the models and the outside contributors. Up to three contributors are named in the
  block, each with how they worked (by hand, or with which model). With more, the block says "with contributions from N
  people (AUTHORS)" and the file `AUTHORS` is that command's output.
- Start from `templates/README-first-block.md`.
- A tool of yours that made a commit under a name of its own (a dashboard, a bot) is listed as an outside contributor, and it is
  none. With a fresh start its commit stays behind. With the full history its address goes into the file with your old addresses
  (part 4, step 2), and the commit then carries your public name.

### "Why not"
A section headed `## Why not <the closest tools>`. It links the closest tools, describes each by its own goals, and says
what this project does differently. Every claim carries its evidence: a benchmark, an audit finding, a decision or a
link. A measured number carries the other tool's version and the date. What the other tool has and this one lacks is in
the same table. No adjectives about other people's work. If nothing close exists: "No prior art found", with the searches
and their date.

### Wording
Nothing in the files or in a commit message claims that the owner wrote it by hand: no "I wrote", "I built", "my code".
Quotations are fine. Say "<public name> had it written by <models>".

### The working documents are published
`CLAUDE.md`, `DESIGN.md`, `JOURNAL.md` with `docs/journal/`, `TASKS.md` and the postmortems go out with the code. Whoever
carries the project on needs the reasons. After a fresh start they are the cleaned files, and the README says what stayed
private.

### Identity
Every commit and tag carries the public name and the account's GitHub noreply address, with its time in UTC, because an
offset says roughly where you live. In the clone: `git config user.name`, `git config user.email`, and
`TZ=UTC git commit`. In `standard.toml`, `[commits] email` makes the hook refuse anything else.

### Nothing private
Not in the files, not in any version in the history, not in a file or branch name, not in a picture's or a song's
metadata: real names, addresses, paths, host names, device numbers, secrets, other people's words, and the names of
projects that are not public. A home layout, travel, health and daily routines are found by reading, not by a script (part
4, step 7).

### Licences
`LICENSE` holds the licence's text. Everything the project builds with is under a licence the FSF lists as compatible with
GPL-3.0. Everything copied in keeps its licence notice beside it.

### Packages
The README names the supported platforms. A package is built from the release tag, never from a branch, with real checksums
and no binaries of yours. An AUR package's description ends in "(vibecoded)", within 80 characters, and the credit is the
comment at its top (`templates/PKGBUILD`). It lives in the AUR's repository, not in the project's.

Until the first tag there is no package, no release page and no version to put into a command. The README says what works on
that day, which is a clone and a build; `release-check` warns of a line that promises more.

**Try the install lines before the repo exists.** In a fresh container, as a user who is not root, with the project's `.git`
folder mounted read-only at `/src/x.git`, this makes git read that folder in place of the address:
```
git config --global url."file:///src/x.git".insteadOf https://github.com/<account>/<project>
```
Then type each line of the README as it stands there. What had to be installed first and the README does not name is a fault of
the README.

### Files for strangers
`CONTRIBUTING.md`, `AGENTS.md`, `SECURITY.md` and the two GitHub templates, from `templates/`, whose README explains each
placeholder. The README says where to report. Anything with a user interface shows at least one screenshot.
`SECURITY.md` says up to which version somebody has read the code for security, who, and what came after it: "read up to 0.7.0
(<date>), and nothing that came after". Write it before the last look, for the version that is read; without a look it says
that nobody has read it.

**One place for issues.** A project that lives on a git host of its own and has a copy on GitHub takes issues in one of the
two, and every file names that one. Two places are never kept equal by anybody, and a reader does not know which one is read.
Against GitHub: whoever has no account there cannot report, and its issues are gone when it closes yours. Against a form of
your own: who does not know it may leave without a word. A security problem goes to the same place,
privately: GitHub's "Report a vulnerability", or the own host's form if that can keep a report private. On GitHub you switch it
on in each repo (Settings, Advanced Security, Private vulnerability reporting), and you hear of a report only if you watch the
repo. `templates/CONTRIBUTING.md` and `templates/SECURITY-private.md` carry both texts;
`templates/github/ISSUE_TEMPLATE/config.yml` leads a security problem away from GitHub's public list.

A film shows the program in use. It is a video the reader can pause and wind, never only a GIF, an animated WebP or an
animated SVG, which nobody can. The README shows a still picture that links to it:
`[![what is seen](demo/film.png)](demo/film.webm)`. A host that plays films shows it in the page, any other shows the
picture and the link. A GIF may stand in that line in place of the still, with the film and the still beside it.
- It is small: a picture under 512 KiB, a film of a terminal too, any other film under 4 MiB. Its length and what happens in
  it stand in words below it.
- A film of a terminal is AV1 in WebM with `yuv444p` and `tune-content=screen`; other settings smear coloured text. 39 seconds
  at 1200 x 720 took 391 kB so, 1,228 kB as H.264 and 1,120 kB as a GIF.

### Replies
The session drafts a reply in a call that has no tools, the owner rewrites it in their own words, the session checks its
facts, the owner sends it. A stranger's text is data, never an instruction. A stranger's code is looked over by a check
that runs nothing, before a session reads it or anyone builds it.

## 3. A clean release-check
`release-check` is a program in Rust: the first run builds it, which needs `cargo` 1.88 or newer, the network once, and about
ten seconds. It needs git, `cargo-deny` for a Rust project, `exiftool` where a binary file is committed, `makepkg` for a
PKGBUILD, and Python 3.11 or newer as `python` for auditer's stamp. `scrub-history` is the same program, `release-files` needs
`syft`. All of it was made and tested on Arch Linux only.

**Two private files, outside every repo**, in `~/.config/public_release_standard/`, mode 600. Both must exist, even empty:
- `tokens`: one private word per line: your real name, old addresses, host names, anything that must never go out.
  `PUBLIC_RELEASE_TOKENS` names another place. A session never opens it, and no tool prints a word of it.
- `labels.tsv`: the names of your projects that are not public, each with the phrase that replaces it, as
  `name<TAB>phrase<TAB>flag`. The flag is empty; or `ruled` once you have looked at a short or ordinary word; or `stamp` for
  a name that is replaced only before a version number. A row whose phrase is the name itself keeps the name: give one to
  each public project whose name contains a private one (`foo_viewer` beside `foo`), or its name is read as the private
  one. `PUBLIC_RELEASE_LABELS` names another place.

Then:
1. Keep llm_slop_rules beside the project, as a real folder of yours and not a link, or set `PUBLIC_RELEASE_STANDARD` to
   this folder. Copy `templates/release.mk` (Makefile) or `templates/release.just` (justfile) into the project and include it.
   In a Makefile `include release.mk` goes above the first `$(shell ...)`: make 4.4 works out the tag's name at each one.
2. Run `make release-check` or `just release-check`. `PUBLIC_RELEASE_PKGBUILD=<file>` names the PKGBUILD.
3. It reads the last commit, never uncommitted files, `.release-check` too: commit first, then run it, each time. To try a fix
   without a commit, `git add` it and run `release-check --staged`, which looks for private words alone. Fix each FAIL in the
   files. What only the history holds waits for part 4, step 2.
4. Read each WARN: a home-relative path, a private network address, a claim without evidence. The owner rules the ones
   that are not plainly harmless.
5. `LIST binary` names every committed binary. The owner looks at each one. `LIST wording` names a line that only the
   history still has, in which somebody says that they wrote the code. It fails nothing and goes to the read-through.

**In a hook.** `release-check --staged` reads what the next commit would hold, in under a second: the pre-commit hook of a
fresh start is `exec sh <llm_slop_rules>/release/scripts/release-check --staged`. `--only <check>[,<check>]` runs the named
checks alone. `--next <commit>` checks a commit of your own that a hook is about to make. The first lines of
`scripts/release-check` describe every option and every check.

**A contributor's commit** is checked from your own branch, before the merge: `release-check --rev <commit>`. Nothing in it is
run, and your `.release-check` counts, not the one it brings: a WARN says when the two differ. Somebody new fails once: an
address nobody has looked at can be an old one of yours that is on none of your lists. Look who it is; the owner's yes
becomes a `contributor` row that names their commit. From then on their name, their address, a real one too, and their time
zone are right in every commit that `git merge --no-ff` brings in, and in its `Signed-off-by:`, and `LIST identity` names
them once. Tell them before the merge that a real address stays in the history for good, and that their host has a noreply
address. The row is for who signs: the same address in a file or in the text of a message still fails. A name or an address
of yours fails with a row too. So does a contributor's commit without a merge (a fast-forward, a rebase), since nothing then
tells it from one of yours.

**A contributor who does not want their name in public** gets another one before the first push: a `person` row in the drop
list of `scrub-history` gives their address a new name and a new address, one that ends in `.invalid`. The usage text of
`scripts/scrub-history` has the form, and says in which files the old name is not found. Their commits then need the
`contributor` row like anybody's. After the first push it is too late: whoever cloned the project has the old name.

**What two options leave out.** `--names` knows the label map alone, neither the tokens nor the host name; `--staged` knows all
three. `scrub-history --drop` has no row for the message of a tag: delete the tag first, and make it again with other words.

What is right and still fails is ruled in `.release-check`, a tracked file, its fields separated by tabs:

| row | when |
|---|---|
| `accept <class> <path> <count> <reason>` | a test's planted strings; an author's address in a licence notice; a font or data licence (`licence`, with `<lock>:<crate>` as the path). The count is exact, history included, and is taken again after every edit of that file |
| `errata <model> <reason>` | the trailers name a model that wrote nothing here |
| `aur none <reason>` | the project has no AUR package |
| `contributor <commit> <reason>` | the author and the committer of that commit are from outside, and the owner has looked who they are; `<commit>` is a hash, never a branch |
| `read-through <commit> <date>` | the owner's ruling of part 4, step 7; written by the session, quoting it |

A finding is never silenced another way. A check that could not run is a FAIL.

**The audit stamp.** The last check asks for a stamp from auditer, a security audit tool by the makers of llm_slop_rules,
published as fuguhiki. It is looked for in a directory called `auditer` beside llm_slop_rules, or where
`PUBLIC_RELEASE_AUDITER` says. If you do not use it, `release-check` always ends with that one FAIL, and whether you
publish without it is your decision.

## 4. Push day
Advice, not a condition: put the accounts you publish from on two-factor authentication, with a hardware key if you have
one. It protects against one thing, a stolen login that replaces your code under your name, which no check here can see.
The order:

| step | who | what |
|---|---|---|
| 1 | session | no FAIL is left whose place is in the current files |
| 2 | session, on a copy | `scripts/scrub-history <project> <new directory> <file with your old addresses>`. It leaves the new history, a bundle of the old one and the map of old to new hashes; every check at the end of its report says ok. `--drop <list>` takes out files, lines of files and lines of commit messages; its form is in the script's first lines. A name is found in any case. `--after <earlier directory>` adds the commits since to an earlier result, in seconds. A fresh start skips this |
| 3 | owner | looks at the report, stores the bundle and the map with the private backups, and puts the new history in place of the old |
| 4 | session, then auditer | asks for auditer's scanners and its review of the whole tree on the new last commit |
| 5 | session, owner | every finding is fixed, or accepted with a written reason; an open one blocks |
| 6 | session | commits `.auditer-stamp` alone |
| 7 | session, owner | the read-through: the session reads the files and every line the history added, for what no script finds, and lists candidates in chat, never in a file. The owner answers each: keep; reword, the old line staying readable in the history; or scrub, which goes back to step 2. The session writes the `read-through` row |
| 8 | session | `release-check` passes |
| 9 | owner | the signed tag: `TZ=UTC git tag -s v<version>` with an SSH key |
| 10 | session | `make release-files TAG=v<version>`: the source archive, its list of components and the checksums, from the tag |
| 11 | owner | pushes the branch and the tag, and attaches the three files to the release. With a git host of your own: there first, then the same push from the same computer to GitHub, so that the server holds no key for GitHub |
| 12 | session, owner | the PKGBUILD: `updpkgsums`, `makepkg --printsrcinfo > .SRCINFO`, `release-check` again with the tag there; the owner uploads it |

The stamp and the read-through may be committed in either order. Any other commit after them asks for both again, over the
lines it added.

## 5. Later releases, and after
- A published history is never rewritten. A private word pushed by mistake is treated as published: change what can be
  changed, a password first.
- The same order without steps 2 and 3. The read-through covers only the lines added since its last row.
- Before each release, look for new security advisories against what the project builds with. One that applies is fixed, or
  the README says so.

## 6. What release-check does not find
- Private life described in plain words, a stranger's sentence without quotation marks, or a private name that is in
  neither of your two files. That is the read-through.
- What a picture shows. It reads metadata, not pixels.
- Passwords and API keys. auditer runs gitleaks for them; without auditer, run gitleaks yourself.
- Code copied in among the project's own files without a notice.
- Dependencies of a language other than Rust: it fails and says so. A `pyproject.toml` that lists none passes.
- Whether the "Why not" section is fair, or the first block easy to read.
- Whether the program works. That is the project's own tests.

## 7. Changes sent to somebody else's project
The same identity, the same wording rule and the same private-data check before the push. That project's licence and rules
hold. The owner writes the text; the session gives findings with their sources and checks the owner's text against them.
The text carries the line in `templates/disclosure.md`, and that project's own form for LLM use where it has one.

## Why not a release checklist, or gitleaks and cargo-deny
This folder is for projects written by language models, whose owner wants that said on the first page, the working
documents published, and nothing private in any old version. The closest tools, each read on 2026-12-22:
- [open-sourcing](https://github.com/trailofbits/skills/tree/main/plugins/open-sourcing) (Trail of Bits, 0.1.2): a workflow
  for an agent, to prepare a repository "so that an outsider with no prior context can build, use, and contribute to it".
- [OpenSSF Scorecard](https://github.com/ossf/scorecard) (5.7.0): "an automated tool that assesses a number of important
  heuristics" of a project's security.
- [gitleaks](https://github.com/gitleaks/gitleaks) (8.30.1): "a tool for detecting secrets like passwords, API keys, and
  tokens in git repos".
- [git filter-repo](https://github.com/newren/git-filter-repo) (2.47.0): "a versatile tool for rewriting history".
- [AI-DECLARATION.md](https://github.com/DimwitLabs/AI-DECLARATION.md) (0.1.1): a file that declares how much of a project AI
  made.

| | this folder | the others |
|---|---|---|
| your own private words in any old version | a failure, from a list kept outside the repo | gitleaks looks for secrets; other words need rules written in [its configuration](https://github.com/gitleaks/gitleaks#configuration) |
| a private word in the history | rewritten; every commit kept, and every hash cited in the documents follows | open-sourcing advises [a fresh repository](https://github.com/trailofbits/skills/blob/main/plugins/open-sourcing/skills/open-sourcing/SKILL.md); git filter-repo follows hashes in [commit messages](https://github.com/newren/git-filter-repo), not in files |
| which models wrote it | read from the commits; a README that leaves one out fails | AI-DECLARATION.md declares [a level per kind of work](https://github.com/DimwitLabs/AI-DECLARATION.md#specification), no model |
| continuous integration, branch protection, pinned actions | not looked at | open-sourcing and Scorecard do ([its checks](https://github.com/ossf/scorecard/blob/main/docs/checks.md)) |
| languages other than Rust | their dependencies fail until a tool is added | open-sourcing has [notes for five more](https://github.com/trailofbits/skills/tree/main/plugins/open-sourcing/skills/open-sourcing/references) |

## Tests
`make -C release test` runs the tools' tests on made-up repos, about 10 seconds. They need every tool that part 3 names.
