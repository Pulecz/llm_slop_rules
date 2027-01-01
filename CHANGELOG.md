# Changelog

Versions follow the private standard this repo is cut from (DESIGN D-004); an entry here says
what the public cut of that version holds.

## [2.44.2] - 2027-01-01
### Security
Found by auditer (published as fuguhiki) in a read of 2.44.1 by hand and with its paid look; each repair with a test.
- `release-check` asks who can write beside its program before each start, not only before a build. A program that is newer
  than its source was started without a question, so in a kit whose `release-check/target/` is open to a group somebody else's
  ran with your rights. The folder of the standard's check script, which it starts too, is asked about the same way, and a
  build leaves nothing open, whatever the umask.
- `make hook` and `make upgrade` no longer follow a `.git` that is no folder into another repo. A link is refused. A `.git`
  file counts when the git folder lies in the project, or names it back, as a worktree's and a submodule's do. Before, a
  project that came with such a file had the hooks of the repo beside it written.
- auditer's folder in the old place, `git config standard.auditer`, is read from your own git settings alone: a project's
  `.git/config` could name one, and the commit hook started a program there.
- In `release-check` a submodule with the id of a file no longer answers for it, which hid a README's warnings; a link in the
  commit that leads out of it is not followed by cargo; the lines of pictures are counted once; one answer is kept for a
  content and not for each of its names, and after a hundred documents the others are a number; a tag that many names lead to
  is read once.
- `make start` says how many of the letters after the twentieth git holds: those came with a commit and are not to be followed.
- Of two `Standard:` lines the first counts, in `make status`, `make handoff` and `make upgrade`; a repo with two fell out of
  the list of those that are behind.
### Asked of adopters
- "not started: others can write to X": shut the kit's folder once, with the command it names.
- "does not name this project back" from `make hook`: only a git folder kept elsewhere, or a worktree that was moved. The line
  says what to type.

## [2.44.1] - 2026-12-31
### Security
Found by auditer (published as fuguhiki) in a read of 2.44.0 by hand, two MEDIUM and eight LOW causes, and by a look for the
same mistakes elsewhere; each repair with a test.
- The kit's folder is looked at whole before its programs start. A project's `make release-check`, `make release-files`, the
  plan-progress mod and `make handoff` asked only whether others can write to the kit's top folder; whoever had shut that one
  and left a folder or a file below open to a group was let through. Now the first open file or folder is named, with the
  command that shuts it. On macOS an access list that lets somebody in is seen too.
- The commit hook is written into the project's own `.git` alone. A project's git settings could name another folder as its own,
  and a file in its `.git` another repo, and `make hook` wrote there.
- What is no plain file is never opened: a document, a benchmark page, the results of a spike or a letter that leads to a pipe
  or a device kept the check, `make status` and `make handoff` waiting for ever. A document of the standard like that fails now.
- A failure of check 5b names the first document and the number of the others; with 2,000 documents and as many ids it wrote
  400 MB. Many documents, letters, requests, spikes and long lists in `standard.toml` no longer keep docs-check busy.
- `release-check` reads each content once, with one git process, however many names it has, and each tag once. A tree of a few
  kilobytes that names one file a million times kept it busy for an hour.
- `make upgrade` joins a setting that goes on over many lines once, and leaves one over 10,000 bytes where it is, by name.
### Changed
- A waiting row that stands between two cycles is no longer called part of one: "is in a cycle of waits on, or between two".
- `release/README.md`: a signed tag is made with `TZ=UTC`, as a commit is, or `release-check` refuses its offset.
- The first page names the mirror in one line (D-048).
### Asked of adopters
- "others can write to X": shut the kit's folder once, with the command it names (`chmod -R go-w <kit>`).

## [2.44.0] - 2026-12-31
### Security
Found by auditer (published as fuguhiki) in a read of 2.43.6 by hand: one LOW cause, each part of its repair with a test.
- Many short items in a branch no longer keep docs-check busy for minutes, and with it the commit hook. It started a program for
  each cited id (D, B, W, a spike, a journal page) and up to nine for each finished row of TASKS; now it compares two lists in
  one go. 20,000 of each take 3 s.
- A wait on an item that never was is named beside a long list too. From 128 KB on the list of ids did not fit into an
  argument, awk did not start, and the check passed without having looked.
- A Claude settings file of a megabyte in one line is read once. A line over 10,000 bytes there is read whole by checks 11 and
  22, the lists of refused commands in it too; elsewhere they pass over those lists as before.
