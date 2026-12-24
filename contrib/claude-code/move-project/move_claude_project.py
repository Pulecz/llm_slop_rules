#!/usr/bin/env python
# SPDX-License-Identifier: GPL-3.0-or-later
"""Move a project directory and the Claude Code state keyed by its path.

Claude Code keys per-project state by the absolute path a session started in, so a
plain `mv` orphans it. This tool moves, after a private backup (dir 0700, files 0600):
  1. the project directory (same filesystem only);
  2. every ~/.claude/projects/<key>/ whose sessions ran in the old path or below it
     (transcripts, subagent logs, memory/); old paths and keys inside *.jsonl and *.md
     are rewritten;
  3. ~/.claude.json: every JSON string naming the old path (project keys included);
  4. ~/.claude/history.jsonl: the lines of this project;
  5. the session scratch dirs /tmp/claude-<uid>/<key>/.
Every JSON rewrite is done on the text, so the rest stays byte-identical, and is proved
equal to the same rewrite done on the parsed data; a mismatch refuses. Every file is read
again just before it is written, since a session can write to it while the backup is made.
A scratch dir is moved only when it is a real folder of this user: /tmp/claude-<uid> is a
name that anybody can take first. Dry run by default; --apply does it;
a failure during --apply rolls back what was done. To undo a move, run it again with
--old and --new swapped.
Reported, never changed: git worktrees, Python venvs (they hold absolute paths), other
files under ~/.claude that still name the old path, running sessions.
"""
import argparse
import json
import os
import re
import shutil
import stat
import sys
import tarfile
import tempfile
import time
from pathlib import Path

SKIP_DIRS = {".git", "node_modules", "target", "__pycache__", ".venv-cache"}
SCAN_SKIP = {"projects", "file-history"}  # large; projects is handled above
SCAN_MAX_BYTES = 32 * 1024 * 1024
UNSEEN = re.compile("[\u034f\u115f\u1160\u17b4\u17b5\u180b-\u180f\u3164\ufe00-\ufe0f\uffa0\U000e0000-\U000e0fff]")


class Refuse(Exception):
    pass


def project_key(path: str) -> str:
    return re.sub(r"[^A-Za-z0-9]", "-", path)


def is_under(p: str, root: str) -> bool:
    return p == root or p.startswith(root + "/")


def shown(x) -> str:
    """A name for the terminal: what moves the cursor, starts a line, turns the reading order or does not show is
    escaped. isprintable() knows the controls and the format characters; UNSEEN holds the letters and marks that do not
    show either."""
    return "".join(c if c.isprintable() and not UNSEEN.match(c) else c.encode("unicode_escape").decode() for c in str(x))


def own_dir(p: Path) -> bool:
    """A real folder of this user that nobody else can write to; never a link to one."""
    try:
        st = p.lstat()
    except OSError:
        return False
    return stat.S_ISDIR(st.st_mode) and st.st_uid == os.getuid() and not st.st_mode & 0o022


class Subs:
    """Bounded string replacements: the old string with no name character on either side, so that a move of
    /tmp/work/p leaves /mnt/tmp/work/p, /tmp/work/p2 and /tmp/work/p\\u00e9 alone. The text of a JSON file holds a
    line break as two characters, whose second is a letter and belongs to no name.
    What begins a string or a quotation is a path and no sentence: it is replaced only where the path ends there or
    goes on below it. "/tmp/work/p copy" is another project, and its entry in ~/.claude.json says what is trusted
    there."""

    LEFT = r"(?:(?<![\w.-])|(?<=\\[nrtbf])|(?<=\\u[0-9a-fA-F]{4}))"
    QUOTES = "\"'`"

    def __init__(self, pairs):
        self.pairs = [(re.compile(self.LEFT + re.escape(a) + r"(?![\w.-])"), b)
                      for a, b in sorted(pairs, key=lambda p: -len(p[0]))]

    def text(self, s: str) -> tuple[str, int]:
        n = 0
        for pat, rep in self.pairs:
            def one(m, rep=rep):
                nonlocal n
                begins = m.start() == 0 or s[m.start() - 1] in self.QUOTES
                after = s[m.end():m.end() + 1]
                if begins and after >= " " and after not in "/\\" + self.QUOTES:
                    return m.group()
                n += 1
                return rep
            s = pat.sub(one, s)
        return s, n

    def obj(self, o):
        if isinstance(o, str):
            return self.text(o)[0]
        if isinstance(o, list):
            return [self.obj(x) for x in o]
        if isinstance(o, dict):
            out = {}
            for k, v in o.items():
                nk = self.text(k)[0]
                if nk in out:
                    raise Refuse(f"two keys would both become {nk!r}")
                out[nk] = self.obj(v)
            return out
        return o


