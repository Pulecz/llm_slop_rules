// SPDX-License-Identifier: GPL-3.0-or-later
//! scrub-history - a repository's whole history, rewritten before its first push. ../../../scripts/scrub-history starts it
//! and says how it is used.
//!
//! One git process gives the old objects and one, `fast-import`, takes the new ones; nothing is started per commit or per
//! file. The new repo borrows the old objects while it is written, then packs what its own refs reach and lets go of them.
mod check;
mod labels;
mod lists;
mod people;
mod tree;

use crate::git::{Fail, Git, lines, printable, text};
use crate::re;
use labels::{Cited, Hits, Labels};
use lists::{Drops, Swap};
use std::collections::{HashMap, HashSet};
use std::ffi::OsString;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, ExitCode, Stdio};
use std::time::Instant;
use tree::{Raw, Trees, address};

/// An object's id as git prints it.
pub type Id = Vec<u8>;

const USAGE: &str = "usage: scrub-history [--drop <drop list>] [--after <earlier out dir>] <source repo> <out dir> <owner addresses> [<foreign commit map>]";

/// Raised whenever the same commits and lists would get other ids than before, or a check here finds more than it did: a PASS
/// belongs to the checks that gave it, and an earlier result of others is not added to. The version of the kit stands beside
/// it in the rules, for the time when this one is forgotten.
const VERSION: &str = "scrub-history rules 2";

/// The end of a run before its result, with its exit code: 2 for an input that is refused, 3 for a hash cited in a text
/// that cannot be followed.
#[derive(Debug)]
pub struct Stop {
    code: u8,
    text: String,
}

impl Stop {
    pub fn refused(text: impl Into<String>) -> Fail {
        Box::new(Stop { code: 2, text: text.into() })
    }

    pub fn cited(text: impl Into<String>) -> Fail {
        Box::new(Stop { code: 3, text: text.into() })
    }
}

impl std::fmt::Display for Stop {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        f.write_str(&self.text)
    }
}

impl std::error::Error for Stop {}

pub fn code(e: &Fail) -> u8 {
    e.downcast_ref::<Stop>().map_or(2, |stop| stop.code)
}

/// Runs git for what it does, its own words on our error output; `input` is what it reads.
fn git_does(git: &Git, args: &[&str], input: &[u8]) -> Result<Vec<u8>, Fail> {
    let mut child = git.command(args).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::inherit()).spawn()?;
    let mut to = child.stdin.take().ok_or("no pipe to git")?;
    // Written from a thread of its own: git may answer before it has read all.
    let input = input.to_vec();
    let writer = std::thread::spawn(move || to.write_all(&input));
    let done = child.wait_with_output()?;
    let wrote = writer.join().map_err(|_| Fail::from("the thread that feeds git ended early"))?;
    if !done.status.success() {
        return Err(Stop::refused(format!("git {} failed", args.first().unwrap_or(&""))));
    }
    wrote?;
    Ok(done.stdout)
}

struct Options {
    drop: Option<PathBuf>,
    after: Option<PathBuf>,
    source: PathBuf,
    out: PathBuf,
    owners: PathBuf,
    foreign: Option<PathBuf>,
}

fn options(args: &[OsString]) -> Result<Options, Fail> {
    let usage = || Stop::refused(USAGE);
    let (mut drop, mut after) = (None, None);
    let mut rest = args;
    while let [flag, value, more @ ..] = rest {
        match flag.to_str() {
            Some("--drop") => drop = Some(PathBuf::from(value)),
            Some("--after") => after = Some(PathBuf::from(value)),
            _ => break,
        }
        rest = more;
    }
    match rest {
        [source, out, owners, foreign @ ..] if foreign.len() < 2 => Ok(Options {
            drop,
            after,
            source: source.into(),
            out: out.into(),
            owners: owners.into(),
            foreign: foreign.first().map(PathBuf::from),
        }),
        _ => Err(usage()),
    }
}