### Added
- `release-check` warns of a README that promises, before the first tag, the project's own package, its release page or a
  version to fill in, and of a table that a tool wrapped into text.
- `release/README.md` says how a fresh public copy is made and kept, where its read-through row goes, what a tool is that made a
  commit under a name of its own, and how to try the install lines before the repo exists. `SECURITY.md` says up to which
  version somebody has read the code.
### Changed
- The first page says what this is, in plain words, with the linked projects at the top; the table of the rules is in
  `rules/README.md` (D-047).
### Asked of adopters
- Nothing.

## [2.43.6] - 2026-12-31
### Security
Found by auditer (published as fuguhiki) in a read of 2.43.5 by hand: one LOW cause, each part of its repair with a test.
- A very long line that a branch brings no longer keeps docs-check busy for minutes, and with it the commit hook. The checks go
  over each line of the standard's documents many times, and some took the square of its length: with macOS's awk and gawk
  before 5.4 where a run of blanks stood in it, with every awk where it quoted somebody saying "I built" (check 13). A line over
  10,000 bytes in DESIGN, TASKS, TODO_human, JOURNAL, POSTMORTEM, CLAUDE, a RESEARCH page, a journal page or a page in `spikes/`
  ends the run now with its file and number, and in `standard.toml` it is an error. Your other files may have such lines.
- The other places read a line once: blanks at the end of a cell, the name in a Makefile's line (check 24), a span between
  backticks and a command that goes on over many lines (check 22), and the old variables that `make upgrade` moves.
### Asked of adopters
- "a line of N bytes, over 10000: break it up": a row of TASKS that long is more than one result; split it (rule 30).

## [2.43.5] - 2026-12-31
### Security
Found by auditer (published as fuguhiki) in a read of 2.43.4 by hand: two LOW causes. Each has a test and a commit of its own.
- `make release-files TAG=...` takes the tag as typed in a project that includes `standard.mk` before `release.mk` as well. make
  4.4 worked out what stands in it while it read the first of the two.
- The note about a command above the includes (check 24) reads a Makefile once, whatever is in it. One of a megabyte, written
  for it, kept the check busy for minutes, and the check runs in the commit hook. Over a megabyte it says that it did not read
  the file.
### Changed
- The same note sees a name whose value runs a command also inside `$(call ...)` and with an ending replaced (`$(NAME:a=b)`).
### Asked of adopters
- Nothing.

## [2.43.4] - 2026-12-30
### Security
Found by auditer (published as fuguhiki) in a read of 2.43.3 by hand: five LOW causes. Each has a test and a commit of its own.
- A project entered over a link: the folder above the real one is asked, as find and the start of a program take it.
- The group of your own name counts as somebody else when somebody else is in it, by its list or as a first group. So does an
  access list that lets others write.
- `include standard.mk` and `include release.mk` go above the first `$(shell ...)`. The pages and `make adopt` say so now, and
  docs-check has a note (check 24) that names the line.
- `make adopt` prints the default goal of the project's Makefile as it stands there.
- `make hook` writes no file through a link that came with a project's `.git` folder.
### Fixed
- `.tooling-sums` has the lines of 2.43.2 again: an upgrade from it took untouched files for edited ones and stopped.
### Asked of adopters
- A note "runs a command in line N, above `include standard.mk`": move the include above that line. Your first target stays
  the default.
- "is not used: ... others can write to it", and you are alone on the PC: somebody else is in your group (`getent group`), or
  the folder has an access list (`getfacl`). `chmod g-w` on the folder ends both.
- With the plan-progress mod: start Claude Code again after the upgrade.

## [2.43.3] - 2026-12-30
### Security
Found by auditer (published as fuguhiki) in its seventh look: seven causes, and an eighth place that a new test found. Each has
a test and a commit of its own, and nothing else is in this version.
- `release-check` builds nothing below a folder where others can write, and names the folder. cargo obeys a settings file in
  every folder above the source, and in `/tmp` anybody can put one (MEDIUM).
- A folder beside your checkout that you did not name: a group that can write to it counts as somebody else now, the folders
  above it are asked too, and one that is not there is not found. The group of your own name is yours.
- `make release-files TAG=...` in the repo itself takes the name as it is written.
- docs-check never waits for a pipe or a link to a device, and no `.ts` file goes for a video by its bytes.
- The plan-progress mod (0.13.3) guards the plan under any name a link gives it.
### Asked of adopters
- Videos that end in `.ts`: docs-check fails them for their zero bytes now. Put their names on `[checks] skip`.
- A Makefile with a `$(shell ...)`: `include standard.mk` and `include release.mk` go above the first one.
- `release-check` says "not built": move the checkout into a folder of your own, or run the `cargo` line that it prints.
- With the plan-progress mod: start Claude Code again after the upgrade.