def rewrite_json(text: str, subs: Subs, name: str) -> tuple[str, int]:
    """Rewrite JSON text in place; prove it equals the rewrite of the parsed data."""
    new, n = subs.text(text)
    if json.loads(new) != subs.obj(json.loads(text)):
        raise Refuse(f"{name}: the text rewrite differs from the parsed one (an escaped path?)")
    return new, n


def rewrite_jsonl(text: str, subs: Subs, name: str, only=None) -> tuple[str, int, int]:
    """Per line; `only(record)` limits the lines touched. Returns text, lines changed, unparsed."""
    out, changed, unparsed = [], 0, 0
    for i, line in enumerate(text.splitlines(keepends=True), 1):
        if not line.strip():
            out.append(line)
            continue
        try:
            rec = json.loads(line)
        except json.JSONDecodeError:
            unparsed += 1
            out.append(line)
            continue
        if only is not None and not only(rec):
            out.append(line)
            continue
        new, n = rewrite_json(line, subs, f"{name} line {i}")
        changed += new != line
        out.append(new)
    return "".join(out), changed, unparsed


def rewrite_file(f: Path, subs: Subs) -> tuple[str, str, int, int] | None:
    """Text, new text, replacements and unparsed lines of a transcript or a memory file; None for any other."""
    if f.is_symlink() or not f.is_file() or f.suffix not in (".jsonl", ".md"):
        return None
    text = f.read_text()
    if f.suffix == ".md":
        return (text, *subs.text(text), 0)
    return (text, *rewrite_jsonl(text, subs, shown(f)))


def write_atomic(path: Path, data: str) -> None:
    """Replace a file other processes also replace: a temp file of its own, the source's mode."""
    mode = path.stat().st_mode & 0o7777
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=path.name + ".", suffix=".move-tmp")
    try:
        with os.fdopen(fd, "w") as fh:
            fh.write(data)
            fh.flush()
            os.fsync(fh.fileno())
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        Path(tmp).unlink(missing_ok=True)
        raise


def session_cwds(d: Path) -> set[str]:
    cwds = set()
    for f in d.rglob("*.jsonl"):
        with f.open(errors="replace") as fh:
            for line in fh:
                if '"cwd"' not in line:
                    continue
                try:
                    c = json.loads(line).get("cwd")
                except (json.JSONDecodeError, AttributeError):
                    continue
                if isinstance(c, str):
                    cwds.add(c)
    return cwds


def find_project_dirs(projects: Path, old: str, new: str):
    """(old dir, new dir) for the old key and every subdirectory key whose sessions prove it."""
    ok, found, unproven = project_key(old), [], []
    if not projects.is_dir():
        return found, unproven
    for d in sorted(projects.iterdir()):
        if not d.is_dir():
            continue
        if d.name == ok:
            found.append((d, projects / project_key(new)))
        elif d.name.startswith(ok + "-"):
            subs = sorted(c for c in session_cwds(d)
                          if is_under(c, old) and c != old and project_key(c) == d.name)
            if subs:
                found.append((d, projects / project_key(new + subs[0][len(old):])))
            else:
                unproven.append(d)
    return found, unproven


def processes(path: str):
    cwd_hits, fd_hits, claudes = [], [], 0
    me = os.getpid()
    for pid in os.listdir("/proc"):
        if not pid.isdigit() or int(pid) == me:
            continue
        try:
            comm = Path(f"/proc/{pid}/comm").read_text().strip()
            cwd = os.readlink(f"/proc/{pid}/cwd")
        except OSError:
            continue
        claudes += comm == "claude"
        if is_under(cwd, path):
            cwd_hits.append(f"pid {pid} ({comm}) cwd {cwd}")
            continue
        try:
            fds = os.listdir(f"/proc/{pid}/fd")
        except OSError:
            continue
        for fd in fds:
            try:
                target = os.readlink(f"/proc/{pid}/fd/{fd}")
            except OSError:
                continue
            if is_under(target, path):
                fd_hits.append(f"pid {pid} ({comm}) has {target} open")
                break
    return cwd_hits, fd_hits, claudes


def project_notes(old: Path, new: Path) -> list[str]:
    notes = []
    g = old / ".git"
    if g.is_file():
        notes.append(f"a linked git worktree: after the move run `git -C {new} worktree repair`")
    elif (g / "worktrees").is_dir() and any((g / "worktrees").iterdir()):
        notes.append(f"linked git worktrees record this path: after the move run `git -C {new} worktree repair`")
    base = len(old.parts)
    for root, dirs, files in os.walk(old):
        if "pyvenv.cfg" in files:
            notes.append(f"Python venv {root} holds absolute paths: recreate it after the move")
            dirs[:] = []
            continue
        dirs[:] = [] if len(Path(root).parts) - base >= 3 else [d for d in dirs if d not in SKIP_DIRS]
    return notes


