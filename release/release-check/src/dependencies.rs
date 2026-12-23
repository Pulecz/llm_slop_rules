// SPDX-License-Identifier: GPL-3.0-or-later
//! The licences of what the project builds with, and the notices of what it carries. A spike ships nothing, so its
//! lock is not read; what it vendors is published all the same.
use crate::git::{Fail, Scratch, lines, text};
use crate::{Run, re};
use std::collections::{BTreeMap, HashMap, HashSet};
use std::io::Write;
use std::process::{Command, Stdio};

const LICENCES: &str = include_str!("../../scripts/release-check-licences.toml");
const UNREAD: &str = "dependencies of a language no check reads yet";

/// A finding: the place an accept row names, and what is wrong there.
type Findings = Vec<(String, String)>;

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    let shipped: Vec<Vec<u8>> =
        run.tree.entries.iter().map(|e| e.path.clone()).filter(|p| !re!(r"(?:^|/)spikes/").is_match(p)).collect();
    let locks: Vec<String> = shipped.iter().filter(|p| re!(r"(?:^|/)Cargo\.lock$").is_match(p)).map(|p| text(p)).collect();
    let mut found = Findings::new();
    for path in &shipped {
        if re!(r"(?:^|/)pyproject\.toml$").is_match(path) {
            let manifest = run.file(&text(path))?.unwrap_or_default();
            if !installs_nothing(&text(&manifest)) {
                found.push((text(path), UNREAD.to_string()));
            }
        }
        if re!(r"(?:^|/)(?:go\.mod|package\.json|setup\.py|requirements[^/]*\.txt|Gemfile|composer\.json|pom\.xml|build\.gradle(?:\.kts)?|mix\.exs|pubspec\.yaml|[^/]*\.(?:cabal|csproj))$").is_match(path) {
            found.push((text(path), UNREAD.to_string()));
        }
    }
    let lock_folders: HashSet<&str> = locks.iter().filter_map(|l| l.strip_suffix("Cargo.lock")).collect();
    for path in shipped.iter().filter(|p| re!(r"(?:^|/)Cargo\.toml$").is_match(p)).map(|p| text(p)) {
        let mut folder = path.strip_suffix("Cargo.toml").unwrap_or_default();
        while !lock_folders.contains(folder) && !folder.is_empty() {
            let above = folder.trim_end_matches('/');
            folder = above.rfind('/').and_then(|at| above.get(..=at)).unwrap_or_default();
        }
        if !lock_folders.contains(folder) {
            found.push((path, "no Cargo.lock at or above it, so its licences cannot be read".to_string()));
        }
    }
    if !locks.is_empty() {
        if crate::program("cargo-deny").is_none() {
            run.out.say("FAIL", "licence", "cargo-deny not found: a check that could not run");
        } else {
            crates(run, &locks, &mut found)?;
        }
    }
    let mut accepted = rule(run, "licence", &found);
    let found = vendored(run)?;
    accepted += rule(run, "vendored", &found);
    run.out.line(&format!("dependencies: {} FAIL, {accepted} accepted, {} Cargo.lock", run.out.fails - before, locks.len()));
    Ok(())
}

/// The findings but for those a path's accept row rules at their exact count. A line that holds a private word is
/// withheld, as a path or a crate is printed here.
fn rule(run: &mut Run, class: &str, found: &Findings) -> usize {
    let mut count: HashMap<&str, usize> = HashMap::new();
    found.iter().for_each(|(place, _)| *count.entry(place).or_default() += 1);
    let (mut ruled, mut accepted, mut said) = (HashSet::new(), 0, Vec::new());
    for row in run.rulings.last_of(class) {
        let place = text(&row.path);
        let got = count.get(place.as_str()).copied().unwrap_or(0);
        if got == row.count {
            accepted += got;
            ruled.insert(place);
        } else {
            said.push(("accept-mismatch", format!("{class} {place}: ruled {}, found {got}", row.count)));
        }
    }
    said.extend(
        found.iter().filter(|(place, _)| !ruled.contains(place)).map(|(place, what)| (class, format!("{place}: {what}"))),
    );
    for (kind, line) in said {
        if run.names.holds_listed(format!("FAIL {kind} {line}").as_bytes()) {
            run.out.say("FAIL", class, "a place withheld: its name holds a private token");
        } else {
            run.out.say("FAIL", kind, &line);
        }
    }
    accepted
}