## [2.43.2] - 2026-12-30
### Security
Found by auditer (published as fuguhiki) in its sixth look, eleven causes, each with a test. Nothing else is in this version.
- docs-check: no `.gitattributes` of a branch and no zero byte hides a text from a check. A zero byte in code or in a markdown
  file fails, in a letter that git does not track and in a text with another ending it is a note. A `.ts` file that goes for a
  video is named. An escape written raw into a script is a note.
- A folder beside your checkout that you did not name has to be a real one of yours: for `release-check`, `make handoff`,
  `release.mk`, `release.just` and the plan-progress mod.
- The plan-progress mod: an agent writes over your plan only after it has read all of it, in one piece or page after page.
  Another spelling of the plan's path has the same guard.
- `scrub-history`: an earlier result counts only when the same version made it, and with a `person` row a tag or commit in an
  encoding that could hide a name stops the run.
- `make handoff-done` over a link into the repo keeps the letter when git gives no answer.
### Asked of adopters
- docs-check may name a file with a zero byte in it. Take the byte out, or put a fixture on `[checks] skip`.
- `release.mk` with a link at `../llm_slop_rules`: name the folder in `PUBLIC_RELEASE_STANDARD`.
- With the plan-progress mod: start Claude Code again after the upgrade.

## [2.43.1] - 2026-12-30
### Security
Found by auditer (published as fuguhiki) in its fifth look, eleven causes, each with a test. Nothing else is in this version.
- The plan-progress mod: a line that you write into the plan while an agent works on it is never written over. After a tick of
  the agent it counted as read. Now the agent has to read the whole plan before it can write it again.
- `make start`: a line break in a file's name could begin a line that looks like ours, also when Debian's `sh` made it out of
  the characters `\n`. No script here has an `echo` with a value in it any more, and the self-test looks for the next one.
- `make settings` and the git hook print what a `standard.toml` holds without the characters that steer a terminal.
- A folder on `[checks] skip` no longer hides the journal, a spike or another file of the standard in it.
- `make handoff-done` keeps the letter when git gives no answer.
- The note on characters that do not show knows more of them, and a branch cannot keep a file from it with `.gitattributes`.
- `scrub-history`: the old name of a `person` row is found in UTF-16, over a wrapped line and inside a tag, and a commit in
  another encoding than UTF-8 stops the run.
### Asked of adopters
- A git hook written by hand: take the lines of `hook_text` in `scripts/check-standard.sh` again. `make upgrade` renews its own.
- With a folder on `[checks] skip`: docs-check may name lines in the journal there now.
- With the plan-progress mod: start Claude Code again after the upgrade.

## [2.43.0] - 2026-12-30
The first version that somebody else set up on a fresh computer, and what they met is repaired.
### Security
Found by auditer (published as fuguhiki); each has a test.
- `make start`: an item of your queue with a control character in it could begin a line that looks like ours.
- `release-check`: a tag called like the digits of a record cannot say any more which commit the record means.
### Added
- The plan-progress mod writes a plan again by itself when Claude Code refuses the first try because the agent had changed the
  file with a command. It refuses to show you an old plan for approval. Below the prompt stand the tokens of the conversation,
  how far it is to the next compaction, and your limits.
- Rule 18: at the end of a plan the closing block says whether you can type `/clear` without losing anything.
- Rule 31: you see a page, a report or a picture that a tool makes before the agent chooses the tool.
- Light: from ten decisions on, `make start` asks once whether your project has outgrown it.
- `scrub-history`: a `person` row gives a contributor another name and address before the first push (D-045).
- The questionnaire asks once whether the agent may push without asking. No is the default.
### Changed
- Light's block has three more sentences: on ticking a plan, on looking for existing tools, and on when to clear.
- An item `- H-1` in plain letters is read. It was on no list, and what waits on it counted as free.
- `make adopt PROFILE=light` names every file it writes.
- `release-check`: `icon@2x.png` is no mail address.
- Every link leads to GitHub (D-043), and two helpers are offered at the start (D-044).
- Rule 26: the calibration is 0.36 for Opus 5.6, over 2847 steps.
### Asked of adopters
- Nothing. With the plan-progress mod: start Claude Code again after the upgrade.

