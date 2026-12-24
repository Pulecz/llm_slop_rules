// SPDX-License-Identifier: GPL-3.0-or-later
//! Wording: the text says that its owner wrote the code, where a model did.
//!
//! A claim is "I" (or "I've", "I have", up to one adverb) before a verb of making; "my code", "my own code"; or
//! such a verb before "by me". Quotations are blanked first: double, curly and single quotes, backticks; in prose
//! (Markdown, text files, commit messages) also fenced blocks and blockquotes. Prose is read a paragraph at a time,
//! so a claim or a quotation wrapped over a line break is seen whole; code a line at a time. A claim in HEAD's tree or
//! a commit message fails. One in an old version of a file, in a line HEAD no longer has, is listed once: it goes out
//! with the history, and the owner's read-through is where that is ruled.
use crate::git::{Fail, lines, text};
use crate::{Run, re};
use regex::bytes::Regex;
use std::collections::{BTreeSet, HashMap, HashSet};
use std::sync::LazyLock;

const MADE: &str = "(?:wrote|written|built|made|coded|programmed|developed|implemented|created|designed)";
const START: &str = "(?:^|[^A-Za-z0-9_])";
const END: &str = "(?:[^A-Za-z0-9_]|$)";

/// The three forms, `gap` between their words.
fn forms(gap: &str) -> [String; 3] {
    let adverb = "(?:also|just|then|first|once|originally|personally|mostly|actually|initially|partly|entirely|myself)";
    let have = format!("(?:(?:'|\\xE2\\x80\\x99)ve|{gap}have)?");
    [
        format!("{START}[Ii]{have}{gap}(?:{adverb}{gap})?{MADE}{END}"),
        format!("{START}[Mm]y{gap}(?:own{gap})?code{END}"),
        format!("{START}{MADE}{gap}(?:(?:entirely|solely|all|only){gap})?by{gap}me{END}"),
    ]
}

static CLAIMS: LazyLock<[Regex; 3]> =
    LazyLock::new(|| forms("[ \\t]+").map(|p| Regex::new(&format!("(?-u){p}")).expect("a pattern of our own")));

/// A claim over a line break too, quoted or not: a text without one holds no claim, and most have none.
static MAYBE: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(&format!("(?-u){}", forms("[ \\t\\n]+").join("|"))).expect("a pattern of our own"));