/// How often a row of the map was used.
#[derive(Default, Clone, Copy)]
struct Count {
    blobs: usize,
    messages: usize,
    names: usize,
    /// A stamp row with no version behind it, left as it was.
    left: usize,
}

struct Counts(Vec<Count>);

impl Counts {
    fn add(&mut self, hits: &mut Hits, of: fn(&mut Count) -> &mut usize) {
        for (row, replaced) in hits.drain(..) {
            if let Some(count) = self.0.get_mut(row) {
                *if replaced { of(count) } else { &mut count.left } += 1;
            }
        }
    }
}

/// An object of the new history: one of the old one, or one written in this run, by its mark.
#[derive(Clone)]
enum Target {
    Kept(Id),
    New(usize),
}

impl std::fmt::Display for Target {
    fn fmt(&self, f: &mut std::fmt::Formatter) -> std::fmt::Result {
        match self {
            Target::Kept(id) => f.write_str(&text(id)),
            Target::New(mark) => write!(f, ":{mark}"),
        }
    }
}

/// `git fast-import`, which writes the new objects into one pack.
struct Import {
    child: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
    marks: usize,
}

/// The ref the import works on; it goes when the others are written.
const WORK: &str = "refs/scrub/work";

impl Import {
    fn start(git: &Git) -> Result<Import, Fail> {
        let args = ["fast-import", "--quiet", "--done", "--date-format=raw-permissive"];
        let mut child = git.command(&args).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::inherit()).spawn()?;
        let (input, output) = (child.stdin.take().ok_or("no pipe to git")?, child.stdout.take().ok_or("no pipe from git")?);
        Ok(Import { child, input: BufWriter::with_capacity(1 << 18, input), output: BufReader::new(output), marks: 0 })
    }

    fn data(&mut self, data: &[u8]) -> Result<(), Fail> {
        writeln!(self.input, "data {}", data.len())?;
        self.input.write_all(data)?;
        Ok(self.input.write_all(b"\n")?)
    }

    fn blob(&mut self, data: &[u8]) -> Result<Target, Fail> {
        self.marks += 1;
        writeln!(self.input, "blob\nmark :{}", self.marks)?;
        self.data(data)?;
        Ok(Target::New(self.marks))
    }

    /// Writes a commit: `head` its author, committer and encoding lines, `files` its difference to the first parent.
    fn commit(&mut self, head: &[u8], message: &[u8], parents: &[Target], files: &Files) -> Result<(Target, Id), Fail> {
        self.marks += 1;
        let mark = self.marks;
        if parents.is_empty() {
            writeln!(self.input, "reset {WORK}\n")?;
        }
        writeln!(self.input, "commit {WORK}\nmark :{mark}")?;
        self.input.write_all(head)?;
        self.data(message)?;
        for (index, parent) in parents.iter().enumerate() {
            writeln!(self.input, "{} {parent}", if index == 0 { "from" } else { "merge" })?;
        }
        // What goes first: a file can give its place to a directory, or its name to another file.
        for path in &files.gone {
            self.input.write_all(&[b"D ", path.as_slice(), b"\n"].concat())?;
        }
        for (mode, target, path) in &files.set {
            write!(self.input, "M {mode} {target} ")?;
            self.input.write_all(path)?;
            self.input.write_all(b"\n")?;
        }
        writeln!(self.input, "\nget-mark :{mark}")?;
        self.input.flush()?;
        let mut id = Vec::new();
        self.output.read_until(b'\n', &mut id)?;
        id.pop();
        if id.len() < 40 { Err(Stop::refused("git fast-import ended early")) } else { Ok((Target::New(mark), id)) }
    }

    fn finish(mut self) -> Result<(), Fail> {
        self.input.write_all(b"done\n")?;
        self.input.flush()?;
        drop(self.input);
        let status = self.child.wait()?;
        if status.success() { Ok(()) } else { Err(Stop::refused(format!("git fast-import ended with {status}"))) }
    }
}

