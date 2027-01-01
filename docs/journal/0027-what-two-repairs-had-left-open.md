# 0027 - The twenty-seventh cut, 2.44.2: what two repairs had left open

- **Date:** 2027-01-01
- **Commits:** this
- **Tier:** 2
- **Decisions:** none new

## What + why
- **auditer (published as fuguhiki) read 2.44.1 by hand and with its paid look:** all eleven older findings are closed, and
  eleven new ones are there, four MEDIUM and seven LOW. Two of them start a program of somebody else or write into another
  repo, and both are what a repair of 2.44.1 had left.
- **The program of `release-check`** was asked about before it is built, and not when it is there already. Newer than its
  source says nothing of who made it, so both folders it starts something from are asked about before each start.
- **The commit hook** was written into the `.git` that lies in the project, and a `.git` can be a file or a link that leads to
  another repo. A file is right for a worktree and a submodule, and then the other side names the project back; that is asked.
- **The others** are a few lines each: answers that two things share, work counted from the top again, a setting read from
  where a project can write it.

## Key files walked
- `release/scripts/release-check`; `templates/check-standard.sh`: `own_git`, `leads`, `hook`, `start`, `read_settings`;
  `release/release-check/src/`: `asked` and `tags` in `main.rs`, `link` in `dependencies.rs`, `unpausable` in `gate.rs`;
  `tools/selftest.sh`, case 89.

## Assumptions + risks
- **Assumed:** a git folder kept elsewhere (`git init --separate-git-dir`) is rare. It names nothing back, so `make hook`
  refuses there and says which setting lets it. **Would break if:** many keep theirs so.
- **Not covered:** mawk and busybox's awk, and a real macOS.

## How to verify
`make selftest`, its cases 88 and 89; `make -C release test`.

## Next
What strangers report.
