// SPDX-License-Identifier: GPL-3.0-or-later
//! Trees and the heads of commits and tags, read as git stores them.
use super::Id;
use crate::git::{Batch, Fail, Git, text};
use std::collections::HashMap;
use std::rc::Rc;

pub struct Entry {
    pub mode: Vec<u8>,
    pub name: Vec<u8>,
    pub id: Id,
}

impl Entry {
    fn is_tree(&self) -> bool {
        matches!(self.mode.as_slice(), b"40000" | b"040000")
    }

    /// The four modes git writes today; a file of an old history can have another one.
    fn plain_mode(&self) -> &'static str {
        match self.mode.as_slice() {
            b"120000" => "120000",
            b"160000" => "160000",
            [.., user, _, _] if (user & 1) == 1 => "100755",
            _ => "100644",
        }
    }
}

/// One path that differs between two trees: what stands there now, or nothing.
pub struct Change {
    pub path: Vec<u8>,
    pub now: Option<(&'static str, Id)>,
}

/// All that differs between two trees, and what finding it took.
#[derive(Default)]
pub struct Changes {
    pub files: Vec<Change>,
    steps: usize,
    bytes: usize,
}

impl Changes {
    /// Asked at each folder and at each file: one folder alone can hold enough of them.
    fn within(&self) -> Result<(), Fail> {
        if self.steps > STEPS || self.bytes > BYTES {
            return Err(format!("a commit's folders hold over {STEPS} entries, or paths of {} MB: refused", BYTES >> 20).into());
        }
        Ok(())
    }
}

pub struct Trees {
    batch: Batch,
    seen: HashMap<Id, Rc<Vec<Entry>>>,
    entries: usize,
}

/// How many entries of trees are kept in memory, some 100 bytes each.
const KEPT: usize = 1_000_000;

/// A few small trees that hold each other ten times over spell out more paths than any memory has room for, and take the
/// walk of all of them even where the last one is empty and no path comes out. Past these a history is refused; a large
/// project has some 400,000 files, at most 30 folders deep.
const PATHS: usize = 1_000_000;
const DEPTH: usize = 500;
/// The entries that are looked at, and the bytes of the paths that are put together, for one commit.
const STEPS: usize = 4_000_000;
const BYTES: usize = 1 << 30;

impl Trees {
    pub fn new(git: &Git) -> Result<Trees, Fail> {
        Ok(Trees { batch: Batch::start(git)?, seen: HashMap::new(), entries: 0 })
    }

    pub fn object(&mut self, id: &[u8]) -> Result<Vec<u8>, Fail> {
        let found = self.batch.get(id)?;
        Ok(found.ok_or_else(|| format!("git has no object {}", text(id)))?.data)
    }

    fn get(&mut self, id: &Id) -> Result<Rc<Vec<Entry>>, Fail> {
        if let Some(tree) = self.seen.get(id) {
            return Ok(Rc::clone(tree));
        }
        let data = self.object(id)?;
        let mut rest = data.as_slice();
        let mut entries = Vec::new();
        while !rest.is_empty() {
            let broken = || format!("tree {} cannot be read", text(id));
            let space = rest.iter().position(|b| *b == b' ').ok_or_else(broken)?;
            let zero = rest.iter().position(|b| *b == 0).ok_or_else(broken)?;
            let end = zero + 1 + id.len() / 2;
            let raw = rest.get(zero + 1..end).ok_or_else(broken)?;
            entries.push(Entry {
                mode: rest.get(..space).ok_or_else(broken)?.to_vec(),
                name: rest.get(space + 1..zero).ok_or_else(broken)?.to_vec(),
                id: raw.iter().flat_map(|b| format!("{b:02x}").into_bytes()).collect(),
            });
            rest = rest.get(end..).unwrap_or_default();
        }
        if self.entries > KEPT {
            self.seen.clear();
            self.entries = 0;
        }
        self.entries += entries.len();
        let tree = Rc::new(entries);
        self.seen.insert(id.clone(), Rc::clone(&tree));
        Ok(tree)
    }

