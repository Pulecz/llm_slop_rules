// SPDX-License-Identifier: GPL-3.0-or-later
//! The short checks: the identity of every commit, the files HEAD must have, and the gate, which is the owner's
//! read-through record and auditer's stamp.
use crate::git::{Fail, lines, on_its_own, text};
use crate::{Run, re};
use std::collections::HashSet;
use std::process::{Command, Stdio};

/// The commits that a merge brought in: not on the owner's own line, which goes from each commit to its first parent.
/// With `--rev` what that commit adds to HEAD too, since it is asked about before its merge.
fn brought(run: &Run) -> Result<HashSet<Vec<u8>>, Fail> {
    let (Some(head), Some(own)) = (run.head.as_deref(), run.own.as_deref()) else { return Ok(HashSet::new()) };
    let line = run.git.read(&["rev-list", "--first-parent", own])?;
    let line: HashSet<&[u8]> = lines(&line).collect();
    let all = run.git.read(&["rev-list", head, own])?;
    Ok(lines(&all).filter(|id| !line.contains(id)).map(<[u8]>::to_vec).collect())
}

/// Every author, committer and tagger is the clone's public address, at +0000. Once per value. In a commit that a merge
/// brought in it may be somebody else, at an offset of their own, once a `contributor` row lets them in: an address
/// nobody has looked at can be an old one of the owner's that is on no list. The owner's own names fail with a row too.
pub fn identity(run: &mut Run) -> Result<(), Fail> {
    let (before, mut listed, mut guests) = (run.out.fails, HashSet::new(), 0);
    let mail = if run.public.mail.is_empty() { "unset".to_string() } else { run.public.mail.clone() };
    if run.has_commits {
        // Between the fields the one byte no address can hold.
        let format = "--format=%H%x00%h%x00%an%x00%ae%x00%ad%x00%cn%x00%ce%x00%cd";
        let log = run.git.read(&run.revisions(&["log", "--reverse", "--date=format:%z", format]))?;
        let (brought, known) = (brought(run)?, run.contributors()?);
        for commit in &known.unknown {
            run.out.say("FAIL", "identity", &format!(".release-check: the contributor row's {commit} is no commit here"));
        }
        let mut seen = HashSet::new();
        for line in lines(&log) {
            let fields: Vec<&[u8]> = line.split(|b| *b == 0).collect();
            let [id, short, author, author_mail, authored, committer, committer_mail, committed] = fields[..] else {
                return Err("git listed a commit in a form this program does not know".into());
            };
            for (role, name, address, offset) in
                [("author", author, author_mail, authored), ("committer", committer, committer_mail, committed)]
            {
                if address != mail.as_bytes() && brought.contains(id) && !run.is_owner(name, address) {
                    let short = text(short);
                    match (listed.insert(address.to_vec()), known.has(address)) {
                        (false, _) => {}
                        (true, true) => {
                            guests += 1;
                            run.out.say("LIST", "identity", &format!("{role} {short}: a contributor's, by a merge"));
                        }
                        (true, false) => {
                            let what = "somebody new, by a merge: look who it is, and if it is no old name of yours, add the row";
                            let row = format!("contributor<TAB>{short}<TAB><why>");
                            run.out.say("FAIL", "identity", &format!("{role} {short}: {what} {row}"));
                        }
                    }
                    continue;
                }
                for (class, value, right) in [("identity", address, mail.as_str()), ("offset", offset, "+0000")] {
                    if value != right.as_bytes() && seen.insert((class, role, value)) {
                        run.out.say("FAIL", class, &format!("{role} {}", text(short)));
                    }
                }
            }
        }
    }
    for (name, tag) in run.tags()? {
        let name = run.shown(&name);
        // <name> <<address>> <seconds> <offset>; a tag without one has no address that is right.
        let tagger = lines(&tag).take_while(|l| !l.is_empty()).find_map(|l| l.strip_prefix(b"tagger ")).unwrap_or_default();
        if !tagger.rsplitn(3, |b| *b == b' ').nth(2).is_some_and(|who| who.ends_with(format!(" <{mail}>").as_bytes())) {
            run.out.say("FAIL", "identity", &format!("tagger {name}"));
        }
        if !tagger.ends_with(b" +0000") {
            run.out.say("FAIL", "offset", &format!("tagger {name}"));
        }
    }
    run.out.line(&format!("identity: {} FAIL, {guests} LIST", run.out.fails - before));
    Ok(())
}

/// How many lines of one document are named; the others are counted.
const SHOWN: usize = 20;
/// How many documents are named so.
const DOCUMENTS: usize = 100;