/// The crates of each lock whose licence is not on the list, by cargo-deny.
fn crates(run: &Run, locks: &[String], found: &mut Findings) -> Result<(), Fail> {
    let scratch = Scratch::new("crates")?;
    let source = scratch.path().join("src");
    std::fs::create_dir(&source)?;
    let mut tar = Command::new("tar").args(["-x", "-C"]).arg(&source).stdin(Stdio::piped()).spawn()?;
    let archive = run.git.read(&["archive", "--format=tar", run.head.as_deref().unwrap_or("HEAD")])?;
    tar.stdin.take().ok_or("no pipe to tar")?.write_all(&archive)?;
    if !tar.wait()?.success() {
        return Err("tar cannot unpack HEAD".into());
    }
    let own = run.file("LICENSE")?.is_some_and(|l| re!(r"GNU AFFERO").is_match(&l));
    let config = scratch.path().join("deny.toml");
    std::fs::write(&config, LICENCES.replace("# @AGPL@", if own { r#""AGPL-3.0-or-later", "AGPL-3.0-only","# } else { "" }))?;
    for lock in locks {
        let folder = source.join(lock.strip_suffix("Cargo.lock").unwrap_or_default());
        let done = Command::new("cargo-deny")
            .args(["--offline", "--locked", "--format", "json", "--config"])
            .arg(&config)
            .args(["check", "licenses"])
            .current_dir(folder)
            .stdin(Stdio::null())
            .output()?;
        // Exit 4: findings, each a JSON line whose graph starts at the crate.
        let mut refused: BTreeMap<String, String> = BTreeMap::new();
        if done.status.code() == Some(4) {
            for line in lines(&done.stderr).filter(|l| re!(r#""severity":"error""#).is_match(l)) {
                let group = |m: &regex::bytes::Captures, n: usize| m.get(n).map(|g| text(g.as_bytes())).unwrap_or_default();
                if let Some(named) = re!(r#"^.*"graphs":\[\{"Krate":\{"name":"([^"]*)""#).captures(line) {
                    let span = re!(r#"^.*"labels":\[\{[^}]*"span":"([^"]+)""#).captures(line).map(|m| group(&m, 1));
                    let licence = span.unwrap_or_else(|| "no licence".to_string());
                    refused.entry(group(&named, 1)).or_insert(licence);
                }
            }
        }
        if !refused.is_empty() {
            found.extend(refused.into_iter().map(|(name, licence)| {
                (format!("{lock}:{name}"), format!("{licence}: not a licence the FSF lists as compatible with GPL-3.0"))
            }));
        } else if !done.status.success() {
            let code = done.status.code().map_or_else(|| "on a signal".to_string(), |c| c.to_string());
            found.push((lock.clone(), format!("cargo-deny exited {code}: a check that could not run")));
        }
    }
    Ok(())
}

/// A pyproject.toml that says outright that nothing is installed with it: a [project] table with no dependency, extra
/// or group, none left to the build backend (`dynamic`), and no [tool.*] table with a `group` key or one with "depend"
/// in it. `[build-system] requires` builds the package and is not installed with it, like a compiler.
fn installs_nothing(manifest: &str) -> bool {
    let Ok(data) = manifest.parse::<toml::Table>() else { return false };
    let Some(project) = data.get("project").and_then(toml::Value::as_table) else { return false };
    let empty = |value: Option<&toml::Value>| match value {
        None => true,
        Some(toml::Value::Array(list)) => list.is_empty(),
        Some(toml::Value::Table(table)) => table.is_empty(),
        Some(_) => false,
    };
    let left_open = match project.get("dynamic") {
        None => false,
        Some(toml::Value::Array(list)) => {
            list.iter().any(|v| matches!(v.as_str(), Some("dependencies" | "optional-dependencies")))
        }
        Some(_) => true,
    };
    let tools = match data.get("tool") {
        None => true,
        Some(toml::Value::Table(tools)) => tools
            .values()
            .filter_map(toml::Value::as_table)
            .flat_map(|t| t.keys())
            .all(|key| key != "group" && !key.contains("depend")),
        Some(_) => false,
    };
    !left_open
        && tools
        && empty(project.get("dependencies"))
        && empty(project.get("optional-dependencies"))
        && empty(data.get("dependency-groups"))
}

/// Each thing under a directory for vendored code, and each minified file, has a licence file of its own, or, for a
/// single file, one beside it or a notice in its first lines.
fn vendored(run: &mut Run) -> Result<Findings, Fail> {
    let is_notice = |name: &str| {
        let name = name.to_ascii_lowercase();
        re!(r"^(?:licen[cs]e|copying|copyright|notice|unlicense)(?:[._-]|$)|[._-](?:licen[cs]e|copying)(?:\.(?:txt|md))?$")
            .is_match(name.as_bytes())
    };
    let (mut units, mut with_notice, mut beside) = (HashSet::new(), HashSet::new(), HashSet::new());
    let mut files: Vec<(String, String)> = Vec::new();
    for path in run.tree.entries.iter().map(|e| text(&e.path)) {
        let parts: Vec<&str> = path.split('/').collect();
        let (name, folders) = parts.split_last().ok_or("a path without a name")?;
        let vendor = |folder: &&str| {
            matches!(
                folder.to_ascii_lowercase().as_str(),
                "vendor" | "vendored" | "third_party" | "third-party" | "3rdparty" | "extern" | "external"
            )
        };
        let folder = |count: usize| parts.iter().take(count).map(|p| format!("{p}/")).collect::<String>();
        match folders.iter().position(vendor) {
            Some(at) if at + 1 < folders.len() => {
                let unit = folder(at + 1) + parts.get(at + 1).copied().unwrap_or_default();
                if is_notice(name) {
                    with_notice.insert(unit.clone());
                }
                units.insert(unit);
            }
            _ if is_notice(name) => {
                beside.insert(folder(folders.len()));
            }
            Some(at) => files.push((path.clone(), folder(at + 1))),
            None if re!(r"\.min\.(?:js|css)$").is_match(path.to_ascii_lowercase().as_bytes()) => {
                files.push((path.clone(), folder(folders.len())))
            }
            None => {}
        }
    }
    let mut bare: Vec<String> = units.difference(&with_notice).cloned().collect();
    for (path, _) in files.iter().filter(|(_, folder)| folder.is_empty() || !beside.contains(folder)) {
        let data = run.file(path)?.unwrap_or_default();
        if !re!(r"(?i)copyright|licen[cs]e").is_match(data.get(..4096).unwrap_or(&data)) {
            bare.push(path.clone());
        }
    }
    bare.sort();
    Ok(bare.into_iter().map(|place| (place, "vendored without its licence notice".to_string())).collect())
}

#[cfg(test)]
mod tests {
    use super::installs_nothing;

    #[test]
    fn a_manifest_that_installs_nothing_says_so() {
        for (more, nothing) in [
            ("", true),
            ("dependencies = []\n[build-system]\nrequires = [\"setuptools\"]\n[tool.ruff]\nline-length = 1", true),
            ("dependencies = [\"requests\"]", false),
            ("dynamic = [\"dependencies\"]", false),
            ("dynamic = [\"version\"]", true),
            ("[project.optional-dependencies]\nall = [\"rich\"]", false),
            ("[dependency-groups]\ndev = [\"pytest\"]", false),
            ("[tool.poetry.group.dev]\nx = 1", false),
            ("[tool.poetry.dev-dependencies]\nx = 1", false),
            ("dependencies = [", false),
        ] {
            assert_eq!(installs_nothing(&format!("[project]\nname = \"x\"\n{more}\n")), nothing, "{more}");
        }
        assert!(!installs_nothing("[tool.ruff]\nline-length = 1\n"));
    }
}
