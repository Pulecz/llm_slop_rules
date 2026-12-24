// SPDX-License-Identifier: GPL-3.0-or-later
//! The PKGBUILD as makepkg reads it. It is the owner's own file, so its top-level lines may run.
use crate::git::{Fail, Git, Scratch, lines, text};
use crate::{Run, credit, re};
use std::path::Path;
use std::process::{Command, Stdio};

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    match (run.pkgbuild.clone(), run.pkgbuild_text.clone()) {
        (None, _) if run.rulings.no_package => {}
        (None, _) => run.out.say("FAIL", "aur", "no PKGBUILD named (PUBLIC_RELEASE_PKGBUILD) and no `aur none` row"),
        (Some(_), None) => run.out.say("FAIL", "aur", "the PKGBUILD named is not readable"),
        (Some(_), Some(_)) if crate::program("makepkg").is_none() => {
            run.out.say("FAIL", "aur", "makepkg not found: a check that could not run")
        }
        (Some(path), Some(file)) => package(run, &path, &file)?,
    }
    run.out.line(&format!("aur: {} FAIL", run.out.fails - before));
    Ok(())
}

fn package(run: &mut Run, path: &Path, file: &[u8]) -> Result<(), Fail> {
    let scratch = Scratch::new("aur")?;
    std::fs::write(scratch.path().join("PKGBUILD"), file)?;
    let made = Command::new("makepkg")
        .arg("--printsrcinfo")
        .current_dir(scratch.path())
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()?;
    if !made.status.success() || made.stdout.is_empty() {
        run.out.say("FAIL", "aur", "makepkg cannot read the PKGBUILD: a check that could not run");
        return Ok(());
    }
    let info = text(&made.stdout);
    let version = info.lines().find_map(|l| l.strip_prefix("\tpkgver = ")).unwrap_or_default().to_string();
    let tag = format!("refs/tags/v{version}");
    let tagged = run.git.ask(&["rev-parse", "-q", "--verify", &tag])?.is_some();
    match std::fs::read(path.with_file_name(".SRCINFO")) {
        Ok(beside) if beside == made.stdout => {}
        Ok(_) => run.out.say("FAIL", "aur", ".SRCINFO is not what makepkg --printsrcinfo prints"),
        Err(_) => run.out.say("WARN", "aur", "no .SRCINFO beside the PKGBUILD; the AUR needs one"),
    }
    for (level, what) in judge(&info, &version, tagged) {
        run.out.say(level, "aur", &what);
    }
    if tagged && re!(r"source.*#tag=v").is_match(info.as_bytes()) && info.contains(&format!("#tag=v{version}")) {
        let sum = archive_sum(run, &tag)?;
        if !info.lines().any(|l| l.contains("sha256sums") && l.ends_with(&format!(" = {sum}"))) {
            run.out.say("FAIL", "aur", "no sha256 sum is the tag's");
        }
    }
    // Its opening comment, blank lines before it skipped.
    let block: Vec<Vec<u8>> = lines(file)
        .skip_while(|l| l.iter().all(|b| *b == b' '))
        .take_while(|l| l.starts_with(b"#") || l.iter().all(|b| *b == b' '))
        .filter(|l| l.starts_with(b"#"))
        .map(|l| re!(r"^#+ ?").replace(l, b"".as_slice()).into_owned())
        .collect();
    for what in credit::missing(&block.join(b"\n".as_slice()), &run.writers, &run.public.name, false) {
        run.out.say("FAIL", "credit", &format!("the PKGBUILD's opening comment: {what}"));
    }
    Ok(())
}

/// The sha256 of the tag's archive, as makepkg takes it: in a clone, where no setting of this repo is and so none of
/// the filters it may name.
fn archive_sum(run: &Run, tag: &str) -> Result<String, Fail> {
    let ask = |args: &[&str]| run.git.line(args).map(Option::unwrap_or_default);
    let folder = Scratch::new("archive")?;
    let clone = Git { dir: folder.path().to_path_buf() };
    let format = format!("--object-format={}", ask(&["rev-parse", "--show-object-format"])?);
    clone.read(&["init", "-q", "--bare", "--template=", &format])?;
    let objects = ask(&["rev-parse", "--path-format=absolute", "--git-path", "objects"])?;
    std::fs::create_dir_all(folder.path().join("objects/info"))?;
    std::fs::write(folder.path().join("objects/info/alternates"), objects + "\n")?;
    let mut git = clone
        .command(&["-c", "core.abbrev=no", "archive", "--format=tar", &ask(&["rev-parse", tag])?])
        .stdout(Stdio::piped())
        .spawn()?;
    let archive = git.stdout.take().ok_or("no pipe from git")?;
    let sum = Command::new("sha256sum").stdin(archive).output()?;
    if !git.wait()?.success() || !sum.status.success() {
        return Err("the sum of the tag's archive cannot be made".into());
    }
    Ok(text(&sum.stdout).split(' ').next().unwrap_or_default().to_string())
}

