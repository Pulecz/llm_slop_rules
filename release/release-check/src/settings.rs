// SPDX-License-Identifier: GPL-3.0-or-later
//! The settings of the project's own checks (llm_slop_rules' `standard.toml`). The standard's check script is asked,
//! never the file read here: the script alone knows which file wins. It is the one beside this program, never the
//! project's own copy, which a stranger may have changed, and runs in a folder that holds the commit's standard.toml.
use crate::git::{Fail, Scratch, lines, on_its_own, text};
use crate::{Run, re};
use std::process::{Command, Stdio};

/// Where a project keeps its copy.
const SCRIPT: &str = "scripts/check-standard.sh";

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    let own = run.file("standard.toml")?;
    // A project whose copy is from before `--settings` has none.
    let has_any = own.is_some() || run.file(SCRIPT)?.is_some_and(|script| re!(r"(?m)^ *--settings\)").is_match(&script));
    let script = std::env::var_os("RELEASE_CHECK_STANDARD").filter(|path| std::path::Path::new(path).is_file());
    if has_any && script.is_none() {
        run.out.say("FAIL", "settings", "no templates/check-standard.sh beside release/: a check that could not run");
    }
    if let Some(script) = script.filter(|_| has_any) {
        let folder = Scratch::new("settings")?;
        if let Some(own) = own {
            std::fs::write(folder.path().join("standard.toml"), own)?;
        }
        let said = on_its_own(&mut Command::new("sh"))
            .arg(script)
            .arg("--settings")
            .current_dir(folder.path())
            .env("GIT_CEILING_DIRECTORIES", folder.path().parent().unwrap_or(folder.path()))
            .stdin(Stdio::null())
            .stderr(Stdio::null())
            .output()?;
        if said.status.success() {
            for setting in from_elsewhere(&said.stdout) {
                run.out.say(
                    "FAIL",
                    "settings",
                    &format!("{setting} is not from standard.toml: in a stranger's clone this check acts another way"),
                );
            }
        } else {
            run.out.say(
                "FAIL",
                "settings",
                &format!("standard.toml is refused; `sh {SCRIPT} --settings` says which line, such as a path on this machine"),
            );
        }
    }
    run.out.line(&format!("settings: {} FAIL", run.out.fails - before));
    Ok(())
}

/// The settings that change a check and come from the owner's own file or an old variable. The others are about the
/// machine or about how a session reports.
fn from_elsewhere(said: &[u8]) -> Vec<String> {
    let row = re!(r"^settings: ((?:docs|code|checks|commits|todo_human|rules)\.[a-z0-9_]+) = .* \((.*)\)$");
    lines(said)
        .filter_map(|line| row.captures(line))
        .filter(|found| !found.get(2).is_some_and(|from| from.as_bytes().starts_with(b"standard.toml:")))
        .filter_map(|found| found.get(1).map(|setting| text(setting.as_bytes())))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::from_elsewhere;

    #[test]
    fn a_check_is_set_in_the_project() {
        let said = b"settings: read standard.toml; read /h/config.toml\n\
            settings: docs.width = 92 (standard.toml:3)\n\
            settings: commits.email = \"a (b)\" (/h/config.toml:4)\n\
            settings: docs.claude_bytes = 9 (STANDARD_X, an old variable)\n\
            settings: close.commits = \"off\" (/h/config.toml:48)\n\
            settings: auditer.path = \"/a\" (/h/config.toml:73)\n\
            settings: 5 differ from the default, the rest at it (README \"Settings\")\n";
        assert_eq!(from_elsewhere(said), ["commits.email", "docs.claude_bytes"]);
    }
}
