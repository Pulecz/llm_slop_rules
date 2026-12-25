// SPDX-License-Identifier: GPL-3.0-or-later
//! Private data: every blob the history holds, commit and tag messages, who made them, file and ref names,
//! the PKGBUILD, and what binary files hold and say about themselves. A finding prints its place, never the text.
use crate::git::{Fail, lines, text};
use crate::names::Names;
use crate::rulings::Contributors;
use crate::{Run, metadata, re, wording};
use std::collections::{HashMap, HashSet};

struct Finding {
    class: String,
    place: String,
    path: Vec<u8>,
}

/// The findings, and how many of each class a path holds: that is what an accept row rules.
#[derive(Default)]
struct Ledger {
    findings: Vec<Finding>,
    per_path: HashMap<(String, Vec<u8>), usize>,
}

impl Ledger {
    fn add(&mut self, class: &str, place: String, path: &[u8]) {
        if !path.is_empty() {
            *self.per_path.entry((class.to_string(), path.to_vec())).or_default() += 1;
        }
        self.findings.push(Finding { class: class.to_string(), place, path: path.to_vec() });
    }

    fn all(&mut self, hits: &[&str], place: &str, path: &[u8]) {
        for class in hits {
            self.add(class, place.to_string(), path);
        }
    }
}

/// File or ref names. One that holds a hit is printed as `path#N`, N its line in the sorted list.
struct Masked {
    what: &'static str,
    numbers: HashMap<Vec<u8>, usize>,
    count: usize,
}

impl Masked {
    fn new(what: &'static str, list: impl IntoIterator<Item = Vec<u8>>, names: &Names, ledger: &mut Ledger) -> Masked {
        let mut masked = Masked { what, numbers: HashMap::new(), count: 0 };
        for name in list {
            masked.add(name, names, ledger);
        }
        masked
    }

    fn add(&mut self, name: Vec<u8>, names: &Names, ledger: &mut Ledger) {
        self.count += 1;
        let hits = names.hits(&name);
        if !hits.is_empty() {
            ledger.all(&hits, &format!("{0}-name {0}#{1}", self.what, self.count), b"");
            self.numbers.insert(name, self.count);
        }
    }

    fn show(&self, name: &[u8]) -> String {
        self.numbers.get(name).map_or_else(|| text(name), |number| format!("{}#{number}", self.what))
    }
}

fn level(class: &str) -> &'static str {
    match class {
        "ip" | "mac" | "home-path" | "metadata-offset" => "WARN",
        "binary" => "LIST",
        _ => "FAIL",
    }
}