#[derive(Default)]
struct Files {
    gone: Vec<Vec<u8>>,
    set: Vec<(&'static str, Target, Vec<u8>)>,
}

/// One ref: its name in the new repo, and the object it names in both.
struct Ref {
    annotated: bool,
    old: Id,
    new_name: Vec<u8>,
    new: Id,
}

/// Everything the run reads, and what it counts on the way.
struct Scrub {
    source: Git,
    labels: Labels,
    cited: Cited,
    drops: Drops,
    owners: HashSet<Vec<u8>>,
    public_name: String,
    public_mail: String,
    /// The old names and addresses of the people the drop list renames.
    gone: Option<regex::bytes::Regex>,
    counts: Counts,
    /// Per row of the drop list, how often it hit.
    dropped: HashMap<usize, usize>,
    emptied: usize,
    signed: usize,
    signed_tags: usize,
}

type Blobs = HashMap<(Id, bool, Option<Vec<u8>>), Target>;

impl Scrub {
    /// The name and address that take this address's place: the public identity for an owner's, a `person` row's new one,
    /// with the row.
    fn renames(&self, address: &[u8]) -> Option<(&[u8], &[u8], Option<usize>)> {
        if self.owners.contains(address) {
            return Some((self.public_name.as_bytes(), self.public_mail.as_bytes(), None));
        }
        self.drops.people.iter().find(|p| p.was == address).map(|p| (p.name.as_slice(), p.mail.as_slice(), Some(p.row)))
    }

    /// An author, committer or tagger: who gets another identity has it at the same instant in +0000.
    fn person(&mut self, person: &[u8]) -> Vec<u8> {
        let Some((name, mail, row)) = self.renames(&address(person)) else { return person.to_vec() };
        let mut words = person.rsplit(u8::is_ascii_whitespace).filter(|w| !w.is_empty());
        let when = words.nth(1).unwrap_or_default();
        let new = [name, b" <", mail, b"> ", when, b" +0000"].concat();
        if let Some(row) = row {
            *self.dropped.entry(row).or_default() += 1;
        }
        new
    }

    /// The object that takes a file's or a link's place.
    fn blob(
        &mut self,
        id: &Id,
        link: bool,
        path: &[u8],
        blobs: &mut Blobs,
        trees: &mut Trees,
        to: &mut Import,
    ) -> Result<Target, Fail> {
        let swaps: Vec<Swap> =
            if link { Vec::new() } else { self.drops.lines.iter().filter(|s| s.key == path).cloned().collect() };
        let key = (id.clone(), link, (!swaps.is_empty()).then(|| path.to_vec()));
        if let Some(target) = blobs.get(&key) {
            return Ok(target.clone());
        }
        let old = trees.object(id)?;
        let mut hits = Hits::new();
        // A file with a zero byte is no text and stays as it is; the report counts those with a name in them.
        let new = if old.contains(&0) {
            None
        } else if link {
            Some(self.labels.path(&old, &mut hits)).filter(|new| *new != old)
        } else {
            let kept = if swaps.is_empty() {
                None
            } else {
                let dropped = &mut self.dropped;
                Some(lists::swapped(&old, &swaps.iter().collect::<Vec<_>>(), |row| *dropped.entry(row).or_default() += 1))
            };
            let new = self.labels.text(kept.as_deref().unwrap_or(&old), &self.cited, &mut hits)?;
            new.or(kept).filter(|new| *new != old)
        };
        self.counts.add(&mut hits, |c| &mut c.blobs);
        let target = new.map_or_else(|| Ok(Target::Kept(id.clone())), |new| to.blob(&new))?;
        blobs.insert(key, target.clone());
        Ok(target)
    }

    fn message(&mut self, id: &Id, message: &[u8]) -> Result<Vec<u8>, Fail> {
        let swaps: Vec<&Swap> = self.drops.messages.iter().filter(|s| s.key == *id).collect();
        let dropped = &mut self.dropped;
        let kept = if swaps.is_empty() {
            message.to_vec()
        } else {
            lists::swapped(message, &swaps, |row| *dropped.entry(row).or_default() += 1)
        };
        let mut hits = Hits::new();
        let new = self.labels.text(&kept, &self.cited, &mut hits)?;
        self.counts.add(&mut hits, |c| &mut c.messages);
        Ok(new.unwrap_or(kept))
    }