## [2.42.0] - 2026-12-25
### Security
Found by auditer (published as fuguhiki) in its fourth look at this repo, twelve points with six causes; each cause has a test.
- docs-check, `make start` and the names of files use one list of characters that do not show; each had its own, and some let a
  few through. Everything docs-check prints leaves through one filter, so a file's name or a table cell steers no terminal.
- A file's name with a line break in it could write a line into `make start`'s list of handoffs.
- `release-check`: a tag called like the digits of a `contributor` or `read-through` row led it to another commit.
- `release-check` and `scrub-history` have limits on what they unpack and how many paths they hold.
- The plan-progress mod's git calls fetch nothing and answer for this repo alone.
### Added
- Rule 26: a check that nobody asked for runs only when it ends within two minutes; a longer one is one line in chat.
- Rule 27 covers quotes: quotation marks and "you said" only for words you wrote (D-042).
- Rule 35: a command that can wait for a mirror or a download has a time limit near what it should take.
- The plan-progress mod says when a step passes twice its estimate, when a command starts a container no step names, and every
  ten minutes on a step without an estimate.
### Changed
- docs-check reads 13 more languages for characters outside ASCII, and fails on hidden characters in markdown that it did not
  know.
- docs-check prints on standard output alone.
- `make upgrade PROFILE=light` works from any older version in one command and leaves every line that you wrote or changed.
- `make start` prints open questions and the items of your queue whole.
- `make handoff-done` keeps a letter while its work is in no commit.
- The light version's block names the 128 columns, and how a letter is sent and closed.
- Rule 26: the calibration is 0.39 for Opus 5.6, over 1677 steps.
### Asked of adopters
- docs-check fails on something new: take the character out, or name the file in `[code] unicode_files` or `[checks] skip`.
- A script that reads docs-check's failures from standard error: read standard output.

## [2.41.0] - 2026-12-25
### Security
Found by auditer (published as fuguhiki) in its third look at this repo, 15 points, two of them heavy; each has a test.
Upgrade soon if you run 2.40.0.
- `make start` could announce a handoff that a branch had brought along as work to do. Only a file that git clearly does not
  track is announced.
- A command that `make handoff` printed could run what somebody had written into a folder's name. `make adopt` and
  `make upgrade` refuse such a folder.
- The commit hooks are written only inside your repository or its git folder, never into a folder that others use too.
- `scrub-history` stops at folders that hold each other without end, and `release-check` at one object over 1 GB.
- The plan-progress mod no longer calls `git status`, which starts the filters that a repository's settings name.
### Added
- `.release-check` takes a row `contributor <commit> <reason>`: somebody new in a merged branch fails once, until you have
  looked who it is (D-040).
- `release/`: one place for issues, one private place for security reports, both texts in the templates (D-039).
- The plan line names the step that is worked on, and one that was left open as waiting. `- [>]` marks a step out of order.
### Changed
- Issues of this repo go to GitHub, security reports to the private form that `SECURITY.md` names.
- Rule 26: the calibration is 0.40 for Opus 5.6, over 1506 steps.
### Fixed
- The light version's hook refused a commit and did not say why.
### Asked of adopters
- Run `make upgrade`. Until then, see whether git tracks a `*_handoff.md` before your agent follows it.
- `make hook` says that the hooks folder "is outside it, so nothing was written there": unset `core.hooksPath` for this
  repo, or merge the lines by hand.

## [2.40.0] - 2026-12-25
### Added
- **A light version** beside the full one (D-037): `make adopt PROFILE=light`. One block of 25 lines, the checks of 13 rules,
  nothing to fill in, an upgrade without a session. `make upgrade PROFILE=light` or `PROFILE=code` switches a project.
- README "What it costs, measured": both versions against plain Claude Code and two other ways, with what each does badly.
- `make start` prints where a project stands: decisions, open questions, open work, your queue, the journal's pages.
- `release-check`: a contributor's commit passes with the contributor's own name and time zone once a merge brought it in, and
  is listed. Your own name or an old address of yours still fails there (D-038).
### Changed
- Rule 4: a command handed over carries the real value; an example is never in the block one pastes.
- Rule 26: the calibration counts the model in use, and names it: 0.38 for Opus 5.6, where all models together gave 0.14.
### Security
Found by auditer (published as fuguhiki) in its second look at this repo, 25 points; 22 of the fixes have a test.
- `make upgrade` went on after a failed copy and could start the other project's own script. It stops, and never starts one.
- The commit hooks let everything through when a branch had deleted the check script. They refuse now.
- `release-files` took a tag for signed when any key of a PGP keyring had signed it, or when an old signed tag got a new name.
- `release-check` reads every header of a tag, what follows a zero byte in a message, and files that only look like UTF-16; a
  commit that lists more files than memory holds is refused.
