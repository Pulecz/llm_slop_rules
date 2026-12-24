// SPDX-License-Identifier: GPL-3.0-or-later
//! One text through the rewrite: names become their labels, then cited commits get their new ids.
//!
//! A name matches in any case, as release-check finds it, where it starts a word; one under six characters must also end
//! one. The longest name goes first, and what it became is never matched again: a label may hold a name.
use super::lists::{Row, Rule};
use super::{Id, Stop};
use crate::git::{Fail, text};
use crate::names::{compile, is_word, literal};
use crate::re;
use regex::bytes::Regex;
use std::borrow::Cow;
use std::collections::HashMap;

#[derive(Clone, Copy, PartialEq)]
pub enum Mode {
    /// A file's text or a message.
    Text,
    /// A path or a ref: a label's spaces are `-`, and a stamp row has no version to stand before.
    Path,
}

/// The spellings of one name: they differ in capitals alone.
struct Group {
    find: Regex,
    rows: Vec<usize>,
}

pub struct Labels {
    pub rows: Vec<Row>,
    groups: Vec<Group>,
    /// Matches wherever any of the names stands.
    candidate: Option<Regex>,
    /// The labels as this program writes them, longest first.
    masks: Vec<Vec<u8>>,
}

/// What was found: a row's number, and whether it was replaced (or left, a stamp row with no version behind it).
pub type Hits = Vec<(usize, bool)>;