/// The classes `--counts` prints, in this order.
const ORDER: [&str; 14] = [
    "token",
    "name",
    "home",
    "host",
    "git-name",
    "git-email",
    "path",
    "home-path",
    "mail",
    "ip",
    "mac",
    "metadata",
    "metadata-offset",
    "binary",
];

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let mut ledger = Ledger::default();
    // The next check looks for claims in the same old files: they are read once for both.
    let mut old = run.wording_follows.then(wording::Old::default);
    let (paths, tagged) = history(run, &mut ledger, old.as_mut())?;
    run.old_claims = old;
    if !run.staged {
        commits(run, &mut ledger)?;
    }
    let names = &run.names;
    for (number, line) in run.pkgbuild_text.as_deref().map(lines).into_iter().flatten().enumerate() {
        ledger.all(&names.hits(line), &format!("aur PKGBUILD:{}", number + 1), b"");
    }
    // A commit hook has a second, and exiftool alone takes longer: a picture is looked into before the push.
    if !run.staged {
        embedded(run, &mut ledger, &paths, tagged)?;
    }

    // The accept rows: a path's rows rule it at their exact count. That count holds the history's versions too, so
    // over the staged files alone it is the most they may have.
    let (mut ruled, mut accepted, mut fails, mut warns, mut lists) = (HashSet::new(), 0, 0, 0, 0);
    if run.names.public_listed {
        fails += 1;
        run.out.say("FAIL", "setup", "the clone's public name or login is on the tokens list or the label map");
    }
    for row in run.rulings.accept.iter().filter(|row| !matches!(row.class.as_str(), "wording" | "licence" | "vendored")) {
        let key = (row.class.clone(), row.path.clone());
        let found = ledger.per_path.get(&key).copied().unwrap_or(0);
        if found == row.count || (run.staged && found < row.count) {
            accepted += found;
            ruled.insert(key);
        } else {
            fails += 1;
            run.out.say(
                "FAIL",
                "accept-mismatch",
                &format!("{} {}: ruled {}, found {found}", run.shown(row.class.as_bytes()), run.shown(&row.path), row.count),
            );
        }
    }
    let mut count: HashMap<&str, usize> = HashMap::new();
    for finding in &ledger.findings {
        if !ruled.is_empty() && ruled.contains(&(finding.class.clone(), finding.path.clone())) {
            continue;
        }
        *count.entry(finding.class.split(':').next().unwrap_or_default()).or_default() += 1;
        let level = level(&finding.class);
        match level {
            "FAIL" => fails += 1,
            "WARN" => warns += 1,
            _ => lists += 1,
        }
        run.out.say(level, &finding.class, &finding.place);
    }
    if run.out.counts {
        for class in ORDER {
            run.out.line(&format!("count {class} {}", count.get(class).unwrap_or(&0)));
        }
    }
    run.out.line(&format!("private data: {fails} FAIL, {warns} WARN, {lists} LIST, {accepted} accepted"));
    Ok(())
}

/// Every blob once. What it was called and where it is: HEAD's tree, or only the history.
fn history(run: &Run, ledger: &mut Ledger, mut old: Option<&mut wording::Old>) -> Result<(Masked, Vec<metadata::File>), Fail> {
    let names = &run.names;
    let mut listed: Vec<Vec<u8>> = run.tree.entries.iter().map(|e| e.path.clone()).collect();
    let mut objects = Vec::new();
    if run.has_commits {
        // -c: a file that only a merge brought, too.
        let log = run.git.read(&run.revisions(&["log", "-z", "-c", "--no-renames", "--name-only", "--format="]))?;
        listed.extend(log.split(|b| *b == 0).filter(|p| !p.is_empty()).map(<[u8]>::to_vec));
        objects = run.git.read(&run.revisions(&["rev-list", "--objects", "--filter=object:type=blob"]))?;
    }
    listed.sort_unstable();
    listed.dedup();
    let known: HashSet<Vec<u8>> = listed.iter().cloned().collect();
    let mut paths = Masked::new("path", listed, names, ledger);

    let mut in_tree: HashMap<&[u8], &[u8]> = HashMap::new();
    for entry in run.tree.entries.iter().filter(|e| e.kind == b"blob") {
        in_tree.entry(&entry.id).or_insert(&entry.path);
    }
    let split = |line| <[u8]>::splitn(line, 2, |b| *b == b' ');
    let mut ids: Vec<(&[u8], &[u8])> = Vec::new();
    if run.staged {
        ids.extend(in_tree.iter().map(|(id, path)| (*id, *path)));
        ids.sort_unstable_by_key(|(_, path)| *path);
    }
    for line in lines(&objects) {
        let mut fields = split(line);
        let (id, path) = (fields.next().unwrap_or_default(), fields.next().unwrap_or_default());
        // Should `git log` have left one out.
        if !path.is_empty() && !known.contains(path) {
            paths.add(path.to_vec(), names, ledger);
        }
        ids.push((id, path));
    }
    // In a commit hook the binaries that are new: all of them, at every commit, are a list nobody reads.
    let before = match run.head.as_deref().filter(|_| run.staged) {
        Some(head) => crate::Tree::read(&run.git, head)?.entries,
        None => Vec::new(),
    };
    let known_before: HashSet<&[u8]> = before.iter().map(|e| e.id.as_slice()).collect();
    let mut with_metadata = Vec::new();
    let wanted: Vec<&[u8]> = ids.iter().map(|(id, _)| *id).collect();
    run.git.each(&wanted, |index, object| {
        let Some((id, old_path)) = ids.get(index) else { return Ok(()) };
        if object.kind != b"blob" {
            return Ok(());
        }
        let short = text(id.get(..12).unwrap_or(id));
        let (kind, path) = in_tree.get(id).map_or(("history", *old_path), |path| ("tree", *path));
        let binary = object.data.contains(&0);
        if binary || path.to_ascii_lowercase().ends_with(b".pdf") {
            with_metadata.push(metadata::File {
                id: id.to_vec(),
                short: short.clone(),
                path: path.to_vec(),
                size: object.data.len(),
            });
        }
        if binary && !known_before.contains(id) {
            ledger.add("binary", format!("binary {short} {}", paths.show(path)), path);
        }
        if let Some(old) = old.as_mut().filter(|_| kind == "history" && !binary) {
            old.look(run, index, id, path, &object.data);
        }
        names.scan_file(&object.data, |number, hits| {
            let place = match kind {
                "tree" => format!("tree {}:{number}", paths.show(path)),
                _ => format!("history {short} {}:{number}", paths.show(path)),
            };
            ledger.all(&hits, &place, path);
        });
        Ok(())
    })?;
    Ok((paths, with_metadata))
}