- `scrub-history` refuses a tag with a signature of a kind it does not know, and prints no old name of a tag.
- Characters that do not show are refused in file names and printed as `?`, from one list for every tool.
### Asked of adopters
- Run `make upgrade`, then `make hook` if you skipped it before. A file whose name holds a character that does not show fails
  `docs-check`: rename it.

## [2.39.0] - 2026-12-24
### Security
Found by auditer (published as fuguhiki) in its review of this repo; each fix has a test. Upgrade soon.
- The commit hook ran whatever check script a branch brought along. It starts only the scripts it was installed for;
  `make hook` accepts a change after you have read it.
- `docs-check`: a journal page's file name could hold a command that then ran; names with unusual characters hid files from
  four checks; a handoff that git tracks fails.
- `make handoff-done` and the release targets ran a command written into a name or a tag.
- `release-check` runs nothing of the project it checks, takes its rulings from the commit you stand on, and reads places it
  had passed over: merges, replaced objects, tags of tags, UTF-16, the bytes of binaries.
- `make adopt` and `make upgrade` follow no link out of the project. `scrub-history`'s output is readable by you alone.
### Changed
- `scrub-history` is part of the `release-check` program (D-036): the same result, 16 times faster, names found in any case.
- Rule 35: a test in a loop and several runs at once count as heavy runs. `[tmpfs] note_over` is a percent of the memory.
- Rule 45: a yes that names a repository holds for every session started there until this one ends.
- Rule 22: output over 100 MB goes to a disk. Code blocks are free of the width check.
- The last line of `make progress` names what is open outside the total.
### Added
- `make memory-cap` prints an optional memory cap for the agent's sessions on your machine; it writes nothing.
- `scrub-history --after <earlier output>` adds only the new commits. `release-check --next <commit>` for a hook.
### Asked of adopters
- Run `make upgrade`. A hook you wrote yourself is named and left alone: look at it.
- A `note_over` in percent under `[tmpfs]`: halve it. `release.mk` or `release.just`: copy the new one from
  `release/templates/`. A handoff that git tracks: `git rm --cached` it.

## [2.38.0] - 2026-12-23
### Changed
- `release-check` is one program in Rust, in `release/release-check/` (D-035). It is called as before and prints the same
  lines, 30 to 100 times faster. The first run builds it: that needs `cargo` 1.88 or newer and the network once.
### Added
- `release-check --staged` for a pre-commit hook, `--only <check>[,<check>]` and `--rev <commit>`.
- `release-check` fails when a setting that changes the project's checks stands only in your own file of settings, lists a claim
  "I wrote this" that only the history still has, and warns about a GIF in a README that links to no film.
- `release/README.md` says how a README shows a film. `scrub-history --drop` can take out one line of a commit message.
### Asked of adopters
- Nothing, unless you use `release/`: install `cargo`. A script that reads the line `wording:` finds a number more in it.

## [2.37.0] - 2026-12-23
### Changed
- Rule 33: a file is read with the agent's own file tool, never printed by a shell command, and a command prints about 20
  lines at most, no longer 100. The line in CLAUDE.md on the rule texts no longer prints them.
- Rule 37: a script that puts a stranger's text into a `claude -p` prompt sets `CLAUDE_CODE_DISABLE_ATTACHMENTS=1`, since an
  `@path` in the prompt sends that file along.
- Rules 26 and 45: the start of another agent session is asked before the plan begins, as a question that quotes the
  command, and no longer in the middle of it (D-034). A run that needs the PC free still asks when it starts.