    /// Every file that differs between two trees, and every one of a tree that is new or gone.
    pub fn changes(&mut self, old: Option<&Id>, new: Option<&Id>, above: &[u8], out: &mut Changes) -> Result<(), Fail> {
        if old == new {
            return Ok(());
        }
        if out.files.len() > PATHS || above.iter().filter(|b| **b == b'/').count() > DEPTH {
            return Err(format!("a commit changes over {PATHS} files, or one over {DEPTH} folders deep: refused").into());
        }
        let (old, new) = (old.map(|id| self.get(id)).transpose()?, new.map(|id| self.get(id)).transpose()?);
        let (old, new) = (old.as_deref().map_or(&[][..], Vec::as_slice), new.as_deref().map_or(&[][..], Vec::as_slice));
        let was: HashMap<&[u8], &Entry> = old.iter().map(|e| (e.name.as_slice(), e)).collect();
        out.steps += old.len() + new.len();
        out.within()?;
        let is: HashMap<&[u8], &Entry> = new.iter().map(|e| (e.name.as_slice(), e)).collect();
        for entry in old.iter().filter(|e| !is.contains_key(e.name.as_slice())) {
            self.change(Some(entry), None, above, out)?;
        }
        for entry in new {
            let before = was.get(entry.name.as_slice()).copied();
            if before.is_none_or(|b| b.id != entry.id || b.mode != entry.mode) {
                self.change(before, Some(entry), above, out)?;
            }
        }
        Ok(())
    }

    fn change(&mut self, old: Option<&Entry>, new: Option<&Entry>, above: &[u8], out: &mut Changes) -> Result<(), Fail> {
        let Some(name) = old.or(new).map(|e| e.name.as_slice()) else { return Ok(()) };
        let path = [above, name].concat();
        let below = [path.as_slice(), b"/"].concat();
        out.bytes += below.len();
        out.within()?;
        let tree = |entry: Option<&Entry>| entry.filter(|e| e.is_tree()).map(|e| e.id.clone());
        let (from, to) = (tree(old), tree(new));
        if from.is_some() || to.is_some() {
            self.changes(from.as_ref(), to.as_ref(), &below, out)?;
        }
        match (old, new) {
            (_, Some(new)) if !new.is_tree() => {
                out.files.push(Change { path, now: Some((new.plain_mode(), new.id.clone())) });
            }
            (Some(old), _) if !old.is_tree() => out.files.push(Change { path, now: None }),
            _ => {}
        }
        Ok(())
    }

    /// How many files of a tree `take` counts. A tree at a place where it was counted before is not walked again.
    pub fn count(
        &mut self,
        id: &Id,
        above: &[u8],
        known: &mut HashMap<(Id, Vec<u8>), usize>,
        take: &mut dyn FnMut(&[u8], &Entry) -> bool,
    ) -> Result<usize, Fail> {
        let key = (id.clone(), above.to_vec());
        if let Some(count) = known.get(&key) {
            return Ok(*count);
        }
        let mut count = 0;
        for entry in self.get(id)?.iter() {
            let path = [above, &entry.name].concat();
            count += if entry.is_tree() {
                self.count(&entry.id, &[path.as_slice(), b"/"].concat(), known, take)?
            } else {
                usize::from(take(&path, entry))
            };
        }
        known.insert(key, count);
        Ok(count)
    }
}

/// A commit or a tag as it is stored: its header lines, and its message.
pub struct Raw<'a> {
    pub head: &'a [u8],
    pub message: &'a [u8],
}

impl<'a> Raw<'a> {
    pub fn new(data: &'a [u8]) -> Raw<'a> {
        let end = data.windows(2).position(|two| two == b"\n\n");
        let (head, message) = end.map_or((data, b"".as_slice()), |at| data.split_at(at + 1));
        Raw { head, message: message.strip_prefix(b"\n").unwrap_or(message) }
    }

    /// The values of every header line that begins with `key` and a space.
    pub fn all(&self, key: &str) -> impl Iterator<Item = &'a [u8]> + use<'a> {
        let key = format!("{key} ").into_bytes();
        self.head.split(|b| *b == b'\n').filter_map(move |line| line.strip_prefix(key.as_slice()))
    }

    pub fn one(&self, key: &str) -> Option<&'a [u8]> {
        self.all(key).next()
    }

    pub fn is_signed(&self) -> bool {
        self.head.split(|b| *b == b'\n').any(|line| line.starts_with(b"gpgsig"))
    }
}

/// The address in an author, committer or tagger, in small letters.
pub fn address(person: &[u8]) -> Vec<u8> {
    let after = person.iter().position(|b| *b == b'<').and_then(|at| person.get(at + 1..)).unwrap_or(person);
    after.split(|b| *b == b'>').next().unwrap_or_default().to_ascii_lowercase()
}

#[cfg(test)]
mod tests {
    use super::{BYTES, Changes, STEPS};

    #[test]
    fn a_commit_has_a_limit_on_its_paths_and_its_entries() {
        let of = |steps, bytes| Changes { files: Vec::new(), steps, bytes }.within().is_ok();
        assert!(of(STEPS, BYTES));
        assert!(!of(STEPS + 1, 0));
        assert!(!of(0, BYTES + 1));
    }
}