def other_mentions(home: Path, old: str, skip: set[Path]) -> list[Path]:
    needle, hits = old.encode(), []
    for root, dirs, files in os.walk(home):
        r = Path(root)
        dirs[:] = [d for d in dirs if not (r == home and d in SCAN_SKIP) and r / d not in skip]
        for f in files:
            p = r / f
            try:
                if p.is_symlink() or p.stat().st_size > SCAN_MAX_BYTES:
                    continue
                if needle in p.read_bytes():
                    hits.append(p)
            except OSError:
                continue
    return hits


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--old", required=True, help="current absolute project path")
    ap.add_argument("--new", required=True, help="new absolute project path")
    ap.add_argument("--apply", action="store_true", help="do it; without this flag only report")
    ap.add_argument("--claude-home", default=os.path.expanduser("~/.claude"))
    ap.add_argument("--claude-json", default=os.path.expanduser("~/.claude.json"))
    base = os.environ.get("CLAUDE_CODE_TMPDIR") or "/tmp"
    ap.add_argument("--tmp-root", default=f"{base}/claude-{os.getuid()}", help="session scratch dirs")
    ap.add_argument("--backup-root", default=os.path.join(
        os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "claude-move-project"))
    a = ap.parse_args()
    try:
        run(a)
    except Refuse as e:
        sys.exit(f"refusing: {e}")