enum Piece<'a> {
    Text(&'a [u8]),
    Label(Cow<'a, [u8]>),
}

fn with_capital(label: &[u8]) -> Vec<u8> {
    let mut label = label.to_vec();
    if let Some(first) = label.first_mut() {
        first.make_ascii_uppercase();
    }
    label
}

fn dashed(label: &[u8]) -> Vec<u8> {
    label.iter().map(|b| if *b == b' ' { b'-' } else { *b }).collect()
}

impl Labels {
    pub fn new(rows: Vec<Row>) -> Result<Labels, Fail> {
        let mut words: Vec<(Vec<u8>, Vec<usize>)> = Vec::new();
        for (index, row) in rows.iter().enumerate() {
            let low = row.name.to_ascii_lowercase();
            match words.iter_mut().find(|(word, _)| *word == low) {
                Some((_, group)) => group.push(index),
                None => words.push((low, vec![index])),
            }
        }
        let any: Vec<String> = words.iter().map(|(word, _)| literal(word)).collect();
        let candidate = if any.is_empty() { None } else { Some(compile(&format!("(?i:{})", any.join("|")))?) };
        let group = |(word, rows): (Vec<u8>, Vec<usize>)| Ok(Group { find: compile(&format!("(?i:{})", literal(&word)))?, rows });
        let groups = words.into_iter().map(group).collect::<Result<_, Fail>>()?;
        let written = rows.iter().filter(|r| r.rule != Rule::Kept).map(|r| r.label.clone());
        let mut masks: Vec<Vec<u8>> =
            written.flat_map(|l| [dashed(&l), with_capital(&l), dashed(&with_capital(&l)), l]).collect();
        masks.sort_by(|a, b| b.len().cmp(&a.len()).then_with(|| a.cmp(b)));
        masks.dedup();
        Ok(Labels { rows, groups, candidate, masks })
    }

    /// The text cut at what is replaced; `None` when nothing in it is.
    fn pieces<'a>(&'a self, data: &'a [u8], mode: Mode, hits: &mut Hits) -> Option<Vec<Piece<'a>>> {
        let candidate = self.candidate.as_ref()?;
        let (mut out, mut from, mut done) = (Vec::new(), 0, 0);
        while let Some(found) = candidate.find_at(data, from) {
            let (before, after) = data.split_at(found.start());
            let start = before.iter().rposition(|b| *b == b'\n').map_or(0, |at| at + 1);
            let end = after.iter().position(|b| *b == b'\n').map_or(data.len(), |at| found.start() + at);
            let mut line = vec![Piece::Text(data.get(start..end)?)];
            for group in &self.groups {
                if line.iter().any(|p| matches!(p, Piece::Text(t) if group.find.is_match(t))) {
                    line = line.into_iter().flat_map(|piece| self.split(group, piece, mode, hits)).collect();
                }
            }
            if line.iter().any(|p| matches!(p, Piece::Label(_))) {
                out.push(Piece::Text(data.get(done..start)?));
                out.append(&mut line);
                done = end;
            }
            if end >= data.len() {
                break;
            }
            from = end + 1;
        }
        if out.is_empty() {
            return None;
        }
        out.push(Piece::Text(data.get(done..)?));
        Some(out)
    }

    /// One piece of a line, cut at one name.
    fn split<'a>(&'a self, group: &Group, piece: Piece<'a>, mode: Mode, hits: &mut Hits) -> Vec<Piece<'a>> {
        let Piece::Text(text) = piece else { return vec![piece] };
        // What stands beside a piece is a label or the end of the line, never a part of a word.
        let (mut out, mut start, mut from) = (Vec::new(), 0, 0);
        while let Some(found) = group.find.find_at(text, from) {
            let (at, end, word) = (found.start(), found.end(), found.as_bytes());
            let spelled = group.rows.iter().find(|r| self.rows.get(**r).is_some_and(|row| row.name == word));
            let Some((index, row)) = spelled.or(group.rows.first()).and_then(|r| Some((*r, self.rows.get(*r)?))) else {
                break;
            };
            let before = if at > start { text.get(at - 1) } else { None };
            let tail = text.get(end..).unwrap_or_default();
            let inside = is_word(word.first()) && is_word(before);
            let must_end = word.len() < 6 || row.rule == Rule::Whole;
            let runs_on = must_end && is_word(word.last()) && is_word(tail.first());
            let mut replaced = !inside && !runs_on && !(row.rule == Rule::Stamp && mode == Mode::Path);
            if replaced && row.rule == Rule::Stamp && !re!(r"^ v?[0-9]").is_match(tail) {
                hits.push((index, false));
                replaced = false;
            }
            if !replaced {
                from = at + 1;
                continue;
            }
            out.extend(text.get(start..at).filter(|t| !t.is_empty()).map(Piece::Text));
            out.push(Piece::Label(if row.rule == Rule::Kept {
                Cow::Borrowed(word)
            } else {
                hits.push((index, true));
                let capital =
                    word.first().is_some_and(u8::is_ascii_uppercase) && row.name.first().is_some_and(u8::is_ascii_lowercase);
                let label = if capital { Cow::Owned(with_capital(&row.label)) } else { Cow::Borrowed(row.label.as_slice()) };
                if mode == Mode::Path { Cow::Owned(dashed(&label)) } else { label }
            }));
            (start, from) = (end, end);
        }
        out.extend(text.get(start..).filter(|t| !t.is_empty() || out.is_empty()).map(Piece::Text));
        out
    }

    /// A path or a ref under its new name.
    pub fn path(&self, path: &[u8], hits: &mut Hits) -> Vec<u8> {
        self.pieces(path, Mode::Path, hits).map_or_else(|| path.to_vec(), |pieces| join(&pieces))
    }

    /// The text after both changes, or None when it stays as it is.
    pub fn text(&self, data: &[u8], cited: &Cited, hits: &mut Hits) -> Result<Option<Vec<u8>>, Fail> {
        let Some(mut pieces) = self.pieces(data, Mode::Text, hits) else { return cited.renewed(data) };
        for piece in &mut pieces {
            if let Piece::Text(text) = piece
                && let Some(new) = cited.renewed(text)?
            {
                *piece = Piece::Label(Cow::Owned(new));
            }
        }
        Ok(Some(join(&pieces)).filter(|new| new != data))
    }

    /// The lines a name still stands in, the labels hidden: each by itself, with how often this rewrite would still
    /// replace something in it.
    pub fn left(&self, data: &[u8], mut take: impl FnMut(&[u8], usize)) {
        let Some(candidate) = &self.candidate else { return };
        let mut from = 0;
        while let Some(found) = candidate.find_at(data, from) {
            let (before, after) = data.split_at(found.start());
            let start = before.iter().rposition(|b| *b == b'\n').map_or(0, |at| at + 1);
            let end = after.iter().position(|b| *b == b'\n').map_or(data.len(), |at| found.start() + at);
            let mut line = data.get(start..end).unwrap_or_default().to_vec();
            for mask in &self.masks {
                line = hidden(&line, mask);
            }
            let mut hits = Vec::new();
            self.pieces(&line, Mode::Text, &mut hits);
            take(&line, hits.iter().filter(|(_, replaced)| *replaced).count());
            if end >= data.len() {
                break;
            }
            from = end + 1;
        }
    }
}

/// The line with every `mask` in it made one byte that is part of no word.
fn hidden(line: &[u8], mask: &[u8]) -> Vec<u8> {
    let (mut out, mut from) = (Vec::with_capacity(line.len()), 0);
    while let Some(rest) = line.get(from..).filter(|r| !r.is_empty()) {
        if rest.starts_with(mask) {
            out.push(3);
            from += mask.len();
        } else {
            out.extend(rest.first());
            from += 1;
        }
    }
    out
}

fn join(pieces: &[Piece]) -> Vec<u8> {
    let part = |piece: &Piece| match piece {
        Piece::Text(text) => text.to_vec(),
        Piece::Label(label) => label.to_vec(),
    };
    pieces.iter().flat_map(part).collect()
}

/// Commits by the first seven characters of their id.
#[derive(Default)]
struct Index(HashMap<Vec<u8>, Vec<Id>>);

impl Index {
    fn new<'a>(ids: impl Iterator<Item = &'a Id>) -> Index {
        let mut index: HashMap<Vec<u8>, Vec<Id>> = HashMap::new();
        for id in ids {
            index.entry(id.iter().take(7).copied().collect()).or_default().push(id.clone());
        }
        Index(index)
    }

    /// The one commit this word cites. More than one: nobody can say which.
    fn resolve(&self, word: &[u8]) -> Result<Option<&Id>, Fail> {
        let mut cited = self.0.get(word.get(..7).unwrap_or_default()).into_iter().flatten().filter(|id| id.starts_with(word));
        match (cited.next(), cited.next()) {
            (Some(_), Some(_)) => Err(Stop::cited(format!("cited hash {} is ambiguous", text(word)))),
            (id, _) => Ok(id),
        }
    }
}

