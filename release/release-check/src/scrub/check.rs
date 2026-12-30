// SPDX-License-Identifier: GPL-3.0-or-later
//! The new history against the old one, read back from what was written: nothing here trusts the rewrite's own notes but
//! the map of old to new commits.
use super::lists::{Drops, covers};
use super::tree::{Raw, Trees, address};
use super::{Id, Ref, Scrub, git_does};
use crate::git::{Fail, Git, lines};
use crate::names::{Names, Sources, holds};
use std::collections::{HashMap, HashSet};

#[derive(Default)]
pub struct Checks {
    pub said: Vec<String>,
    pub fails: usize,
    /// Files that are no text and hold a name of the map.
    pub binaries: usize,
    /// The same for the old name or address of a `person` row.
    pub people_binaries: usize,
}

impl Checks {
    fn same(&mut self, what: &str, old: impl ToString, new: impl ToString) {
        let (old, new) = (old.to_string(), new.to_string());
        if old == new {
            self.said.push(format!("ok    {what} ({old})"));
        } else {
            self.said.push(format!("FAIL  {what}: old {old}, new {new}"));
            self.fails += 1;
        }
    }
}

/// What a commit says besides its files and its message.
struct Commit {
    tree: Id,
    parents: Vec<Id>,
    people: [Vec<u8>; 2],
}

fn commits(git: &Git, ids: &[&[u8]]) -> Result<Vec<Commit>, Fail> {
    let mut all = Vec::with_capacity(ids.len());
    git.each(ids, |_, object| {
        let raw = Raw::new(&object.data);
        all.push(Commit {
            tree: raw.one("tree").unwrap_or_default().to_vec(),
            parents: raw.all("parent").map(<[u8]>::to_vec).collect(),
            people: ["author", "committer"].map(|key| raw.one(key).unwrap_or_default().to_vec()),
        });
        Ok(())
    })?;
    Ok(all)
}

impl Scrub {
    /// The owner's identity is the public one at the same second in +0000, and that of a `person` row the row's; anybody
    /// else's is as it was.
    fn as_ruled(&self, old: &[u8], new: &[u8]) -> bool {
        let Some((name, mail, _)) = self.renames(&address(old)) else { return old == new };
        let second = |person: &[u8]| {
            let mut words = person.rsplit(|b| *b == b' ').filter(|w| !w.is_empty());
            words.nth(1).map(<[u8]>::to_vec)
        };
        new.starts_with(&[name, b" <", mail, b"> "].concat()) && new.ends_with(b" +0000") && second(old) == second(new)
    }
}

/// The drop list as it reads in the new history: each path and line under its new name.
struct NewDrops {
    paths: Vec<Vec<u8>>,
    lines: Vec<(Vec<u8>, Vec<u8>)>,
}

fn new_drops(run: &Scrub, drops: &Drops) -> Result<NewDrops, Fail> {
    let path = |p: &[u8]| run.labels.path(p, &mut Vec::new());
    let mut lines = Vec::new();
    for swap in &drops.lines {
        let old = run.labels.text(&swap.old, &run.cited, &mut Vec::new())?;
        lines.push((path(&swap.key), old.unwrap_or_else(|| swap.old.clone())));
    }
    Ok(NewDrops { paths: drops.paths.iter().map(|(p, _)| path(p)).collect(), lines })
}

fn lines_left(data: &[u8], gone: &HashSet<&[u8]>) -> usize {
    lines(data).filter(|line| gone.contains(line.strip_suffix(b"\r").unwrap_or(line))).count()
}