- `release/README.md`: hardware keys are advice, no longer a condition of the first push.
### Fixed
- `release-check` and `scrub-history`: a public name that begins with a private one (`foo_viewer` beside `foo`) was read as the
  private one, and `scrub-history` would have misspelt it in the whole new history. List each such public project in
  `labels.tsv` with its own name as the phrase.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md`. In CLAUDE.md, the bracket that prints a rule with `sed -n` becomes: (`grep -n
  'rule:N -->' docs/rules.md` says where; open it there, never print it).
- `git grep -n -e 'claude -p' -e 'claude --print'`: a script whose prompt can hold a stranger's text sets the switch of rule 37.

## [2.36.0] - 2026-12-22
### Added
- `release/`, optional: how to make a project public, the files a public project carries, and three tools (`release-check`,
  `scrub-history`, `release-files`). The questionnaire asks whether the project will be public; `make adopt` never copies it
  (D-031).
- `docs-check` notes a TASKS row that waits on the human in words and names no `H-n`, and a spike's `RUN.md` that speaks of
  an idle machine without the new line `Needs the PC free:` (in `templates/spike-RUN.md`).
### Changed
- Rule 45: two actions need the human's yes at the moment they start, a plan that lists them not being enough (D-032):
  starting another agent session, and a run whose result other work would spoil or that loads the PC for over 30 minutes.
  Rule 26: the plan marks such a step as one that will ask.
- Rule 41: a complaint is not a stop. Only the word stop, or a plain order to end that thing, ends what is running.
- Rule 30: a row that waits on the human names the `H-n` that asks them, or the event that will make it.
- Texts that named a private repo of release rules say `release/` or `release-check`. auditer is published as fuguhiki;
  bench_kit is released beside this repo.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md` and the checks. In CLAUDE.md, beside the stamp, only rule 26's calibration
  figures differ.
- `TASKS.md`: a row the new note names gets its `H-n` in `TODO_human.md`, or the event that will make it.

## [2.35.0] - 2026-12-22
### Added
- Rule 45, on trial: a hard-to-undo action (a rename, delete, push, publish, send or install) runs only on the human's yes
  to that action: a question that asks just that, or an approved plan's own step naming the target (D-030).
- `make upgrade` prints the diff command for the template text merged by hand, ending at what it installed.
- The systems the kit supports: Arch, Debian and Ubuntu, Fedora, Alpine, macOS (D-029).
### Changed
- Rule 38, new title: a walkthrough is the human's to ask for, and never repeats what the agent tested. New status
  `dropped YYYY-MM-DD (D-nnn)`, which `make progress` leaves out.
- Rule 29: the agent never decides the human's open questions by itself.
- Rule 4: a step that waits on the agent's own run is printed only once it has ended; a long run on the human's hardware is
  started and stopped on their word; a command handed over carries no heredoc. Rule 18 prints only the steps they can do
  now.
- Rule 22: `${v:?}` in patterns and paths, no pipe over a gate's exit status, no window opened by a probe.
- Rule 33: at most about 100 lines of command output in the chat.
- Rule 41: the heredoc ban's reason is counted: 26 of 41,080 refused, against 9 of 167,549 other commands.
- Rule 21: the agent deletes a done item; the template's header said the human does.
- Rule 19 points at rule 45; rule 35 says what a run does where there is no systemd.
### Fixed
- The README's table and the questionnaire name rule 43, in since 2.33.0: both said 42 rules while adopt installed 43.
- `make handoff-done` removes an upgrade handoff after `make upgrade` appended its note.
- A project that upgraded between two releases upgrades again without a hand merge.
- `docs-check` without rule 25 left two temporary files at every run.
- `make status` without `fd` follows a PLAYGROUND that is a symlink.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md`. In CLAUDE.md, by hand from the diff command it prints: rule 38's new line and
  rule 45's.
- `TODO_human.md`: take the template's header, and let the agent delete the done items. `DESIGN.md`: a `W-n` nobody asked
  for becomes `dropped YYYY-MM-DD (D-nnn)`.

## [2.34.0] - 2026-12-15
### Added
- A handoff may carry its own line `Urgency: this week | this month | whenever` (absent means whenever); the
  receiver's priority orders its queue, the sooner winning. The upgrade and adoption handoffs say `whenever`.
### Changed
- Rule 35, memory (D-027): the human starts the session inside one memory cap, so an ad-hoc command needs no cap
  of its own; a data run, suite, build or benchmark still states its own, and only a data run measures its peak on
  a small input first. The human asked whether the memory rules had grown "a bit crazily pedantic".
- Rule 43: a blocker goes to the human as a question, its decisive line quoted with what the session knows of the
  human's own tools; no diagnosis, fix or workaround runs unless asked.
- Rule 40: the size report's hub is the file the most code commits touch, which may not be the largest;
  `templates/REWRITE.md`'s metric row follows.
- Rule 39's reason no longer says whose server it was.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md` with the new texts of rules 35, 39, 40 and 43. Rule 35: start each
  session inside one memory cap, for example `alias claude='systemd-run --user --scope --quiet -p MemoryMax=40G -p
  MemorySwapMax=0 claude'`, the size yours. A `REWRITE.md` in progress uses the new hub row at its next size report.