/// A document without what the patterns find, its line breaks kept, so that the numbers of the lines stay.
fn without(document: &[u8], patterns: &[&regex::bytes::Regex]) -> Vec<u8> {
    let breaks = |found: &regex::bytes::Captures| found[0].iter().filter(|b| **b == b'\n').copied().collect::<Vec<u8>>();
    patterns.iter().fold(document.to_vec(), |shown, pattern| pattern.replace_all(&shown, breaks).into_owned())
}

/// The lines of a README that show a GIF, unless it stands in for a film it links to. Markdown and HTML, not in a
/// fenced block.
fn unpausable(readme: &[u8]) -> Vec<usize> {
    let shown = without(
        readme,
        &[
            re!(r"(?ms)^ *```.*?^ *```"),
            re!(r"(?i)\[!\[[^\]]*\]\([^)]*\.gif[^)]*\)\]\([^)]*\.(?:webm|mp4)[^)]*\)"),
            re!(r#"(?i)<a\s[^>]*\.(?:webm|mp4)[^>]*>\s*<img\s[^>]*\.gif[^>]*>\s*</a>"#),
        ],
    );
    let gif = re!(r"(?i)!\[[^\]]*\]\([^)]*\.gif\b[^)]*\)|<img\s[^>]*\.gif\b[^>]*>");
    // Counted on from the one before: each from the top, ten million pictures took hours.
    let (mut line, mut from) = (1, 0);
    let number = |found: regex::bytes::Match| {
        line += shown[from..found.start()].iter().filter(|b| **b == b'\n').count();
        from = found.start();
        line
    };
    gif.find_iter(&shown).map(number).collect()
}

/// The lines of a README that promise what comes with the first tag: the project's own package in the AUR, its own release
/// page, a version to be filled in where a command is shown. A line that says `yet` tells the reader so. The project is
/// called what the first heading calls it; the packages and the pages of others are there already.
fn promised(readme: &[u8]) -> Vec<usize> {
    let Some(name) = re!(r"(?m)^# +([\w.-]+)").captures(readme).map(|found| found[1].to_ascii_lowercase()) else {
        return Vec::new();
    };
    let (mut fenced, mut found) = (false, Vec::new());
    for (number, line) in (1..).zip(lines(readme)) {
        if re!(r"^\s*(?:```|~~~)").is_match(line) {
            fenced = !fenced;
            continue;
        }
        let small = line.to_ascii_lowercase();
        let named = small.split(|b| !b.is_ascii_alphanumeric() && !b"_.-".contains(b)).any(|word| word == name);
        let page = re!(r"github\.com/[\w.-]+/([\w.-]+)/releases\b").captures_iter(&small).any(|page| page[1] == name[..]);
        let blank = re!(r"\b(?:TAG|VERSION)\b|<(?:tag|version)>|\bv?X\.Y\b");
        let shown =
            if fenced { blank.is_match(line) } else { re!(r"`[^`]+`").find_iter(line).any(|c| blank.is_match(c.as_bytes())) };
        if (named && re!(r"\baur\b").is_match(&small) || page || shown) && !re!(r"\byet\b").is_match(&small) {
            found.push(number);
        }
    }
    found
}

/// The lines of a document that hold the row of dashes under a table's heading and something else beside it: a tool that
/// wraps text took the table for a paragraph. Not in a fenced block, nor between backquotes.
fn wrapped(document: &[u8]) -> Vec<usize> {
    let shown = without(document, &[re!(r"(?ms)^ *```.*?^ *```"), re!(r"`[^`\n]+`")]);
    let dashes = re!(r"\| *:?-{3,}:? *\|");
    let alone = re!(r"^[\s>]*\|?(?:\s*:?-+:?\s*\|)+(?:\s*:?-+:?)?\s*$");
    (1..)
        .zip(lines(&shown))
        .filter(|(_, line)| dashes.is_match(line) && !alone.is_match(line))
        .map(|(number, _)| number)
        .collect()
}

pub fn presence(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    match run.file("LICENSE")? {
        None => run.out.say("FAIL", "presence", "LICENSE missing"),
        Some(licence)
            if !re!(r"GNU (?:AFFERO )?GENERAL PUBLIC LICENSE").is_match(&licence) || !re!(r"Version 3").is_match(&licence) =>
        {
            run.out.say("FAIL", "presence", "LICENSE is not GPL-3.0 or AGPL-3.0; a base licence's D-row is not checked yet");
        }
        Some(_) => {}
    }
    for name in ["CLAUDE.md", "DESIGN.md", "JOURNAL.md"] {
        if !run.tree.has(name) {
            run.out.say("FAIL", "presence", &format!("{name} missing"));
        }
    }
    if !run.tree.entries.iter().any(|e| e.path.starts_with(b"docs/journal/")) {
        run.out.say("FAIL", "presence", "docs/journal/ missing");
    }
    let foreign = run.tree.entries.iter().filter(|e| re!(r"(?:^|/)reference/").is_match(&e.path)).count();
    if foreign > 0 {
        run.out.say(
            "FAIL",
            "presence",
            &format!("{foreign} files tracked under a reference/ directory (read-only checkouts stay untracked)"),
        );
    }
    let untagged = lines(&run.git.read(&["for-each-ref", "--count=1", "refs/tags"])?).next().is_none();
    let readme = |path: &[u8]| re!(r"(?:^|/)README\.md$").is_match(path);
    let promises = |path: &[u8]| path == b"README.md" && untagged;
    let ask = |path: &[u8], document: &[u8]| {
        let mut seen: Vec<(usize, &str)> = Vec::new();
        if readme(path) {
            let what = "a GIF, which nobody can pause: link it to the film, a .webm or .mp4";
            seen.extend(unpausable(document).into_iter().map(|number| (number, what)));
        }
        if promises(path) {
            let what = "a package, a release page or a version to fill in, and there is no tag: say what works today";
            seen.extend(promised(document).into_iter().map(|number| (number, what)));
        }
        let what = "a table wrapped into text, so it shows as text: give each row its own line again";
        seen.extend(wrapped(document).into_iter().map(|number| (number, what)));
        let more = seen.len().saturating_sub(SHOWN);
        seen.truncate(SHOWN);
        (seen, more)
    };
    let kind = |path: &[u8]| u8::from(readme(path)) + u8::from(promises(path));
    let mut named = 0;
    for (path, said) in run.asked(|path| path.ends_with(b".md"), ask, kind)? {
        let (seen, more) = &*said;
        named += usize::from(!seen.is_empty());
        if seen.is_empty() || named > DOCUMENTS {
            continue;
        }
        let name = run.shown(&path);
        for (number, what) in seen {
            run.out.say("WARN", "presence", &format!("{name}:{number}: {what}"));
        }
        if *more > 0 {
            run.out.say("WARN", "presence", &format!("{name}: {more} more lines like these"));
        }
    }
    if named > DOCUMENTS {
        run.out.say("WARN", "presence", &format!("{} more documents with lines like these", named - DOCUMENTS));
    }
    run.out.line(&format!("presence: {} FAIL", run.out.fails - before));
    Ok(())
}

pub fn gate(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    let head = run.head.clone().unwrap_or_default();
    match run.rulings.read_through.clone() {
        None => run.out.say(
            "FAIL",
            "gate",
            "no read-through record in .release-check: a candidate pass over the whole repo, ruled by the owner",
        ),
        Some(record) => {
            let commit = run.git.commit(&record)?;
            match commit {
                Some(commit) if run.git.ask(&["merge-base", "--is-ancestor", &commit, &head])?.is_some() => {
                    // What each commit between them changed, one that merges too (-c: what is in none of its
                    // parents), and what is another file now.
                    let whole = ["-z", "--name-only", "--no-renames", "--ignore-submodules=none"];
                    let between = format!("{commit}..{head}");
                    let mut since = run.git.read(&[&["log", "-c", "--format="], &whole[..], &[&between]].concat())?;
                    since.push(0);
                    since.extend(run.git.read(&[&["diff-tree", "-r"], &whole[..], &[&commit, &head]].concat())?);
                    if since.split(|b| *b == 0).any(|p| !matches!(p, b"" | b".release-check" | b".auditer-stamp")) {
                        let short = |id: &str| run.git.line(&["rev-parse", "--short=12", id]).map(Option::unwrap_or_default);
                        let range = format!("{}..{}", short(&commit)?, short(&head)?);
                        run.out.say(
                            "FAIL",
                            "gate",
                            &format!("commits after the read-through record change more than .release-check and .auditer-stamp: a candidate pass over the lines added in {range}"),
                        );
                    }
                }
                _ => run.out.say("FAIL", "gate", "read-through record names no ancestor of HEAD"),
            }
        }
    }
    stamp(run)?;
    run.out.line(&format!("gate: {} FAIL", run.out.fails - before));
    Ok(())
}

/// auditer's verify call: exit 0 the stamp holds, 1 it does not (one reason per stderr line, no finding text), anything
/// else a check that could not run. -P keeps the current directory off sys.path.
fn stamp(run: &mut Run) -> Result<(), Fail> {
    if run.named && run.head != run.git.line(&["rev-parse", "-q", "--verify", "HEAD^{commit}"])? {
        run.out.say("FAIL", "gate", "auditer stamp: it is verified at HEAD, and --rev names another commit");
        return Ok(());
    }
    let Some(auditer) = std::env::var_os("PUBLIC_RELEASE_AUDITER").filter(|a| std::path::Path::new(a).is_dir()) else {
        run.out.say("FAIL", "gate", "auditer stamp: no auditer checkout (PUBLIC_RELEASE_AUDITER)");
        return Ok(());
    };
    let done = on_its_own(&mut Command::new("python"))
        .args(["-P", "-m", "fuguhiki", "own", "stamp", "verify", "--repo"])
        .arg(&run.git.dir)
        .env("PYTHONPATH", auditer)
        .stdin(Stdio::null())
        .output();
    let (code, reasons) = match done {
        Ok(done) => (done.status.code(), text(&done.stderr)),
        Err(_) => (Some(127), String::new()),
    };
    match code {
        Some(0) => {}
        Some(1) if reasons.is_empty() => run.out.say("FAIL", "gate", "auditer stamp: does not hold, no reason given"),
        Some(1) => reasons.lines().for_each(|reason| run.out.say("FAIL", "gate", &format!("auditer stamp: {reason}"))),
        code => {
            let code = code.map_or_else(|| "on a signal".to_string(), |c| c.to_string());
            run.out.say("FAIL", "gate", &format!("auditer stamp: the verify call exited {code}"));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::{promised, unpausable, wrapped};

    #[test]
    fn a_gif_is_named_unless_it_links_to_the_film() {
        for (readme, lines) in [
            ("# x\n![demo](demo/film.gif)\n", vec![2]),
            ("![a](a.GIF \"title\") and ![b](b.gif?raw=1)", vec![1, 1]),
            ("<p>\n<img src=\"a.gif\" width=\"3\">\n</p>", vec![2]),
            ("[![demo](demo/film.gif)](demo/film.webm)\n![x](x.gif)", vec![2]),
            ("<a href=\"film.mp4\">\n  <img src=\"film.gif\">\n</a>\n![x](x.gif)", vec![4]),
            ("[![demo](demo/film.gif)](https://example.org/page)", vec![1]),
            ("[![demo](demo/film.png)](demo/film.webm)\n![p](p.png)\n[a link](x.gif)\n", vec![]),
            ("```\n![demo](film.gif)\n```\ntext\n![y](y.gif)\n", vec![5]),
            ("![a](my.gifts.png)", vec![]),
            ("![a](a.gif)\n\n![b](b.gif) ![c](c.gif)\n\n![d](d.gif)", vec![1, 3, 3, 5]),
        ] {
            assert_eq!(unpausable(readme.as_bytes()), lines, "{readme}");
        }
    }

    #[test]
    fn what_comes_with_the_first_tag_is_named() {
        for (readme, lines) in [
            ("# Tool\nInstall `tool` from the AUR.\n`other-tool` is in the AUR\nThe AUR has helpers.\n", vec![2]),
            ("# tool\nThere is no package yet: `tool` comes to the AUR later.\n", vec![]),
            ("# tool\n[a](https://github.com/x/tool/releases) [b](https://github.com/x/other/releases)\n", vec![2]),
            ("# tool\n[b](https://github.com/x/other/releases), https://github.com/x/tool/issues\n", vec![]),
            ("# tool\nRun `nix run github:x/tool/TAG -- FILE`.\nEach TAG is signed.\n`v1.2`, `<version>`\n", vec![2, 4]),
            ("# tool\n```\ngit checkout vX.Y.Z\ntool FILE\n```\nvX.Y.Z\n", vec![3]),
            ("no heading, tool in the AUR\n", vec![]),
        ] {
            assert_eq!(promised(readme.as_bytes()), lines, "{readme}");
        }
    }

    #[test]
    fn a_table_wrapped_into_text_is_named() {
        for (document, lines) in [
            ("| a | b |\n|---|---|\n| 1 | 2 |\n", vec![]),
            ("a | b\n--- | ---\n1 | 2\n\n> | a |\n> |:---:|\n", vec![]),
            ("text\n| a | b | |---|---| | 1 | 2 |\n", vec![2]),
            ("| a | b | | :--- |\n---: | | 1 | 2 |\n", vec![1]),
            ("```\n| a | |---| x\n```\nas in `| a | |---| x`\nx |---|\n", vec![5]),
        ] {
            assert_eq!(wrapped(document.as_bytes()), lines, "{document}");
        }
    }
}