pub fn all(run: &Scrub, repo: &Git, map: &[u8], home: &str, refs: &[Ref], order: &[Id], todo: &[Id]) -> Result<Checks, Fail> {
    let mut checks = Checks::default();
    let whole = repo.ask(&["fsck", "--connectivity-only", "--no-dangling", "--no-progress"])?;
    checks.same("the new history is whole", "yes", if whole.is_some() { "yes" } else { "no" });
    let count = |git: &Git, args: &[&str]| -> Result<usize, Fail> { Ok(lines(&git.read(args)?).count()) };
    let commits_of = |git: &Git| count(git, &["rev-list", "--all"]);
    let new_commits = commits_of(repo)?;
    checks.same("commits", commits_of(&run.source)?, new_commits);
    for (what, of) in [("branches", "refs/heads"), ("tags", "refs/tags")] {
        checks.same(what, count(&run.source, &["for-each-ref", of])?, count(repo, &["for-each-ref", of])?);
    }
    let annotated = |git: &Git| -> Result<usize, Fail> {
        let kinds = git.read(&["for-each-ref", "--format=%(objecttype)", "refs/tags"])?;
        Ok(lines(&kinds).filter(|kind| *kind == b"tag").count())
    };
    checks.same("annotated tags", annotated(&run.source)?, annotated(repo)?);
    let new_ids: Vec<&Id> = order.iter().filter_map(|id| run.cited.of(id)).collect();
    checks.same("commits in the map", new_commits, new_ids.iter().collect::<HashSet<_>>().len());

    // Every pair of commits.
    let old = commits(&run.source, &order.iter().map(Vec::as_slice).collect::<Vec<_>>())?;
    let new = commits(repo, &new_ids.iter().map(|id| id.as_slice()).collect::<Vec<_>>())?;
    let (mut parents, mut people) = (0, 0);
    for (was, is) in old.iter().zip(&new) {
        let mapped: Vec<Option<&Id>> = was.parents.iter().map(|p| run.cited.of(p)).collect();
        parents += usize::from(mapped != is.parents.iter().map(Some).collect::<Vec<_>>());
        people += usize::from(!was.people.iter().zip(&is.people).all(|(was, is)| run.as_ruled(was, is)));
    }
    checks.same("commits with unmapped parents", 0, parents);
    checks.same("authors or committers not as ruled", 0, people);

    // The files of each commit written in this run, a tree at one place once.
    let asked: HashSet<&Id> = todo.iter().collect();
    let gone = new_drops(run, &run.drops)?;
    let (mut old_trees, mut new_trees) = (Trees::new(&run.source)?, Trees::new(repo)?);
    let (mut old_known, mut new_known, mut held_known) = (HashMap::new(), HashMap::new(), HashMap::new());
    let (mut files, mut held) = (0, 0);
    let mut rule_blobs: HashSet<(Id, Vec<u8>)> = HashSet::new();
    let public = [run.public_name.as_str(), ""];
    let names = Names::new(&Sources { map: Some(map.to_vec()), home, public, ..Sources::default() })?;
    let mut texts = Left { run, names, names_left: 0, old_ids: HashSet::new(), binaries: 0, people_left: 0, people_binaries: 0 };
    for ((id, was), is) in order.iter().zip(&old).zip(&new) {
        if !asked.contains(id) {
            continue;
        }
        let before = old_trees.count(&was.tree, b"", &mut old_known, &mut |path, _| run.drops.leaves_out(path).is_none())?;
        let after = new_trees.count(&is.tree, b"", &mut new_known, &mut |path, entry| {
            texts.name(path);
            if gone.lines.iter().any(|(p, _)| p == path) {
                rule_blobs.insert((entry.id.clone(), path.to_vec()));
            }
            true
        })?;
        files += usize::from(before != after);
        let still = |path: &[u8]| gone.paths.iter().any(|row| covers(row, path));
        held += usize::from(new_trees.count(&is.tree, b"", &mut held_known, &mut |path, _| still(path))? > 0);
    }
    checks.same("commits whose file count changed (less the dropped paths)", 0, files);
    checks.same("commits still holding a dropped path", 0, held);
    let mut left = 0;
    for (id, path) in &rule_blobs {
        let texts = gone.lines.iter().filter(|(p, _)| p == path).map(|(_, old)| old.as_slice()).collect();
        left += lines_left(&new_trees.object(id)?, &texts);
    }
    for swap in &run.drops.messages {
        if let Some(new) = run.cited.of(&swap.key) {
            let old = run.labels.text(&swap.old, &run.cited, &mut Vec::new())?.unwrap_or_else(|| swap.old.clone());
            left += lines_left(Raw::new(&new_trees.object(new)?).message, &HashSet::from([old.as_slice()]));
        }
    }
    checks.same("dropped lines left in the new history", 0, left);
    // A row that hits only commits of the earlier run was counted there.
    if todo.len() == order.len() {
        let missed = run.drops.rows().iter().filter(|(row, _)| !run.dropped.contains_key(row)).count();
        checks.same("drop list rows that matched nothing", 0, missed);
    }
    let mut taggers = 0;
    for one in refs.iter().filter(|r| r.annotated) {
        let (was, is) = (old_trees.object(&one.old)?, new_trees.object(&one.new)?);
        let of = |data: &[u8]| Raw::new(data).one("tagger").unwrap_or_default().to_vec();
        taggers += usize::from(!run.as_ruled(&of(&was), &of(&is)));
        texts.signed(&of(&is));
        // The name inside the tag, which its ref need not have.
        texts.name(Raw::new(&is).one("tag").unwrap_or_default());
        // Here and not with the commits: a run that adds no commit can still add a tag.
        texts.text(Raw::new(&is).message);
    }
    checks.same("annotated tags not as ruled", 0, taggers);
    let mut known = Vec::new();
    for ((_, was), is) in order.iter().zip(&old).zip(&new).filter(|((id, _), _)| asked.contains(id)) {
        known.extend(was.parents.iter().zip(&is.parents).filter(|(p, _)| !asked.contains(p)).map(|(_, new)| new));
    }
    if !todo.is_empty() {
        texts.read(repo, &known)?;
    }
    for one in refs {
        texts.name(&one.new_name);
    }
    checks.same("map names left in the new history", 0, texts.names_left);
    checks.same("hex words still citing an old commit", 0, texts.old_ids.len());
    if run.gone.is_some() {
        checks.same("texts, paths and signatures left with the old name or address of a person row", 0, texts.people_left);
    }
    checks.binaries = texts.binaries;
    checks.people_binaries = texts.people_binaries;
    Ok(checks)
}