    fn renamed(&mut self, name: &[u8]) -> Vec<u8> {
        let mut hits = Hits::new();
        let new = self.labels.path(name, &mut hits);
        self.counts.add(&mut hits, |c| &mut c.names);
        new
    }

    /// Every commit of `todo`, parents first: the first parent's new tree plus what the commit changed.
    fn commits(&mut self, todo: &[Id], repo: &Git) -> Result<(), Fail> {
        let mut to = Import::start(repo)?;
        let mut trees = Trees::new(&self.source)?;
        let mut blobs = Blobs::new();
        let mut done: HashMap<Id, (Target, Id)> = HashMap::new();
        let source = self.source.clone();
        let names: Vec<&[u8]> = todo.iter().map(Vec::as_slice).collect();
        source.each(&names, |index, object| {
            let Some(id) = todo.get(index) else { return Ok(()) };
            let raw = Raw::new(&object.data);
            self.signed += usize::from(raw.is_signed());
            let tree = raw.one("tree").ok_or_else(|| format!("commit {} cannot be read", text(id)))?.to_vec();
            let mut parents = Vec::new();
            for parent in raw.all("parent") {
                parents.push(match (done.get(parent), self.cited.of(parent)) {
                    (Some((target, _)), _) => target.clone(),
                    (None, Some(earlier)) => Target::Kept(earlier.clone()),
                    (None, None) => return Err(Stop::refused(format!("commit {} has a parent that is not there", text(id)))),
                });
            }
            let before = match raw.one("parent") {
                None => None,
                Some(first) => Some(match done.get(first) {
                    Some((_, tree)) => tree.clone(),
                    None => Raw::new(&trees.object(first)?).one("tree").unwrap_or_default().to_vec(),
                }),
            };
            let mut changes = tree::Changes::default();
            trees.changes(before.as_ref(), Some(&tree), b"", &mut changes)?;
            let changes = changes.files;
            let quoted = |b: &u8| *b < 0x20 || matches!(*b, 0x7F | b'"' | b'\\');
            if changes.iter().any(|c| c.path.iter().any(quoted)) {
                let what = "a path git quotes (a tab, newline, backslash or double quote): not supported";
                return Err(Stop::refused(format!("commit {} has {what}", text(id))));
            }
            let mut files = Files::default();
            let mut kept = 0;
            for change in &changes {
                if let Some(row) = self.drops.leaves_out(&change.path) {
                    *self.dropped.entry(row).or_default() += 1;
                    continue;
                }
                kept += 1;
                let path = self.renamed(&change.path);
                match &change.now {
                    None => files.gone.push(path),
                    Some((mode, id)) => {
                        let target = match *mode {
                            "160000" => Target::Kept(id.clone()),
                            _ => self.blob(id, *mode == "120000", &change.path, &mut blobs, &mut trees, &mut to)?,
                        };
                        files.set.push((mode, target, path));
                    }
                }
            }
            self.emptied += usize::from(kept == 0 && !changes.is_empty());
            let mut head = Vec::new();
            for key in ["author", "committer"] {
                let person = raw.one(key).ok_or_else(|| format!("commit {} has no {key}", text(id)))?;
                head.extend([key.as_bytes(), b" ", &self.person(person), b"\n"].concat());
            }
            if let Some(encoding) = raw.one("encoding") {
                head.extend([b"encoding ", encoding, b"\n"].concat());
            }
            let message = self.message(id, raw.message)?;
            let (target, new) = to.commit(&head, &message, &parents, &files)?;
            self.cited.rewritten(id.clone(), new);
            done.insert(id.clone(), (target, tree));
            Ok(())
        })?;
        to.finish()
    }