/// The fields of a .SRCINFO.
fn judge(info: &str, version: &str, tagged: bool) -> Vec<(&'static str, String)> {
    let mut out: Vec<(&str, String)> = Vec::new();
    let (mut description, mut sources, mut own, mut archive, mut strong, mut skipped, mut unfilled) = ("", 0, 0, false, 0, 0, 0);
    for (key, value) in info.lines().filter_map(|l| l.split_once(" = ")).map(|(k, v)| (k.trim_start_matches([' ', '\t']), v)) {
        let of = |name: &str| key.strip_prefix(name).is_some_and(|rest| rest.is_empty() || rest.starts_with('_'));
        if key == "pkgdesc" {
            description = value;
        } else if of("source") {
            sources += 1;
            let url = text(&re!(r"^[^:/]*::").replace(value.as_bytes(), b"".as_slice()));
            let not_tag = ("FAIL", "a source is not from the tag v<pkgver>".to_string());
            if re!(r"^(?:git|hg|svn|bzr|fossil)[+:]").is_match(url.as_bytes()) {
                match re!(r"^.*[#&]tag=([^?&]*)").captures(url.as_bytes()).and_then(|m| m.get(1)).map(|m| text(m.as_bytes())) {
                    None => out.push(("FAIL", "a source follows a branch or a commit, not the tag".to_string())),
                    Some(tag) if tag != format!("v{version}") => out.push(not_tag),
                    Some(_) => own += 1,
                }
            } else if url.contains("://") {
                if url.contains(&format!("v{version}.")) || url.contains(&format!("v{version}/")) {
                    own += 1;
                    archive = true;
                } else {
                    out.push(not_tag);
                }
            }
        }
        if ["sha256sums", "sha512sums", "sha384sums", "sha224sums", "b2sums"].into_iter().any(of) {
            strong += 1;
        }
        if re!(r"sums(?:_|$)").is_match(key.as_bytes()) {
            if value == "SKIP" {
                skipped += 1;
            } else if value.len() < 8 || !value.bytes().all(|b| matches!(b, b'0'..=b'9' | b'a'..=b'f')) {
                unfilled += 1;
            }
        }
    }
    let mut fail = |what: String| out.push(("FAIL", what));
    if own == 0 {
        fail("no source is the release tag".to_string());
    }
    if skipped > 0 {
        fail(format!("{skipped} sums are SKIP"));
    }
    if strong < sources {
        fail("a source has no sha256 or stronger sum".to_string());
    }
    if !description.ends_with("(vibecoded)") {
        fail("pkgdesc does not end in \"(vibecoded)\"".to_string());
    }
    if description.len() > 80 {
        fail(format!("pkgdesc is {} characters, over 80", description.len()));
    }
    if unfilled > 0 {
        out.push((
            if tagged { "FAIL" } else { "WARN" },
            format!("{unfilled} sums are no sums yet; run updpkgsums once the tag exists"),
        ));
    }
    if !tagged {
        out.push((
            "WARN",
            "the tag v<pkgver> does not exist yet: run this check again after updpkgsums, before the upload".to_string(),
        ));
    } else if archive {
        out.push(("WARN", "the sum of a downloaded archive is not compared with the tag".to_string()));
    }
    out
}

#[cfg(test)]
mod tests {
    use super::judge;

    fn faults(source: &str, sums: &str, tagged: bool) -> String {
        let info = format!("pkgbase = demo\n\tpkgdesc = A demo (vibecoded)\n\tpkgver = 1.0\n\tsource = {source}\n\t{sums}\n");
        judge(&info, "1.0", tagged).into_iter().map(|(level, what)| format!("{level} {what}\n")).collect()
    }

    #[test]
    fn a_source_is_the_tag() {
        let good = "sha256sums = 0123456789abcdef";
        for (source, clean) in [
            ("git+https://x.test/demo.git#tag=v1.0", true),
            ("demo::git+https://x.test/demo.git#tag=v1.0?signed", true),
            ("git+https://x.test/demo.git#tag=v1.1", false),
            ("git+https://x.test/demo.git#commit=abc", false),
            ("https://x.test/archive/v1.0.tar.gz", true),
            ("https://x.test/archive/v1.01.tar.gz", false),
        ] {
            assert_eq!(!faults(source, good, true).contains("FAIL"), clean, "{source}");
        }
    }

    #[test]
    fn sums_are_real_and_strong() {
        let source = "git+https://x.test/demo.git#tag=v1.0";
        assert!(faults(source, "sha256sums = SKIP", true).contains("FAIL 1 sums are SKIP"));
        assert!(faults(source, "md5sums = 0123456789abcdef", true).contains("FAIL a source has no sha256"));
        assert!(faults(source, "sha256sums = <later>", true).contains("FAIL 1 sums are no sums yet"));
        assert!(faults(source, "sha256sums = <later>", false).contains("WARN 1 sums are no sums yet"));
    }
}