/// Counts the names that are left, the labels hidden: what this rewrite would still replace, and what release-check finds
/// with the same map.
struct Left<'a> {
    run: &'a Scrub,
    names: Names,
    names_left: usize,
    old_ids: HashSet<Vec<u8>>,
    binaries: usize,
    people_left: usize,
    people_binaries: usize,
}

impl Left<'_> {
    fn gone(&self, data: &[u8]) -> usize {
        usize::from(self.run.gone.as_ref().is_some_and(|gone| gone.is_match(data)))
    }

    /// An author, committer or tagger: the label map is not for them.
    fn signed(&mut self, person: &[u8]) {
        self.people_left += self.gone(person);
    }

    fn name(&mut self, data: &[u8]) {
        self.people_left += self.gone(data);
        let (names, left) = (&self.names, &mut self.names_left);
        self.run.labels.left(data, |line, hits| {
            let found = names.hits(line).iter().any(|class| class.starts_with("name:"));
            *left += hits.max(usize::from(found));
        });
    }

    fn text(&mut self, data: &[u8]) {
        self.name(data);
        let cited = self.run.cited.words(data).map(|(_, word)| word).filter(|word| self.run.cited.is_old(word));
        self.old_ids.extend(cited.map(<[u8]>::to_vec));
    }

    /// A file with a zero byte was not rewritten: one with a name in it is the owner's to rule.
    fn binary(&mut self, data: &[u8]) {
        let mut found = false;
        self.names.scan_file(data, |_, hits| found |= hits.iter().any(|class| class.starts_with("name:") || *class == "home"));
        self.binaries += usize::from(found);
        self.people_binaries += usize::from(self.run.gone.as_ref().is_some_and(|gone| holds(gone, data)));
    }

    /// Every text of the new history but that of its tags, less what the commits of an earlier run reach, `known`: that
    /// was read then.
    fn read(&mut self, repo: &Git, known: &[&Id]) -> Result<(), Fail> {
        let known: Vec<u8> = known.iter().flat_map(|id| [b"^", id.as_slice(), b"\n"].concat()).collect();
        let list = git_does(repo, &["rev-list", "--objects", "--all", "--stdin"], &known)?;
        let ids: Vec<&[u8]> = lines(&list).filter_map(|line| line.split(|b| *b == b' ').next()).collect();
        repo.each(&ids, |_, object| {
            match object.kind.as_slice() {
                b"tree" | b"tag" => {}
                b"blob" if object.data.contains(&0) => self.binary(&object.data),
                b"blob" => self.text(&object.data),
                _ => {
                    let raw = Raw::new(&object.data);
                    ["author", "committer"].into_iter().filter_map(|key| raw.one(key)).for_each(|who| self.signed(who));
                    self.text(raw.message);
                }
            }
            Ok(())
        })
    }
}