    /// The refs under their new names. Two that would share one, or a tag on something else than a commit, end the run
    /// before anything is written.
    fn refs(&mut self) -> Result<Vec<Ref>, Fail> {
        let list = self.source.read(&["for-each-ref", "--format=%(objecttype) %(objectname) %(refname)"])?;
        let mut refs = Vec::new();
        let mut trees = Trees::new(&self.source)?;
        for line in lines(&list) {
            let mut fields = line.splitn(3, |b| *b == b' ');
            let (kind, old, name) = (fields.next().unwrap_or_default(), fields.next().unwrap_or_default(), fields.next());
            let name = name.ok_or("git for-each-ref cannot be read")?.to_vec();
            if !re!(r"^refs/(?:heads|tags|remotes)/").is_match(&name) {
                return Err(Stop::refused(
                    "a ref outside refs/heads, refs/tags and refs/remotes (notes, replace, stash): not supported",
                ));
            }
            // Its new name: the old one can be what the run is there to take out.
            let new_name = self.renamed(&name);
            let shown = printable(&text(&new_name));
            let annotated = kind == b"tag";
            if !annotated && kind != b"commit" {
                return Err(Stop::cited(format!("ref {shown} points at a {}: not supported", text(kind))));
            }
            if annotated {
                let data = trees.object(old)?;
                let tag = Raw::new(&data);
                if tag.one("type") != Some(b"commit") {
                    return Err(Stop::cited(format!("tag {shown} points at a non-commit: not supported")));
                }
                // A signature of another kind would stay, and can hold its maker's name and address.
                if re!(r"(?m)^-----BEGIN ").is_match(unsigned(tag.message).0) {
                    let what = "holds a `-----BEGIN` block that is no PGP or SSH signature: not supported";
                    return Err(Stop::refused(format!("tag {shown} {what}")));
                }
            }
            refs.push(Ref { annotated, old: old.to_vec(), new_name, new: Vec::new() });
        }
        if refs.is_empty() {
            return Err(Stop::refused(format!("no refs in {}", self.source.dir.display())));
        }
        let names: HashSet<&Vec<u8>> = refs.iter().map(|r| &r.new_name).collect();
        let shared = refs.len() - names.len();
        if shared > 0 {
            return Err(Stop::refused(format!("{shared} refs would share a name after the rewrite")));
        }
        Ok(refs)
    }

    /// The object each ref names in the new repo; an annotated tag is written anew, any signature dropped.
    fn tags(&mut self, refs: &mut [Ref], repo: &Git) -> Result<(), Fail> {
        let mut trees = Trees::new(&self.source)?;
        let new_of = |cited: &Cited, id: &[u8]| {
            cited.of(id).cloned().ok_or_else(|| Fail::from(format!("commit {} was not rewritten", text(id))))
        };
        for one in refs {
            if !one.annotated {
                one.new = new_of(&self.cited, &one.old)?;
                continue;
            }
            let data = trees.object(&one.old)?;
            let raw = Raw::new(&data);
            let (message, signed) = unsigned(raw.message);
            self.signed_tags += usize::from(signed);
            let name = self.renamed(raw.one("tag").unwrap_or_default());
            let target = new_of(&self.cited, raw.one("object").unwrap_or_default())?;
            let mut new = [b"object ", target.as_slice(), b"\ntype commit\ntag ", &name, b"\n"].concat();
            if let Some(tagger) = raw.one("tagger") {
                new.extend([b"tagger ", self.person(tagger).as_slice(), b"\n"].concat());
            }
            new.push(b'\n');
            new.extend(self.message(&one.old, message)?);
            one.new = git_does(repo, &["hash-object", "-t", "tag", "-w", "--stdin"], &new)?.trim_ascii().to_vec();
        }
        Ok(())
    }

