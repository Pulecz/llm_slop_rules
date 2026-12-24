#!/usr/bin/env python
# SPDX-License-Identifier: GPL-3.0-or-later
"""Synthetic test for move_claude_project.py: builds a fake project and fake Claude state, runs the script.

Fixtures live in a temp dir removed at exit, pass or fail, so nothing is left in the checkout.
"""
import atexit
import hashlib
import importlib.util
import json
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "move_claude_project.py"
T = Path(tempfile.mkdtemp(prefix="move-claude-project-test-"))
atexit.register(shutil.rmtree, T, ignore_errors=True)


def key(p):
    import re
    return re.sub(r"[^A-Za-z0-9]", "-", str(p))


def tree_hash(root):
    h = hashlib.sha256()
    for p in sorted(root.rglob("*")):
        h.update(str(p.relative_to(root)).encode())
        if p.is_file():
            h.update(p.read_bytes())
    return h.hexdigest()


def run(*extra, expect_ok=True):
    r = subprocess.run([sys.executable, "-I", str(SCRIPT), "--old", str(OLD), "--new", str(NEW),
                        "--claude-home", str(CH), "--claude-json", str(CJ), "--tmp-root", str(TMP),
                        "--backup-root", str(BK), *extra],
                       capture_output=True, text=True)
    if expect_ok and r.returncode != 0:
        sys.exit(f"FAIL: expected success, got {r.returncode}\n{r.stdout}{r.stderr}")
    if not expect_ok and r.returncode == 0:
        sys.exit(f"FAIL: expected refusal\n{r.stdout}{r.stderr}")
    return r.stdout + r.stderr


def bounded_sub(t):
    import re
    return re.sub(r"(?<!/mnt)" + re.escape(str(OLD)) + r"(?! copy)(?![\w.-])", lambda m: str(NEW), t)


def check(cond, msg):
    if not cond:
        sys.exit("FAIL: " + msg)
    print("ok:", msg)


OLD, NEW = T / "play" / "projold", T / "play" / "projnew"
CH, CJ = T / "home" / ".claude", T / "home" / ".claude.json"
TMP, BK = T / "tmp", T / "state" / "bk"
OLD.mkdir(parents=True)
(OLD / "DESIGN.md").write_text("design\n")
(T / "play" / "projold2").mkdir()
pd = CH / "projects" / key(OLD)
(pd / "memory").mkdir(parents=True)
(pd / "memory" / "MEMORY.md").write_text("- [x](x.md) - y\n")
(pd / "sub").mkdir()
lines = [
    {"cwd": str(OLD), "msg": f"read {OLD}/DESIGN.md"},
    {"cwd": str(OLD) + "2", "msg": "a sibling with a longer name"},
    {"msg": f"memory at ~/.claude/projects/{key(OLD)}/memory/ and {key(OLD)}-extra"},
    {"msg": "quote \" and unicode \u00e9 survive"},
    {"msg": f"/mnt{OLD}/a is another project"},
    {"msg": f"lines\n{OLD}/a\t{OLD}\x1f{OLD} and nested \\n{OLD}"},
    {"cwd": f"{OLD} copy", "msg": f"cd {OLD} && ls '{OLD}' \"{OLD} copy/a\" {OLD}\u00e9"},
]
(pd / "s1.jsonl").write_text("".join(json.dumps(x, ensure_ascii=False) + "\n" for x in lines))
(pd / "sub" / "agent.jsonl").write_text(json.dumps({"cwd": str(OLD) + "/reference/cprojold"}) + "\n")
sd = CH / "projects" / key(str(OLD) + "/ref")
sd.mkdir()
(sd / "s2.jsonl").write_text(json.dumps({"cwd": str(OLD) + "/ref"}, separators=(",", ":")) + "\n")
sib = CH / "projects" / key(str(OLD) + "-x")
sib.mkdir()
(sib / "s3.jsonl").write_text(json.dumps({"cwd": str(OLD) + "-x"}) + "\n")
(TMP / key(OLD) / "sess").mkdir(parents=True)
(TMP / key(OLD) / "sess" / "note.txt").write_text("x")
(OLD / ".venv").mkdir()
(OLD / ".venv" / "pyvenv.cfg").write_text("home = /usr/bin\n")
(OLD / "a\n\x1b[2Jdone; to undo").mkdir()
(OLD / "a\n\x1b[2Jdone; to undo" / "pyvenv.cfg").write_text("home = /usr/bin\n")
cj_raw = ('{\n  "projects": {\n    "' + str(OLD) + '": {\n      "hasTrustDialogAccepted": true,\n'
          '      "costUSD": 0.00008580000000000001\n    },\n    "' + str(OLD) + '/reference/cprojold": {\n'
          '      "allowedTools": []\n    },\n    "' + str(OLD) + '2": {\n      "x": 1\n    },\n'
          '    "' + str(OLD) + ' copy": {\n      "hasTrustDialogAccepted": true\n    },\n'
          '    "' + str(OLD) + '\u00e9": {\n      "hasTrustDialogAccepted": true\n    },\n'
          '    "/mnt' + str(OLD) + '": {\n      "hasTrustDialogAccepted": true\n    }\n  },\n'
          '  "githubRepoPaths": {\n    "r": [\n      "' + str(OLD) + '"\n    ]\n  }\n}')