def run(a) -> None:
    if not os.path.isabs(a.old) or not os.path.isabs(a.new):
        raise Refuse("--old and --new must be absolute paths")
    old, new = Path(os.path.normpath(a.old)), Path(os.path.normpath(a.new))
    home, cj, tmp_root = Path(a.claude_home), Path(a.claude_json), Path(a.tmp_root)
    hist = home / "history.jsonl"

    problems = []
    if old.is_symlink() or not old.is_dir():
        problems.append(f"{old} is not a directory (or is a symlink)")
    if new.exists():
        problems.append(f"{new} already exists")
    if is_under(str(new), str(old)):
        problems.append(f"{new} is inside {old}")
    if not new.parent.is_dir():
        problems.append(f"{new.parent} does not exist")
    elif old.is_dir() and old.stat().st_dev != new.parent.stat().st_dev:
        problems.append(f"{old} and {new.parent} are on different filesystems (a rename cannot move it)")
    if not cj.is_file():
        problems.append(f"{cj} not found")
    if problems:
        raise Refuse("\n  " + "\n  ".join(problems))

    found, unproven = find_project_dirs(home / "projects", str(old), str(new))
    for od, nd in found:
        if nd.exists():
            problems.append(f"{nd} already exists")
    pairs = [(str(old), str(new))] + [(od.name, nd.name) for od, nd in found]
    exact = project_key(str(old))
    if exact not in [od.name for od, _ in found]:
        pairs.append((exact, project_key(str(new))))
    subs = Subs(pairs)

    # project dirs: *.jsonl rewritten and verified, *.md rewritten as text, other files reported
    dir_plan, untouched, unparsed = [], [], 0
    for od, nd in found:
        files = {}
        for f in sorted(od.rglob("*")):
            done = rewrite_file(f, subs)
            if done:
                unparsed += done[3]
                if done[2]:
                    files[f] = done[2]
            elif f.is_file() and not f.is_symlink() and str(old).encode() in f.read_bytes():
                untouched.append(f)
        dir_plan.append((od, nd, files))

    cj_text, cj_n = rewrite_json(cj.read_text(), subs, str(cj))

    def ours(rec):
        p = rec.get("project") if isinstance(rec, dict) else None
        return isinstance(p, str) and is_under(p, str(old))

    hist_n = 0
    if hist.is_file():
        _, hist_n, _ = rewrite_jsonl(hist.read_text(), subs, str(hist), only=ours)

    tmp_plan, tmp_left = [], []
    for ok_, nk in pairs[1:]:
        src, dst = tmp_root / ok_, tmp_root / nk
        if not os.path.lexists(src):
            continue
        odd = [p for p in (tmp_root, src, dst) if os.path.lexists(p) and not own_dir(p)]
        if odd:
            tmp_left.append((src, odd[0]))
        else:
            tmp_plan.append((src, dst))

    cwd_hits, fd_hits, claudes = processes(str(old))
    notes = project_notes(old, new)
    skip = {od for od, _ in found} | {Path(a.backup_root)}
    others = other_mentions(home, str(old), skip)

    print(f"project dir:  {shown(old)} -> {shown(new)}")
    if not found:
        print(f"claude state: no project dir for {exact} under {home / 'projects'}")
    for od, nd, files in dir_plan:
        print(f"claude state: {od.name} -> {nd.name}: {len(files)} files rewritten, "
              f"{sum(files.values())} replacements")
    for d in unproven:
        print(f"  left alone: {shown(d.name)} (its key looks like a subdirectory, its sessions ran elsewhere)")
    if unparsed:
        print(f"  {unparsed} transcript lines do not parse (a cut-off write?): left as they are")
    for f in untouched:
        print(f"  not rewritten (not JSON or markdown): {shown(f)}")
    print(f"{cj}: {cj_n} replacements")
    print(f"{hist}: {hist_n} lines of this project rewritten")
    for src, dst in tmp_plan:
        print(f"scratch:      {src} -> {dst}{' (merge: target exists)' if dst.exists() else ''}")
    for src, odd in tmp_left:
        print(f"scratch:      left {src}: {odd} is a link, or not a folder of this user alone")
    for n in notes:
        print(f"note: {shown(n)}")
    for p in others[:10]:
        print(f"note: still names the old path, not changed: {shown(p)}")
    if len(others) > 10:
        print(f"note: ... and {len(others) - 10} more files under {home}")
    if claudes:
        print(f"note: {claudes} Claude Code process(es) running; they rewrite {cj}, so it is re-read "
              "just before writing and checked after")
    for h in fd_hits:
        print(f"warning: {shown(h)}")
    if problems:
        raise Refuse("\n  " + "\n  ".join(problems))
    if cwd_hits:
        msg = ("processes still inside the old path (exit the Claude session there, cd out of it):\n    "
               + "\n    ".join(map(shown, cwd_hits)))
        if a.apply:
            raise Refuse(msg)
        print("warning, --apply would refuse now: " + msg)
    if not a.apply:
        print("dry run: nothing changed; rerun with --apply")
        return

    os.umask(0o077)
    backup = Path(a.backup_root) / f"{time.strftime('%Y%m%dT%H%M%S')}-{old.name}-to-{new.name}"
    backup.mkdir(parents=True, mode=0o700)
    os.chmod(backup, 0o700)
    with tarfile.open(backup / "projects.tar", "w") as tf:
        for od, _, _ in dir_plan:
            tf.add(od, arcname=od.name)
    for f in (cj, hist):
        if f.is_file():
            shutil.copy2(f, backup / f.name)
            os.chmod(backup / f.name, 0o600)
    (backup / "manifest.json").write_text(json.dumps({"old": str(old), "new": str(new), "pairs": pairs}, indent=1))
    print(f"backup:       {backup}")

    undo = []
    try:
        os.rename(old, new)
        undo.append(lambda: os.rename(new, old))
        for od, nd, _ in dir_plan:
            for f in sorted(od.rglob("*")):
                done = rewrite_file(f, subs)
                if done and done[2]:
                    write_atomic(f, done[1])
                    undo.append(lambda f=f, text=done[0]: write_atomic(f, text))
            os.rename(od, nd)
            undo.append(lambda od=od, nd=nd: os.rename(nd, od))
        for src, dst in tmp_plan:
            if not dst.exists():
                os.rename(src, dst)
                undo.append(lambda src=src, dst=dst: os.rename(dst, src))
                continue
            for child in sorted(src.iterdir()):
                if (dst / child.name).exists():
                    print(f"scratch: left {shown(child)} ({shown(dst / child.name)} exists)")
                    continue
                os.rename(child, dst / child.name)
                undo.append(lambda c=child, t=dst / child.name: os.rename(t, c))
        # live files last, from a fresh read
        fresh = cj.read_text()
        write_atomic(cj, rewrite_json(fresh, subs, str(cj))[0])
        undo.append(lambda fresh=fresh: write_atomic(cj, fresh))
        if hist.is_file():
            fresh_h = hist.read_text()
            write_atomic(hist, rewrite_jsonl(fresh_h, subs, str(hist), only=ours)[0])
            undo.append(lambda fresh_h=fresh_h: write_atomic(hist, fresh_h))
    except BaseException as e:
        for u in reversed(undo):
            try:
                u()
            except OSError as ue:
                print(f"rollback step failed: {ue}", file=sys.stderr)
        sys.exit(f"failed and rolled back: {e!r}; backup kept at {backup}")

    bad = []
    if old.exists() or not new.is_dir():
        bad.append("project dir")
    if any(od.exists() or not nd.is_dir() for od, nd, _ in dir_plan):
        bad.append("claude project dirs")
    if subs.text(cj.read_text())[1]:
        bad.append(f"{cj} names the old path again (another session wrote it); rerun this tool's rewrite")
    if bad:
        sys.exit("moved, but the check after it failed: " + "; ".join(bad) + f"; backup at {backup}")
    print(f"done; to undo: run again with --old {shown(new)} --new {shown(old)}")


if __name__ == "__main__":
    main()