    /// Per row its label and counts, never the name.
    fn report(&self, binaries: usize) -> Vec<String> {
        let mut said = Vec::new();
        let mut used: Vec<(usize, String)> = Vec::new();
        for (row, count) in self.labels.rows.iter().zip(&self.counts.0) {
            if count.blobs + count.messages + count.names + count.left == 0 {
                continue;
            }
            let stamp = row.rule == lists::Rule::Stamp;
            let mut line = format!("map line {} \"{}\"", row.line, printable(&text(&row.label)));
            line.push_str(if stamp { " (stamp)" } else { "" });
            line.push_str(&format!(": replaced in blobs {}, messages {}, names {}", count.blobs, count.messages, count.names));
            if stamp {
                line.push_str(&format!(", left without a version {}", count.left));
            }
            used.push((row.line.parse().unwrap_or(0), line));
        }
        used.sort_unstable();
        said.extend(used.into_iter().map(|(_, line)| line));
        said.push(format!("binaries holding a map name: {binaries} (listed for the owner's ruling)"));
        said.push(format!("signatures dropped: commits {}, tags {}", self.signed, self.signed_tags));
        if self.drops.given {
            for (row, kind) in self.drops.rows() {
                let hits = self.dropped.get(&row).copied().unwrap_or(0);
                said.push(match kind {
                    "path" => format!("drop list line {row} (path): left out of {hits} changes"),
                    _ => format!("drop list line {row} ({kind}): rewrote {hits} lines"),
                });
            }
            said.push(format!("commits left with no change: {}", self.emptied));
        }
        said
    }
}

fn write(path: &Path, data: &[u8]) -> Result<(), Fail> {
    std::fs::write(path, data).map_err(|e| format!("{}: {e}", path.display()).into())
}

fn config(git: &Git, key: &str) -> Result<String, Fail> {
    Ok(git.line(&["config", key])?.unwrap_or_default())
}

/// The commits an earlier run rewrote, when it ended well and was told the same; otherwise why it is not added to.
fn earlier(dir: &Path, rules: &[u8], kit: &str, order: &[Id]) -> Result<Result<HashMap<Id, Id>, &'static str>, Fail> {
    let map = lists::read("the earlier commit-map", &dir.join("commit-map"))?;
    if kit.is_empty() {
        return Ok(Err("no VERSION file beside release/ says which version this is, and so whether it made that one"));
    }
    if std::fs::read(dir.join("rules")).ok().as_deref() != Some(rules) {
        return Ok(Err("the lists, the identity or this program changed since"));
    }
    if !std::fs::read(dir.join("report")).unwrap_or_default().ends_with(b"\nscrub-history: PASS\n") {
        return Ok(Err("a check of it failed"));
    }
    let known: HashSet<&Id> = order.iter().collect();
    Ok(Ok(lists::foreign(&map).into_iter().filter(|(old, _)| known.contains(old)).collect()))
}