CJ.write_text(cj_raw)
hist = CH / "history.jsonl"
hist.write_text("".join(json.dumps(x, separators=(",", ":")) + "\n" for x in [
    {"display": "a", "project": str(OLD)}, {"display": "b", "project": str(OLD) + "/sub"},
    {"display": "c", "project": str(OLD) + "2"}, {"display": "d", "project": "/elsewhere"}]))

spec = importlib.util.spec_from_file_location("move", SCRIPT)
move = importlib.util.module_from_spec(spec)
spec.loader.exec_module(move)
ranges = [x.split()[0].split("-") for x in (HERE.parents[2] / "release/tests/unseen.txt").read_text().splitlines()
          if not x.startswith("#")]
unseen = [chr(c) for r in ranges for c in range(int(r[0], 16), int(r[-1], 16) + 1)]
check(not [c for c in unseen if c in move.shown(f"a{c}b")] and move.shown("na\u00efve \u4e2d") == "na\u00efve \u4e2d",
      f"each of the {len(unseen)} characters that do not show is escaped")

before = tree_hash(T)
out = run()
check("dry run" in out and tree_hash(T) == before, "dry run changes nothing")
holder = subprocess.Popen(["cat"], cwd=OLD, stdin=subprocess.PIPE)
try:
    out = run()
    check("warning, --apply would refuse now" in out and tree_hash(T) == before, "dry run warns about a busy path")
finally:
    holder.stdin.close()
    holder.wait()
check("venv" in out and "1 lines of this project" not in out, "dry run reports the venv")
check("\x1b" not in out and "\ndone; to undo" not in out and "\\x1b[2Jdone" in out, "a folder's name is printed escaped")

holder = subprocess.Popen(["cat"], cwd=OLD, stdin=subprocess.PIPE)
try:
    out = run("--apply", expect_ok=False)
    check("processes still inside the old path" in out and tree_hash(T) == before,
          "refuses while a process has its cwd inside the old path")
finally:
    holder.stdin.close()
    holder.wait()

NEW.mkdir()
out = run("--apply", expect_ok=False)
check("already exists" in out, "refuses when the new path exists")
NEW.rmdir()

out = run("--apply")
check(not OLD.exists() and (NEW / "DESIGN.md").read_text() == "design\n", "project directory moved")
npd = CH / "projects" / key(NEW)
check(not pd.exists() and (npd / "memory" / "MEMORY.md").is_file(), "claude project dir and memory moved")
got = [json.loads(x) for x in (npd / "s1.jsonl").read_text().splitlines()]
check(got[0] == {"cwd": str(NEW), "msg": f"read {NEW}/DESIGN.md"}, "cwd and paths rewritten")
check(got[1]["cwd"] == str(OLD) + "2", "longer sibling name untouched")
check(got[2]["msg"] == f"memory at ~/.claude/projects/{key(NEW)}/memory/ and {key(OLD)}-extra",
      "project key rewritten, longer key untouched")
check(got[3]["msg"] == "quote \" and unicode \u00e9 survive", "escapes and unicode survive")
check(got[4]["msg"] == f"/mnt{OLD}/a is another project", "a longer path that ends in this one is untouched")
check(got[5]["msg"] == f"lines\n{NEW}/a\t{NEW}\x1f{NEW} and nested \\n{NEW}", "a path behind an escape is rewritten")
check(f'"/mnt{OLD}": {{' in CJ.read_text(), "and that project's entry keeps its name, its trust with it")
check(got[6] == {"cwd": f"{OLD} copy", "msg": f"cd {NEW} && ls '{NEW}' \"{OLD} copy/a\" {OLD}\u00e9"},
      "a path that goes on behind a space or outside ASCII is another project; in a sentence the path ends there")