/// What stands in quotes. In single quotes a letter on both sides makes an apostrophe, which ends nothing.
fn quotes() -> [&'static Regex; 5] {
    [
        re!(r"`[^`]*`"),
        re!(r#""[^"]*""#),
        re!(r"\xE2\x80\x9C(?:[^\xE2]|\xE2[^\x80]|\xE2\x80[^\x9D])*\xE2\x80\x9D"),
        re!(r"(?:^|[^A-Za-z0-9])'(?:[A-Za-z]'[A-Za-z]|[^'])*'"),
        re!(r"\xE2\x80\x98[^\xE2]*\xE2\x80\x99"),
    ]
}

/// The lines of `data` that hold a claim.
pub fn claims(data: &[u8], prose: bool) -> BTreeSet<usize> {
    let mut reader = Reader::default();
    if !MAYBE.is_match(data) {
        return reader.found;
    }
    let mut fence = false;
    for (index, line) in lines(data).enumerate() {
        let number = index + 1;
        if !prose {
            reader.append(line, number);
            reader.finish();
        } else if re!(r"^[ \t]*(?:```|~~~)").is_match(line) {
            reader.finish();
            fence = !fence;
        } else if fence {
        } else if re!(r"^[ \t]*(?:$|>)").is_match(line) {
            reader.finish();
        } else if re!(r"^[ \t]*[|#]").is_match(line) {
            reader.finish();
            reader.append(line, number);
            reader.finish();
        } else {
            if re!(r"^[ \t]*(?:[-*+]|[0-9]+[.)])[ \t]").is_match(line) {
                reader.finish();
            }
            reader.append(line, number);
        }
    }
    reader.finish();
    reader.found
}

#[derive(Default)]
struct Reader {
    paragraph: Vec<u8>,
    /// Where each line of the paragraph starts in it, and its number in the file.
    starts: Vec<(usize, usize)>,
    found: BTreeSet<usize>,
}

impl Reader {
    fn append(&mut self, line: &[u8], number: usize) {
        if !self.starts.is_empty() {
            self.paragraph.push(b' ');
        }
        self.starts.push((self.paragraph.len(), number));
        self.paragraph.extend_from_slice(line);
    }

    fn finish(&mut self) {
        let mut text = std::mem::take(&mut self.paragraph);
        let starts = std::mem::take(&mut self.starts);
        // The cheap test, before any quotation is blanked.
        let who = re!(r"(?:^|[^A-Za-z0-9_])(?:[Ii]|[Mm]y|me)(?:[^A-Za-z0-9_]|$)");
        let what = re!(r"wrote|written|built|made|code|programmed|developed|implemented|created|designed");
        if !who.is_match(&text) || !what.is_match(&text) {
            return;
        }
        for quote in quotes() {
            text = blank(&text, quote);
        }
        for claim in &*CLAIMS {
            let mut from = 0;
            while let Some(found) = claim.find(text.get(from..).unwrap_or_default()) {
                let mut at = from + found.start();
                if !text.get(at).is_some_and(u8::is_ascii_alphabetic) {
                    at += 1;
                }
                if let Some((_, number)) = starts.iter().rev().find(|(start, _)| *start <= at) {
                    self.found.insert(*number);
                }
                from += found.end();
            }
        }
    }
}

/// Every match made of `#`, so that all positions stay.
fn blank(text: &[u8], quote: &Regex) -> Vec<u8> {
    let mut done = Vec::with_capacity(text.len());
    while let Some(found) = quote.find(text.get(done.len()..).unwrap_or_default()) {
        let start = done.len();
        done.extend_from_slice(text.get(start..start + found.start()).unwrap_or_default());
        done.resize(start + found.end(), b'#');
    }
    done.extend_from_slice(text.get(done.len()..).unwrap_or_default());
    done
}

pub fn is_prose(path: &[u8]) -> bool {
    re!(r"\.(?:md|markdown|txt|rst)$").is_match(path)
}

/// The line of a claim, with the next one where the claim runs on into it.
fn whole(all: &[&[u8]], number: usize, prose: bool) -> Vec<u8> {
    let line = all.get(number - 1).copied().unwrap_or_default();
    match all.get(number) {
        Some(next) if claims(line, prose).is_empty() => [line, b"\n", next].concat(),
        _ => line.to_vec(),
    }
}

/// The claims of the old versions of files, each by its text: where the history has it first.
#[derive(Default)]
pub struct Old(HashMap<Vec<u8>, (usize, String)>);

impl Old {
    /// Looks through one old version, the `index`th of the history.
    pub fn look(&mut self, run: &Run, index: usize, id: &[u8], path: &[u8], data: &[u8]) {
        let prose = is_prose(path);
        let found = claims(data, prose);
        if !found.is_empty() {
            let all: Vec<&[u8]> = lines(data).collect();
            for number in found {
                let place = || format!("history {} {}:{number}", text(id.get(..12).unwrap_or(id)), run.shown(path));
                self.0.entry(whole(&all, number, prose)).or_insert_with(|| (index, place()));
            }
        }
    }

    /// The whole history, for a run in which no other check has read it.
    fn read(run: &Run, in_tree: &HashSet<&[u8]>) -> Result<Old, Fail> {
        let mut old = Old::default();
        if !run.has_commits {
            return Ok(old);
        }
        let objects = run.git.read(&run.revisions(&["rev-list", "--objects", "--filter=object:type=blob"]))?;
        let blobs: Vec<(&[u8], &[u8])> = lines(&objects)
            .map(|line| line.split_at(line.iter().position(|b| *b == b' ').unwrap_or(line.len())))
            .filter(|(id, _)| !in_tree.contains(id))
            .map(|(id, path)| (id, path.get(1..).unwrap_or_default()))
            .collect();
        let ids: Vec<&[u8]> = blobs.iter().map(|(id, _)| *id).collect();
        run.git.each(&ids, |index, object| {
            if let Some((id, path)) = blobs.get(index).filter(|_| object.kind == b"blob" && !object.data.contains(&0)) {
                old.look(run, index, id, path, &object.data);
            }
            Ok(())
        })?;
        Ok(old)
    }
}

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let mut found: Vec<(Option<Vec<u8>>, String)> = Vec::new();
    let mut seen = HashSet::new();
    let blobs: Vec<_> = run.tree.entries.iter().filter(|e| e.kind == b"blob" && seen.insert(&e.id)).collect();
    let ids: Vec<&[u8]> = blobs.iter().map(|e| e.id.as_slice()).collect();
    let mut old = match run.old_claims.take() {
        Some(old) => old.0,
        None => Old::read(run, &ids.iter().copied().collect())?.0,
    };
    run.git.each(&ids, |index, object| {
        if let Some(entry) = blobs.get(index).filter(|_| !object.data.contains(&0)) {
            // A line HEAD still has is a finding of its own, or is quoted there.
            if !old.is_empty() {
                let all: Vec<&[u8]> = lines(&object.data).collect();
                all.iter().for_each(|line| drop(old.remove(*line)));
                all.windows(2).for_each(|pair| drop(old.remove(&pair.join(b"\n".as_slice()))));
            }
            for number in claims(&object.data, is_prose(&entry.path)) {
                found.push((Some(entry.path.clone()), format!("tree {}:{number}", run.shown(&entry.path))));
            }
        }
        Ok(())
    })?;
    if run.has_commits {
        let log = run.git.read(&run.revisions(&["log", "--format=%x00%h%n%B"]))?;
        for commit in log.split(|b| *b == 0).skip(1) {
            let at = commit.iter().position(|b| *b == b'\n').unwrap_or(commit.len());
            let (short, message) = commit.split_at(at);
            found.extend(
                claims(message.get(1..).unwrap_or_default(), true)
                    .into_iter()
                    .map(|n| (None, format!("message {}:{n}", text(short)))),
            );
        }
    }
    let mut count: HashMap<&[u8], usize> = HashMap::new();
    for path in found.iter().filter_map(|(path, _)| path.as_deref()) {
        *count.entry(path).or_default() += 1;
    }
    let (mut fails, mut accepted, mut ruled) = (0, 0, HashSet::new());
    for row in run.rulings.last_of("wording") {
        let got = count.get(row.path.as_slice()).copied().unwrap_or(0);
        if got == row.count {
            accepted += got;
            ruled.insert(row.path.clone());
        } else {
            fails += 1;
            let place = run.shown(&row.path);
            run.out.say("FAIL", "accept-mismatch", &format!("wording {place}: ruled {}, found {got}", row.count));
        }
    }
    for (_, place) in found.iter().filter(|(path, _)| !path.as_ref().is_some_and(|p| ruled.contains(p))) {
        fails += 1;
        run.out.say("FAIL", "wording", place);
    }
    let mut old: Vec<(usize, String)> = old.into_values().collect();
    old.sort_unstable();
    old.iter().for_each(|(_, place)| run.out.say("LIST", "wording", place));
    run.out.line(&format!("wording: {fails} FAIL, {} LIST, {accepted} accepted", old.len()));
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::{claims, whole};

    fn prose(text: &str) -> Vec<usize> {
        claims(text.as_bytes(), true).into_iter().collect()
    }

    #[test]
    fn claims_in_prose() {
        for (text, found) in [
            ("I wrote this.", vec![1]),
            ("i've also built it", vec![1]),
            ("I\u{2019}ve made it", vec![1]),
            ("I have written it", vec![1]),
            ("and then I\nwrote the rest", vec![1]),
            ("All of my own code is here", vec![1]),
            ("x\nwas written entirely by me.", vec![2]),
            ("I wrote a. I made b.\nI coded c", vec![1, 2]),
            ("The model wrote it; I read it", vec![]),
            ("we built the tests; my project is small", vec![]),
            ("# I wrote\nI said\n| I made |", vec![1, 3]),
        ] {
            assert_eq!(prose(text), found, "{text}");
        }
    }

    #[test]
    fn a_quotation_is_no_claim() {
        for text in [
            "\"I wrote\" is never written",
            "`my code` neither",
            "\u{201c}I made \u{2014} this\u{201d}",
            "\u{2018}I made this\u{2019}",
            "'I built it, it's mine' neither",
            "'don't say I built it'",
            "> I designed this",
            "```\nI made this\n\nI made this too\n```",
            "\"a quote that\nI wrote\"",
        ] {
            assert_eq!(prose(text), [0; 0], "{text}");
        }
    }

    #[test]
    fn a_claim_is_told_apart_by_its_whole_text() {
        let all: Vec<&[u8]> = vec![b"I wrote it", b"and I", b"built it", b"end"];
        assert_eq!(whole(&all, 1, true), b"I wrote it");
        assert_eq!(whole(&all, 2, true), b"and I\nbuilt it");
        assert_eq!(whole(&all, 4, true), b"end");
    }

    #[test]
    fn a_stray_quote_ends_with_its_paragraph() {
        assert_eq!(prose("a 5\" screen\n- my own code, \"really\""), [2]);
        assert_eq!(
            claims(b"a 5\" screen\n# my own code, \"really\"\nx = \"I wrote\"\n", false).into_iter().collect::<Vec<_>>(),
            [2]
        );
    }
}