/// The commits a text may cite: a hex word of 7 characters or more that begins exactly one id. It becomes the new id's
/// beginning, as long as it was.
#[derive(Default)]
pub struct Cited {
    own: Index,
    foreign: Index,
    renamed: HashMap<Id, Id>,
    longest: usize,
}

impl Cited {
    pub fn new(old: &[Id], foreign: Vec<(Vec<u8>, Vec<u8>)>) -> Cited {
        let longest = old.first().map_or(40, Vec::len);
        let (own, others) = (Index::new(old.iter()), Index::new(foreign.iter().map(|(old, _)| old)));
        Cited { own, foreign: others, renamed: foreign.into_iter().collect(), longest }
    }

    pub fn rewritten(&mut self, old: Id, new: Id) {
        self.renamed.insert(old, new);
    }

    pub fn of(&self, old: &[u8]) -> Option<&Id> {
        self.renamed.get(old)
    }

    /// Every word of a text that may be a commit's id, with where it stands.
    pub fn words<'a>(&self, data: &'a [u8]) -> impl Iterator<Item = (usize, &'a [u8])> + use<'a> {
        let longest = self.longest;
        let mut at = 0;
        std::iter::from_fn(move || {
            while let Some(byte) = data.get(at) {
                let start = at;
                let hex = |b: &u8| matches!(*b, b'0'..=b'9' | b'a'..=b'f');
                if !hex(byte) {
                    at += 1;
                    continue;
                }
                at += data.get(at..)?.iter().take_while(|b| hex(b)).count();
                let before = start.checked_sub(1).and_then(|i| data.get(i));
                if (7..=longest).contains(&(at - start)) && !is_word(before) && !is_word(data.get(at)) {
                    return Some((start, data.get(start..at)?));
                }
            }
            None
        })
    }

    /// True when the word still begins the id of an old commit that has another one now.
    pub fn is_old(&self, word: &[u8]) -> bool {
        let old = |id: &Id| id.starts_with(word) && self.of(id) != Some(id);
        self.own.0.get(word.get(..7).unwrap_or_default()).is_some_and(|ids| ids.iter().any(old))
    }

    fn renewed(&self, data: &[u8]) -> Result<Option<Vec<u8>>, Fail> {
        let mut new: Option<Vec<u8>> = None;
        for (start, word) in self.words(data) {
            let id = match self.own.resolve(word)? {
                Some(old) => Some(self.of(old).ok_or_else(|| {
                    Stop::cited(format!(
                        "commit {} is cited before it is rewritten: by an older commit, or one beside it",
                        text(word)
                    ))
                })?),
                None => self.foreign.resolve(word)?.and_then(|old| self.of(old)),
            };
            if let Some(id) = id {
                let copy = new.get_or_insert_with(|| data.to_vec());
                copy.iter_mut().skip(start).take(word.len()).zip(id).for_each(|(byte, of)| *byte = *of);
            }
        }
        Ok(new)
    }
}

#[cfg(test)]
mod tests {
    use super::super::lists::label_rows;
    use super::*;

