// SPDX-License-Identifier: GPL-3.0-or-later
//! What scrub-history is told: the label map, the owner's addresses, the drop list. A row that cannot be read refuses the
//! run by its line number, never by its text, which may hold a name.
use super::Stop;
use super::people::{self, Person};
use crate::git::{Fail, lines, text};
use crate::re;
use std::collections::{BTreeSet, HashSet};
use std::path::Path;

pub fn read(what: &str, path: &Path) -> Result<Vec<u8>, Fail> {
    std::fs::read(path).map_err(|_| Stop::refused(format!("{what} unreadable: {}", path.display())))
}

fn fields(line: &[u8]) -> Vec<&[u8]> {
    line.split(|b| *b == b'\t').collect()
}

/// The rows of a tab-separated list: no comment, no empty line; each with its number from 1.
fn rows(data: &[u8]) -> impl Iterator<Item = (usize, Vec<&[u8]>)> {
    let numbered = lines(data).enumerate().map(|(index, line)| (index + 1, line));
    numbered.filter(|(_, line)| !line.is_empty() && !line.starts_with(b"#")).map(|(number, line)| (number, fields(line)))
}

fn numbers(bad: &[usize]) -> String {
    bad.iter().map(|n| format!(" {n}")).collect()
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Rule {
    /// Replaced where it starts a word; one of under six characters must also end one.
    Name,
    /// Replaced only before a version: a name that is also a word.
    Stamp,
    /// Ends where a word ends, at any length: the home directory.
    Whole,
    /// Its label is itself: it comes back as it was, and nothing inside it is replaced.
    Kept,
}

pub struct Row {
    pub name: Vec<u8>,
    pub label: Vec<u8>,
    pub rule: Rule,
    /// The line of the map, or `home`.
    pub line: String,
}

/// The label map's rows, longest name first. A kept name is a row only when a relabelled one lies inside it. The home
/// directory is a row of its own, `~`, unless the map lists it.
pub fn label_rows(map: &[u8], home: &str, public_name: &str) -> Result<Vec<Row>, Fail> {
    let (mut found, mut bad, mut seen) = (Vec::new(), Vec::new(), HashSet::new());
    for (number, row) in rows(map) {
        let (name, label, flag) = (row.first(), row.get(1), row.get(2).copied().unwrap_or_default());
        let (Some(name), Some(label)) = (name, label) else {
            bad.push(number);
            continue;
        };
        let known = matches!(flag, b"" | b"ruled" | b"stamp");
        if row.len() > 3 || name.is_empty() || label.is_empty() || !known || !seen.insert(name.to_vec()) {
            bad.push(number);
        }
        let rule = match flag {
            _ if name == label => Rule::Kept,
            b"stamp" => Rule::Stamp,
            _ => Rule::Name,
        };
        found.push(Row { name: name.to_vec(), label: label.to_vec(), rule, line: number.to_string() });
    }
    if !bad.is_empty() {
        return Err(Stop::refused(format!("label map rows malformed, unruled or repeated (line numbers):{}", numbers(&bad))));
    }
    if found.iter().any(|r| r.rule != Rule::Kept && r.name.eq_ignore_ascii_case(public_name.as_bytes())) {
        return Err(Stop::refused("the source clone's user.name is a name the label map replaces"));
    }
    if home.len() > 1 && home.starts_with('/') && !found.iter().any(|r| r.name == home.as_bytes()) {
        found.push(Row { name: home.into(), label: b"~".to_vec(), rule: Rule::Whole, line: "home".to_string() });
    }
    let relabelled: Vec<Vec<u8>> = found.iter().filter(|r| r.rule != Rule::Kept).map(|r| r.name.to_ascii_lowercase()).collect();
    found.retain(|r| {
        let low = r.name.to_ascii_lowercase();
        r.rule != Rule::Kept || relabelled.iter().any(|name| low.windows(name.len()).any(|part| part == name))
    });
    found.sort_by(|a, b| b.name.len().cmp(&a.name.len()).then_with(|| a.name.cmp(&b.name)));
    Ok(found)
}

/// The addresses whose identities become the public one, in small letters.
pub fn owners(data: &[u8]) -> HashSet<Vec<u8>> {
    let first = |line: &[u8]| line.split(u8::is_ascii_whitespace).find(|f| !f.is_empty()).map(<[u8]>::to_ascii_lowercase);
    lines(data).filter_map(first).collect()
}

/// One line that goes, or that another takes the place of.
#[derive(Clone)]
pub struct Swap {
    /// A path, or the full id of a commit.
    pub key: Vec<u8>,
    pub old: Vec<u8>,
    pub new: Option<Vec<u8>>,
    pub row: usize,
}

#[derive(Default)]
pub struct Drops {
    pub given: bool,
    /// Paths left out, with their row; one that ends in `/` is a directory.
    pub paths: Vec<(Vec<u8>, usize)>,
    pub lines: Vec<Swap>,
    /// `key` is what the row says, until the commit it names is looked up.
    pub messages: Vec<Swap>,
    pub people: Vec<Person>,
}

pub fn drops(data: &[u8]) -> Result<Drops, Fail> {
    let mut drops = Drops { given: true, ..Drops::default() };
    let mut bad = Vec::new();
    for (number, row) in rows(data) {
        let swap = |key: &[u8], old: &[u8], new: Option<&&[u8]>| Swap {
            key: key.to_vec(),
            old: old.to_vec(),
            new: new.map(|n| n.to_vec()),
            row: number,
        };
        match row.as_slice() {
            [b"path", path] if !path.is_empty() && !re!(r"^/|(?:^|/)\.\.?(?:/|$)").is_match(path) => {
                drops.paths.push((path.to_vec(), number));
            }
            [b"line", path, old, new @ ..] if new.len() < 2 && !path.is_empty() && !path.ends_with(b"/") && !old.is_empty() => {
                drops.lines.push(swap(path, old, new.first()));
            }
            [b"message", commit, old, new @ ..]
                if new.len() < 2 && re!(r"^[0-9a-f]{7,64}$").is_match(commit) && !old.is_empty() =>
            {
                drops.messages.push(swap(commit, old, new.first()));
            }
            [b"person", was, name, mail] => match people::read(was, name, mail, number) {
                Some(person) => drops.people.push(person),
                None => bad.push(number),
            },
            _ => bad.push(number),
        }
    }
    if bad.is_empty() {
        Ok(drops)
    } else {
        Err(Stop::refused(format!("drop list rows malformed (line numbers):{}", numbers(&bad))))
    }
}

impl Drops {
    /// The row that leaves this path out.
    pub fn leaves_out(&self, path: &[u8]) -> Option<usize> {
        self.paths.iter().find(|(p, _)| covers(p, path)).map(|(_, row)| *row)
    }

    /// Every row's number, in the order of the list, with the word it begins with.
    pub fn rows(&self) -> Vec<(usize, &'static str)> {
        let mut all: Vec<(usize, &str)> = self.paths.iter().map(|(_, row)| (*row, "path")).collect();
        all.extend(self.lines.iter().map(|s| (s.row, "line")));
        all.extend(self.messages.iter().map(|s| (s.row, "message")));
        all.extend(self.people.iter().map(|p| (p.row, "person")));
        all.sort_unstable();
        all
    }
}

/// `row` is this path, or a directory (it ends in `/`) above it.
pub fn covers(row: &[u8], path: &[u8]) -> bool {
    path == row || (row.ends_with(b"/") && path.starts_with(row))
}

/// A text with the swaps applied, each line that is exactly `old`, a CR before its end kept; the rows that hit go to
/// `hit`.
pub fn swapped(data: &[u8], swaps: &[&Swap], mut hit: impl FnMut(usize)) -> Vec<u8> {
    let mut out = Vec::with_capacity(data.len());
    for line in lines(data) {
        let (body, cr) = line.strip_suffix(b"\r").map_or((line, b"".as_slice()), |body| (body, b"\r"));
        match swaps.iter().find(|s| s.old == body) {
            None => out.extend_from_slice(line),
            Some(swap) => {
                hit(swap.row);
                let Some(new) = &swap.new else { continue };
                out.extend_from_slice(new);
                out.extend_from_slice(cr);
            }
        }
        out.push(b'\n');
    }
    if !data.ends_with(b"\n") {
        out.pop();
    }
    out
}

/// Another repo's `old new` per line.
pub fn foreign(data: &[u8]) -> Vec<(Vec<u8>, Vec<u8>)> {
    let pair = |line: &[u8]| {
        let mut words = line.split(u8::is_ascii_whitespace).filter(|w| !w.is_empty()).map(<[u8]>::to_vec);
        Some((words.next()?, words.next()?))
    };
    lines(data).filter_map(pair).collect()
}

/// What decides an id beside the commits themselves: the same text, the same ids. `gone` is what the checks look for of the
/// people under another name: a new word in it was not looked for in an earlier result.
pub fn rules_text(
    version: &str,
    rows: &[Row],
    drops: &[u8],
    owners: &HashSet<Vec<u8>>,
    foreign: &[u8],
    public: &str,
    gone: &BTreeSet<Vec<u8>>,
) -> Vec<u8> {
    let mut owners: Vec<String> = owners.iter().map(|o| text(o)).collect();
    owners.sort();
    let mut all = format!("{version}\n{public}\n{}\n", owners.join("\n")).into_bytes();
    for row in rows {
        all.extend([row.name.as_slice(), b"\t", &row.label, format!("\t{:?}\n", row.rule).as_bytes()].concat());
    }
    all.extend([b"\ndrops\n", drops, b"\nforeign\n", foreign].concat());
    gone.iter().for_each(|word| all.extend([b"\ngone\n", word.as_slice()].concat()));
    all
}