## [2.33.0] - 2026-12-15
### Added
- Rule 43, on trial: a blocked task stops at the blocker, and a reported owner item stops the turn (D-026). Two
  adopters' sessions went on alone: one cloned and rebuilt a tool the human was fixing, one edited eight files
  right after a walkthrough.
- `[checks] not_ids` in standard.toml: strings shaped like a benchmark or walkthrough id that are none, such as a
  product name; docs-check does not read them as ids.
### Changed
- Rule 4: a step handed to the human has one format: `Step N of M`, the action first, the literal text alone in a
  fenced block, `you should see:`, the steps it depends on named, never a pointer into a file.
- Rule 19: a write an approved plan's step names is that write's yes; it is asked again only when it changed.
- Rule 22: a session with no scratchpad makes one with `mktemp -d` outside the repo.
- Rule 26: a choice that changes what a user sees, types or receives is asked before approval, with a
  recommendation; the human's rule is restated before its edge cases.
- Upgrade step 2: a rule line in CLAUDE.md that `docs/rules.md` does not carry is the project's own and stays.
- The upgrade handoff names the CHANGELOG by path, copies only what it asks, and cuts each step with nothing to do
  in the repo to one line saying why.
### Fixed
- docs-check reads a markdown file whose name has a space as one file.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md`. In CLAUDE.md, by hand from `git diff v2.32.0 v2.33.0 --
  templates/CLAUDE.md`: rule 43's line. A product name docs-check reads as an id goes into `[checks] not_ids`.

## [2.32.0] - 2026-12-15
### Added
- `make handoff-done FILE=<name> SHA=<sha256>` (`just handoff-done <name> <sha256>`) removes an applied handoff
  only while its sha256 is the one taken at the read it was applied from, and keeps it otherwise (D-025). Rule 24
  says a handoff is applied only from a read of the file on disk made right before applying it: a session
  continued after a compaction applied a stale copy of a rewritten handoff and removed the file.
### Changed
- Each rule's text is one block of `templates/rules.md`, merged from the old block and the page (D-025); a page's
  text above `## Why` is written from it, and `docs/rules.md` in an adopting repo carries the same text. Rule 41's
  title counts a call refused by an automated check too.
### Asked of adopters
- `make upgrade` rewrites `docs/rules.md` (an edited one is refused; `FORCE=1` overwrites). In CLAUDE.md, by hand
  from `git diff v2.31.0 v2.32.0 -- templates/CLAUDE.md`: the new-session line, the Compact instructions'
  snapshot sentence, rule 41's line. Remove a handoff with `make handoff-done` from now on.

## [2.31.0] - 2026-12-15
### Fixed
- The kit runs on macOS's userland (D-024), from an outside contributor's patch series:
  - docs-check's awk programs parse under the one-true-awk, macOS's `/usr/bin/awk`; byte reads run under
    `LC_ALL=C`, since BSD `tr` stopped at "Illegal byte sequence".
  - adopt and upgrade edit through a temp file, not `sed -i`; upgrade says the stamp is bumped only once it reads
    so.
  - commit-msg reads `git diff --numstat -z`, so a renamed markdown file, or one with a space in its path, no
    longer counts as code.
  - migrate-settings reads `Makefile` and `makefile` once on a case-insensitive disk; status takes BSD `stat` and
    `wc`, and a folder reached through a symlink.
- `make upgrade` passes a tooling file byte-equal to the current template, whatever the stamp says.
### Added
- Selftest: a case under a one-true-awk (`nawk` on Arch), a case that lists GNU-only calls in the scripts and
  Makefiles; the suite itself runs on BSD tools.
### Asked of adopters
- Nothing. On a Mac the kit now runs as on Linux.

## [2.30.0] - 2026-12-08
### Changed
- Rule 42 measures bytes, not lines (D-023): check 23 notes a CLAUDE.md over `[docs] claude_bytes` (default
  12000) and fails one over twice that; CLAUDE.md is exempt from the prose width, its lines may run long. An
  adopter's 120-line limit failed at 121 lines its owner had accepted, after six rounds of rewrapping.
- Rule 41 adds that a shell command carries no heredoc: a file changes through the edit or write tool, a commit
  message goes in a file for `git commit -F`, a script is run by its path (D-023). An adopter's heredoc that
  deleted nothing was denied by Claude Code's removal check, while the same change by Write and Edit went through.
- `tools/research/plan_timing.py` caches each transcript's result; a rerun reads only new and changed ones.
- The plan-progress mod reads this repo's stamp, `llm_slop_rules vX.Y.Z`, too.
### Asked of adopters
- Nothing to undo: a CLAUDE.md cut to 120 lines for 2.29.0 passes; `[docs] claude_bytes` sets another budget.