/// Commit and tag messages, and who made them, each person once.
fn commits(run: &Run, ledger: &mut Ledger) -> Result<(), Fail> {
    let (names, known) = (&run.names, run.contributors()?);
    let refs = run.git.read(&["for-each-ref", "--format=%(objecttype) %(refname)"])?;
    let named: Vec<(&[u8], &[u8])> =
        lines(&refs).filter_map(|l| l.iter().position(|b| *b == b' ').map(|at| (&l[..at], &l[at + 1..]))).collect();
    let masked =
        Masked::new("ref", named.iter().filter(|(_, name)| run.reads_ref(name)).map(|(_, name)| name.to_vec()), names, ledger);
    if run.has_commits {
        let log = run.git.read(&run.revisions(&["log", "--format=%x00%h%n%B"]))?;
        for commit in log.split(|b| *b == 0).skip(1) {
            let at = commit.iter().position(|b| *b == b'\n').unwrap_or(commit.len());
            let (short, message) = commit.split_at(at);
            names.scan(&known.without_in(message.get(1..).unwrap_or_default()), |number, hits| {
                ledger.all(&hits, &format!("message {}:{number}", text(short)), b"");
            });
        }
        let people = run.git.read(&run.revisions(&["log", "--reverse", "--format=%h%x00%an <%ae>%x00%cn <%ce>"]))?;
        let mut seen: HashSet<(&str, Vec<u8>)> = HashSet::new();
        for line in lines(&people) {
            let mut fields = line.split(|b| *b == 0);
            let short = text(fields.next().unwrap_or_default());
            for (role, person) in ["author", "committer"].into_iter().zip(fields) {
                if seen.insert((role, person.to_vec())) {
                    ledger.all(&names.hits(&known.without(person)), &format!("{role} {short}"), b"");
                }
            }
        }
        headers(run, ledger, &known, &mut seen)?;
    }
    for (name, tag) in run.tags()? {
        let end = tag.windows(2).position(|pair| pair == b"\n\n").unwrap_or(tag.len());
        // The name in the object stays when a tag is copied under a new one, and is pushed with it.
        let same = |own: &[u8]| name.strip_prefix(b"refs/tags/") == Some(own);
        for line in lines(tag.get(..end).unwrap_or_default()) {
            if let Some(person) = line.strip_prefix(b"tagger ") {
                ledger.all(&names.hits(&without_date(person)), &format!("tagger {}", masked.show(&name)), b"");
            } else if !line.starts_with(b"object ")
                && !line.starts_with(b"type ")
                && !line.strip_prefix(b"tag ").is_some_and(same)
            {
                ledger.all(&names.hits(line), &format!("tag-header {}", masked.show(&name)), b"");
            }
        }
        names.scan(tag.get(end + 2..).unwrap_or_default(), |number, hits| {
            ledger.all(&hits, &format!("tag-message {}:{number}", masked.show(&name)), b"");
        });
    }
    Ok(())
}