    fn labels(map: &str) -> Labels {
        Labels::new(label_rows(map.as_bytes(), "/home/owner", "pubname").expect("rows")).expect("labels")
    }

    /// A text with its labels, no cited commit in it.
    fn plain(labels: &Labels, data: &str) -> String {
        let new = labels.text(data.as_bytes(), &Cited::default(), &mut Vec::new()).expect("no commit is cited");
        new.map_or_else(|| data.to_string(), |new| text(&new))
    }

    const MAP: &str = "zorb-player\ta player\nzorb\tan editor\tstamp\nzorb-player_view\tzorb-player_view\nkip\ta kip time\truled\n\
                       zorb two\tzorb two\nzorb-player_view_pro\tan add-on\nHoward\tHal\nhoward\ta friend\n";

    #[test]
    fn a_name_becomes_its_label_in_any_case() {
        let labels = labels(MAP);
        for (from, to) in [
            ("zorb-player, Zorb-Player and ZORB-PLAYER", "a player, A player and A player"),
            ("Howard, howard, HOWARD", "Hal, a friend, Hal"),
            ("zorb-players run on, xzorb-player does not", "a players run on, xzorb-player does not"),
            ("a kip, a Kip. No kipper, no skip", "a a kip time, a A kip time. No kipper, no skip"),
            ("zorb 1.2, Zorb v2, zorb three", "an editor 1.2, An editor v2, zorb three"),
            ("Zorb-Player_View stays, Zorb-player_view_test too", "Zorb-Player_View stays, Zorb-player_view_test too"),
            ("in /home/owner/x, not in /home/owners/x", "in ~/x, not in /home/owners/x"),
            ("kip\nkip kip\n\nkipkip", "a kip time\na kip time a kip time\n\nkipkip"),
        ] {
            assert_eq!(plain(&labels, from), to);
        }
        let mut hits = Vec::new();
        assert_eq!(labels.path(b"docs/Zorb-player/kip.md", &mut hits), b"docs/A-player/a-kip-time.md");
        assert_eq!(hits.len(), 2);
        assert_eq!(labels.path(b"zorb two/kip.md", &mut hits), b"zorb two/a-kip-time.md");
        assert_eq!(labels.path(b"zorb two/zorb 1.md", &mut hits), b"zorb two/zorb 1.md");
        assert_eq!(hits.len(), 3);
    }

    #[test]
    fn a_label_that_holds_a_name_is_no_name_left() {
        let labels = labels(MAP);
        let left = |line: &str| {
            let mut n = Vec::new();
            labels.left(line.as_bytes(), |_, hits| n.push(hits));
            n
        };
        assert_eq!(left("a kip time, A kip time and a-kip-time.md"), [0]);
        assert_eq!(left("nothing\na kip time beside a KIP\nzorb-player_view"), [1, 0]);
        assert_eq!(left("zorb-player_view_pro beside zorb-player_view"), [1]);
    }

    #[test]
    fn a_cited_commit_gets_its_new_id() {
        let id = |c: &str| c.repeat(20).into_bytes();
        let (a, b, new) = (id("1a"), id("2b"), id("9f"));
        let other = (id("3c"), id("7e"));
        let mut cited = Cited::new(&[a.clone(), b.clone()], vec![other]);
        cited.rewritten(a, new);
        let labels = labels(MAP);
        let through = |line: &str| {
            let new = labels.text(line.as_bytes(), &cited, &mut Vec::new())?;
            Ok::<_, Fail>(new.map(|n| text(&n)))
        };
        assert_eq!(through("see 1a1a1a1 and 1a1a1a1a1a.").expect("text").as_deref(), Some("see 9f9f9f9 and 9f9f9f9f9f."));
        assert_eq!(through("kip 1a1a1a1").expect("text").as_deref(), Some("a kip time 9f9f9f9"));
        assert_eq!(through("3c3c3c3 upstream").expect("text").as_deref(), Some("7e7e7e7 upstream"));
        assert_eq!(through("1a1a1a, x1a1a1a1, 1a1a1a1b, 1A1A1A1, deadbeef").expect("text"), None);
        assert_eq!(super::super::code(&through("2b2b2b2").expect_err("not rewritten")), 3);
        let twice = Cited::new(&[id("1a"), [b"1a1a1a1a".to_vec(), vec![b'0'; 32]].concat()], Vec::new());
        assert_eq!(super::super::code(&twice.renewed(b"1a1a1a1").expect_err("two commits")), 3);
    }
}
