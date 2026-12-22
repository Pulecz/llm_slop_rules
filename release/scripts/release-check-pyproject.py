# SPDX-License-Identifier: GPL-3.0-or-later
"""release-check-pyproject.py < pyproject.toml: does it say outright that nothing is installed with it?

Exit 0: yes. A [project] table with no dependency, extra or dependency group, none left to the build backend
(`dynamic`), and no [tool.*] table with a `group` key or a key that has "depend" in it. Exit 3: no, a file that does
not parse included. Any other exit is a check that could not run. `[build-system] requires` is not read: it builds the
package and is not installed with it, like a compiler. The rule is auditer's own (its `declares_no_dependency`).
"""
import sys
import tomllib


def declares_none(raw):
    try:
        data = tomllib.loads(raw.decode("utf-8"))
    except (ValueError, RecursionError):
        return False
    project, tool = data.get("project"), data.get("tool", {})
    if not isinstance(project, dict) or not isinstance(tool, dict):
        return False
    dynamic = project.get("dynamic", [])
    if not isinstance(dynamic, list) or "dependencies" in dynamic or "optional-dependencies" in dynamic:
        return False
    if project.get("dependencies") or project.get("optional-dependencies") or data.get("dependency-groups"):
        return False
    return not any("depend" in key or key == "group" for table in tool.values() if isinstance(table, dict) for key in table)


if __name__ == "__main__":
    sys.exit(0 if declares_none(sys.stdin.buffer.read()) else 3)