fn without_date(person: &[u8]) -> Vec<u8> {
    re!(r" [0-9]+ [-+][0-9]+$").replace(person, b"".as_slice()).into_owned()
}

/// Every commit as it is stored. `git log` prints neither the signed tag a merge took in, with its tagger and its text,
/// nor any other header, what it prints of a message in another encoding is not what is pushed, and it stops at a zero
/// byte.
fn headers(run: &Run, ledger: &mut Ledger, known: &Contributors, seen: &mut HashSet<(&str, Vec<u8>)>) -> Result<(), Fail> {
    let names = &run.names;
    let ids = run.git.read(&run.revisions(&["rev-list", "--reverse"]))?;
    let ids: Vec<&[u8]> = lines(&ids).collect();
    run.git.each(&ids, |index, commit| {
        let short = text(ids.get(index).and_then(|id| id.get(..12)).unwrap_or_default());
        let end = commit.data.windows(2).position(|pair| pair == b"\n\n").unwrap_or(commit.data.len());
        let (head, message) = commit.data.split_at(end);
        let mut encoded = false;
        for (number, line) in lines(head).enumerate() {
            let role = ["author", "committer"]
                .into_iter()
                .find(|r| line.strip_prefix(r.as_bytes()).is_some_and(|l| l.starts_with(b" ")));
            if let Some(role) = role {
                let person = without_date(line.get(role.len() + 1..).unwrap_or_default());
                let hits = names.hits(&known.without(&person));
                if seen.insert((role, person)) {
                    ledger.all(&hits, &format!("{role} {short}"), b"");
                }
            } else if !line.starts_with(b"tree ") && !line.starts_with(b"parent ") {
                encoded |= line.starts_with(b"encoding ");
                ledger.all(&names.hits(line), &format!("commit-header {short}:{}", number + 1), b"");
            }
        }
        if encoded || message.contains(&0) {
            names.scan(&known.without_in(message.get(2..).unwrap_or_default()), |number, hits| {
                ledger.all(&hits, &format!("message-as-stored {short}:{number}"), b"");
            });
        }
        Ok(())
    })
}

/// The metadata of binary files, the pictures inside them included.
fn embedded(run: &mut Run, ledger: &mut Ledger, paths: &Masked, files: Vec<metadata::File>) -> Result<(), Fail> {
    if files.is_empty() {
        return Ok(());
    }
    let Some(found) = metadata::read(&run.git, files)? else {
        run.out.say("FAIL", "metadata", "exiftool not found: a check that could not run");
        return Ok(());
    };
    if !found.complete {
        run.out.say("FAIL", "metadata", "exiftool did not open every file: a check that could not run");
    }
    let mut seen: HashSet<(String, String)> = HashSet::new();
    for (number, value) in found.values.iter().enumerate() {
        // The tag of a free-form comment is the file's own text: numbered when it holds a hit itself.
        let tag = if run.names.hits(value.tag.as_bytes()).is_empty() { value.tag.clone() } else { format!("tag#{}", number + 1) };
        let place = format!("metadata {} {}:{tag}", value.short, paths.show(&value.path));
        let whole = [value.tag.as_bytes(), b" ", &value.text].concat();
        for class in value.class().into_iter().chain(run.names.hits(&whole)) {
            if seen.insert((class.to_string(), place.clone())) {
                ledger.add(class, place.clone(), &value.path);
            }
        }
    }
    Ok(())
}