pub fn start(args: &[OsString]) -> Result<ExitCode, Fail> {
    let started = Instant::now();
    let given = options(args)?;
    let source = Git::at(&given.source);
    if source.ask(&["rev-parse", "--git-dir"])?.is_none() {
        return Err(Stop::refused(format!("not a git repository: {}", given.source.display())));
    }
    let source = Git::at(given.source.canonicalize()?);
    if given.out.symlink_metadata().is_ok() {
        return Err(Stop::refused(format!("{} exists", given.out.display())));
    }
    let home = std::env::var("HOME").unwrap_or_default();
    let map = lists::read("label map", &crate::label_map())?;
    let owners = lists::owners(&lists::read("owner addresses", &given.owners)?);
    let foreign = given.foreign.as_ref().map(|f| lists::read("foreign commit map", f)).transpose()?.unwrap_or_default();
    let drop_text = given.drop.as_ref().map(|d| lists::read("drop list", d)).transpose()?;
    let mut drops = drop_text.as_deref().map(lists::drops).transpose()?.unwrap_or_default();
    let (public_name, public_mail) = (config(&source, "user.name")?, config(&source, "user.email")?);
    if public_name.is_empty() || public_mail.is_empty() {
        let what = "git config user.name or user.email unset in";
        return Err(Stop::refused(format!("{what} {}: the public identity", source.dir.display())));
    }
    if !re!(r"^[0-9]+\+[A-Za-z0-9-]+@users\.noreply\.github\.com$").is_match(public_mail.as_bytes()) {
        return Err(Stop::refused("the source clone's user.email is not a GitHub noreply address"));
    }
    if source.line(&["rev-parse", "--is-shallow-repository"])?.as_deref() == Some("true") {
        return Err(Stop::refused("the source is a shallow clone: a part of its history is not there"));
    }
    let labels = Labels::new(lists::label_rows(&map, &home, &public_name)?)?;
    let is_owner = |mail: &[u8]| owners.contains(mail) || mail.eq_ignore_ascii_case(public_mail.as_bytes());
    let relabelled = |text: &[u8]| labels.path(text, &mut Hits::new()) != text;
    people::check(&drops.people, is_owner, &public_name, relabelled)?;
    // A hash that names no commit stays in, matches nothing, and so fails a check.
    for swap in &mut drops.messages {
        swap.key = source.commit(&text(&swap.key))?.unwrap_or_default().into_bytes();
    }
    let order: Vec<Id> = lines(&source.read(&["rev-list", "--topo-order", "--reverse", "--all"])?).map(<[u8]>::to_vec).collect();
    let public = format!("{public_name} <{public_mail}>");
    let gone = people::old_words(&source, &order, &drops.people)?;
    let drop_text = drop_text.as_deref().unwrap_or_default();
    let kit = std::env::var("RELEASE_CHECK_KIT").unwrap_or_default();
    let rules = lists::rules_text(&format!("{VERSION}\n{kit}"), &labels.rows, drop_text, &owners, &foreign, &public, &gone);
    let rules = git_does(&source, &["hash-object", "--stdin"], &rules)?;
    let mut run = Scrub {
        counts: Counts(vec![Count::default(); labels.rows.len()]),
        cited: Cited::new(&order, lists::foreign(&foreign)),
        source,
        labels,
        drops,
        owners,
        public_name,
        public_mail,
        gone: people::pattern(&gone)?,
        dropped: HashMap::new(),
        emptied: 0,
        signed: 0,
        signed_tags: 0,
    };
    let mut refs = run.refs()?;
    let known = match given.after.as_ref().map(|dir| earlier(dir, &rules, &kit, &order)).transpose()? {
        Some(Ok(known)) => known,
        Some(Err(why)) => {
            eprintln!("scrub-history: a full run, the earlier result is not added to: {why}");
            HashMap::new()
        }
        None => HashMap::new(),
    };
    let todo: Vec<Id> = order.iter().filter(|id| !known.contains_key(*id)).cloned().collect();
    let reused = order.len() - todo.len();
    known.into_iter().for_each(|(old, new)| run.cited.rewritten(old, new));

    let out = make_out(&given.out)?;
    let repo = Git::at(out.join("repo.git"));
    let bundle = out.join("old.bundle");
    let path = |p: &Path| p.to_str().map(str::to_string).ok_or_else(|| Stop::refused("a path that is no UTF-8"));
    git_does(&run.source, &["bundle", "create", "-q", &path(&bundle)?, "--all"], b"")?;
    let format = run.source.line(&["rev-parse", "--show-object-format"])?.unwrap_or_else(|| "sha1".to_string());
    let format = format!("--object-format={format}");
    let init = ["init", "-q", "--bare", "--template=", &format, "--initial-branch=main", &path(&repo.dir)?];
    git_does(&run.source, &init, b"")?;
    let borrowed = repo.dir.join("objects/info/alternates");
    let mut objects = run.source.read(&["rev-parse", "--path-format=absolute", "--git-path", "objects"])?;
    if reused > 0
        && let Some(dir) = &given.after
    {
        objects.extend(format!("{}\n", path(&dir.canonicalize()?.join("repo.git/objects"))?).into_bytes());
    }
    std::fs::create_dir_all(repo.dir.join("objects/info"))?;
    write(&borrowed, &objects)?;

    run.commits(&todo, &repo)?;
    run.tags(&mut refs, &repo)?;
    let mut updates = Vec::new();
    for one in &refs {
        updates.extend([b"create ", one.new_name.as_slice(), b" ", &one.new, b"\n"].concat());
    }
    if !todo.is_empty() {
        updates.extend(format!("delete {WORK}\n").into_bytes());
    }
    git_does(&repo, &["update-ref", "--stdin"], &updates)?;
    match run.source.line(&["symbolic-ref", "-q", "HEAD"])? {
        Some(head) => {
            let head = run.renamed(head.as_bytes());
            git_does(&repo, &["symbolic-ref", "HEAD", &text(&head)], b"")?;
        }
        // A HEAD on a commit of its own keeps that commit: it moves to the new one.
        None => {
            if let Some(id) = run.source.line(&["rev-parse", "-q", "--verify", "HEAD^{commit}"])?
                && let Some(new) = run.cited.of(id.as_bytes())
            {
                git_does(&repo, &["update-ref", "--no-deref", "HEAD", &text(new)], b"")?;
            }
        }
    }
    git_does(&repo, &["repack", "-a", "-d", "-q"], b"")?;
    git_does(&repo, &["pack-refs", "--all"], b"")?;
    // From here on the new repo stands alone, and the checks read it as whoever clones it does.
    std::fs::remove_file(&borrowed)?;

    let pairs = |all: &[(&Id, &Id)]| -> Vec<u8> {
        all.iter().flat_map(|(old, new)| [old.as_slice(), b" ", new.as_slice(), b"\n"].concat()).collect()
    };
    write(&out.join("commit-map"), &pairs(&order.iter().filter_map(|old| Some((old, run.cited.of(old)?))).collect::<Vec<_>>()))?;
    let tags: Vec<(&Id, &Id)> = refs.iter().filter(|r| r.annotated).map(|r| (&r.old, &r.new)).collect();
    write(&out.join("tag-map"), &pairs(&tags))?;
    let commits = format!("{} commits, {} annotated tags", order.len(), tags.len());
    let checks = check::all(&run, &repo, &map, &home, &refs, &order, &todo)?;
    let mut report = vec![format!("scrub-history: {commits}, {} s", started.elapsed().as_secs())];
    if reused > 0 {
        report.push(format!(
            "taken from the earlier result: {reused} commits; the counts below are those of the other {}",
            todo.len()
        ));
    }
    report.extend(run.report(checks.binaries));
    if run.gone.is_some() {
        let what = "binaries holding the old name or address of a person row";
        report.push(format!("{what}: {} (listed for the owner's ruling)", checks.people_binaries));
    }
    report.extend(checks.said);
    report.push(format!("scrub-history: {}", if checks.fails == 0 { "PASS" } else { "FAIL" }));
    let report = report.join("\n") + "\n";
    write(&out.join("report"), report.as_bytes())?;
    write(&out.join("rules"), &rules)?;
    std::io::stdout().write_all(report.as_bytes())?;
    Ok(ExitCode::from(u8::from(checks.fails > 0)))
}

/// A tag's message without the signature at its end, and whether there was one.
fn unsigned(message: &[u8]) -> (&[u8], bool) {
    let signature = re!(r"(?m)^-----BEGIN (?:PGP|SSH) SIGNATURE-----$").find(message);
    (message.get(..signature.map_or(message.len(), |m| m.start())).unwrap_or_default(), signature.is_some())
}

/// The out dir, readable by its owner alone: it holds the old history, and the map from it to the new one.
fn make_out(out: &Path) -> Result<PathBuf, Fail> {
    use std::os::unix::fs::DirBuilderExt;
    if let Some(above) = out.parent().filter(|p| !p.as_os_str().is_empty()) {
        std::fs::create_dir_all(above)?;
    }
    std::fs::DirBuilder::new().mode(0o700).create(out).map_err(|e| format!("{}: {e}", out.display()))?;
    Ok(out.canonicalize()?)
}