## [2.29.0] - 2026-12-08
### Added
- Rule 42, on trial: CLAUDE.md holds what every request needs, in 120 lines or fewer; `docs-check` check
  23 fails a longer one (D-022). `QUESTIONNAIRE.md` asks it in modal 11 of 11, beside rule 41.
- `docs/rules.md`: the full text of each adopted rule, written by `make adopt` and rewritten by `make
  upgrade`, which refuses an edited copy (a sum on its last line). The kit's CLAUDE.md template names each
  rule in one line: a fresh adopt's CLAUDE.md is about 95 lines and 5.6 KB, from 458 and 32.8 KB.
- `make adopt` notes a kept rule that leans on one left out (5 on 15, 28 on 18) and an existing Makefile
  whose default target is not `help`; check 4 fails a repo with no journal entry (D-021's three).
### Changed
- Rule 18: the closing report is not a plan step either. Check 8 fails DESIGN's risk register example row.
- `DEST=~/...` and `PLAYGROUND=~/...` work under zsh, which hands make the `~` unexpanded.
### Fixed
- From the owner's walk of 2.28.1 (journal 0003): rule 26's page says where a step's estimate goes; rule
  24's case against names its real cost.

## [2.28.1] - 2026-12-08
### Fixed
- A selftest case that the sync's rename turned against itself; 2.28.0's cut failed its own selftest and
  was never tagged here. 231 cases pass.

## [2.28.0] - 2026-12-08
### Added
- Rule 41, on trial: a call the human refused is never sent again as it was, and a stop means no tool
  call; an edit by script is checked like an editor edit and never routes around an approval prompt
  (D-020). `QUESTIONNAIRE.md` asks it as modal 11 of 11.
### Changed
- Rule 26: a plan names the steps the agent's harness can hold or refuse, with what happens then; a
  hold never stops the plan.
### Fixed
- `make tag` cuts its tag in UTC whatever the shell's clock.
- From a second stranger's run of 2.27.1 (19 findings, D-021):
  - Rule 12's page held a phrase `docs-check` fails, so no adopter of rule 12 got it green; the
    private standard's sync now refuses such a page.
  - `docs-check` names every template line left (the Project paragraph, the Status line, the
    self-test questions, the H-1 steps, an unfilled journal entry), each with its file name, and
    prints its evidence on stderr with its verdict.
  - `make status` fails on a `PLAYGROUND` that is not a directory; `make help` lists the options.
  - The questionnaire runs `git init` before adopt and points at every file to fill; the README
    says what `MERGE=1` leaves to merge, how to upgrade and take a rule back, which rules lean on
    others, and where auditer stands; rule 17's page lists the checks by number.

## [2.27.1] - 2026-12-08
### Added
- All 40 rules, each recommended, one page each under `rules/`; the 15 of 2.26.0 marked tested, rule
  40 (a rewrite starts at an entry gate) on trial.
- `QUESTIONNAIRE.md`: what an adopter's agent explains and asks, all 40 first, else 10 modals of four
  rules.
- `make adopt RULES="2 4 16"` keeps only those rules' blocks in CLAUDE.md and adopts them in
  `standard.toml`.
- The fleet tools: `make status`, `handoff` and `feedback` over `PLAYGROUND`, the folder of your
  projects.
- `templates/REWRITE.md`, copied by hand when a rewrite starts (rule 40).
### Changed
- Published as llm_slop_rules: the stamp adopters get and the settings folder say it; the kit
  accepts the private standard's stamp too.
- The CLAUDE.md template is built from the rule pages.
- `docs-check` fails on template placeholders left in any adopted doc; `make upgrade` refuses tooling
  it cannot verify unless `FORCE=1`; `standard.mk` keeps the project's default goal; the commit-msg
  hook takes its `Reasoning:` labels as bullets too.
- The README's start says every step, `git init` first, with a table of what each adopted file is
  for; the selftest replays it (case 62).

## [2.26.0] - 2026-12-08
### Added
- The public cut: rules 2, 4, 16, 19, 21, 24, 25, 26, 29, 30, 31, 33, 35, 36 and 38, one page each
  under `rules/`, and the kit that runs them: `make adopt` and `upgrade`, `docs-check` with
  `standard.toml` adopting those rules, the hooks, `make progress`, the plan timing tool, the
  plan-progress mod and the move-project tool for Claude Code, and the kit's selftest.