check(all(f'"{OLD}{end}": {{' in CJ.read_text() for end in (" copy", "\u00e9")), "and their entries keep their names and trust")
check(json.loads((npd / "sub" / "agent.jsonl").read_text())["cwd"] == str(NEW) + "/reference/cprojold",
      "nested transcript rewritten")
cj_new = CJ.read_text()
check(cj_new == bounded_sub(cj_raw), ".claude.json: keys and values renamed, rest byte for byte (float, no final newline)")
h = [json.loads(x)["project"] for x in hist.read_text().splitlines()]
check(h == [str(NEW), str(NEW) + "/sub", str(OLD) + "2", "/elsewhere"], "history projects rewritten, others kept")
b = sorted(BK.iterdir())
check(len(b) == 1 and (b[0] / ".claude.json").read_text() == cj_raw, "backup holds the original .claude.json")
check(oct(b[0].stat().st_mode & 0o777) == "0o700" and all(oct(f.stat().st_mode & 0o777) == "0o600" for f in b[0].iterdir()),
      "backup dir 0700, files 0600")
with tarfile.open(b[0] / "projects.tar") as tf:
    check(f"{key(OLD)}/s1.jsonl" in tf.getnames(), "backup tar holds the original transcripts")
compact = json.dumps({"cwd": str(NEW) + "/ref"}, separators=(",", ":")) + "\n"
check((CH / "projects" / key(str(NEW) + "/ref") / "s2.jsonl").read_text() == compact,
      "subdirectory session dir moved, compact JSON kept")
check(sib.is_dir(), "sibling key with a longer name left alone")
check((TMP / key(NEW) / "sess" / "note.txt").is_file() and not (TMP / key(OLD)).exists(), "scratch dir moved")
check(hist.read_text().startswith(json.dumps({"display": "a", "project": str(NEW)}, separators=(",", ":"))),
      "history keeps compact separators")
out = run("--apply", expect_ok=False)
check("is not a directory" in out, "second run refuses")
OLD, NEW = NEW, OLD
out = run("--apply")
check(CJ.read_text() == cj_raw, "swapped run restores .claude.json byte for byte")
check((T / "play" / "projold" / "DESIGN.md").is_file(), "swapped run restores the project dir")
# A scratch dir that is a link: with the target there, its children were moved out of the folder it leads to.
OLD, NEW = NEW, OLD
foreign = T / "foreign"
foreign.mkdir()
(foreign / "secret.txt").write_text("s")
shutil.move(TMP / key(OLD), T / "aside")
(TMP / key(OLD)).symlink_to(foreign)
(TMP / key(NEW)).mkdir()
# And a session that writes to a transcript, and starts one, while the backup is made.
driver = T / "driver.py"
driver.write_text(f"""
import importlib.util, json, sys, tarfile
spec = importlib.util.spec_from_file_location("mover", {str(SCRIPT)!r})
mover = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mover)
real = tarfile.TarFile.close
def close(self):
    real(self)
    for name in ("s1.jsonl", "late.jsonl"):
        with open({str(CH / "projects" / key(OLD))!r} + "/" + name, "a") as fh:
            fh.write(json.dumps({{"cwd": {str(OLD)!r}, "late": 1}}) + "\\n")
tarfile.TarFile.close = close
mover.main()
""")
keep, SCRIPT = SCRIPT, driver
out = run("--apply", "--backup-root", str(T / "state" / "bk2"))
SCRIPT = keep
check((foreign / "secret.txt").is_file() and "is a link" in out, "a scratch dir that is a link is left alone")
for name in ("s1.jsonl", "late.jsonl"):
    last = (CH / "projects" / key(NEW) / name).read_text().splitlines()[-1]
    check(json.loads(last) == {"cwd": str(NEW), "late": 1}, f"a line written during the backup is kept: {name}")
(TMP / key(OLD)).unlink()
esc = CH / "projects" / key(OLD)
esc.mkdir()
shutil.move(NEW, OLD)
(esc / "e.jsonl").write_text(json.dumps({"cwd": str(OLD)}).replace("/", "\\/") + "\n")
out = run(expect_ok=False)
check("escaped path" in out, "an escaped path refuses")
print("ALL PASS")
