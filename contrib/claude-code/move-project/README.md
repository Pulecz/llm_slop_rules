# move-project

Moves a project directory and the Claude Code state keyed by its path. Claude Code keys a
project by the absolute path a session started in, so a plain `mv` orphans its transcripts and
`memory/` (`~/.claude/projects/<key>/`), its entry in `~/.claude.json`, its lines in
`~/.claude/history.jsonl` and its scratch dirs (`/tmp/claude-<uid>/<key>/`); a session started in
the new path begins with none of them.

Exit every Claude Code session inside the old path first: the tool refuses while a process has
its working directory there. Both paths are absolute and on one filesystem.

```
python -I move_claude_project.py --old /abs/old --new /abs/new           # dry run: what would move
python -I move_claude_project.py --old /abs/old --new /abs/new --apply   # do it
```

`--apply` first writes a private backup (directory 0700, files 0600) under
`$XDG_STATE_HOME/claude-move-project/` (`~/.local/state/claude-move-project/` when unset); a
failure part way rolls back what was done. Undo: the same command with `--old` and `--new`
swapped. Reported, never changed: linked git worktrees (`git worktree repair` afterwards),
Python venvs (they hold absolute paths: recreate them), other files under `~/.claude` that still
name the old path.

Test: `python -I test_move_claude_project.py`, 25 checks on synthetic fixtures in a temp dir that
is removed at exit, about 0.4 s. Not a template; `make adopt` never copies it. From an adopter's
handoff of 2026-11-20 (the owner: "we need whole .claude history moved").
