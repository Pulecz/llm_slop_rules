// SPDX-License-Identifier: GPL-3.0-or-later
//! What counts as private in a line of text: the owner's words, the label map's names, and the patterns
//! for a home, an address, an IP and a MAC.
use crate::git::{Fail, lines, printable, text};
use crate::re;
use regex::bytes::Regex;
use std::borrow::Cow;
use std::collections::BTreeMap;
use std::ffi::{OsStr, OsString};
use std::os::unix::ffi::OsStrExt;
use std::path::Path;
use std::process::Command;

/// A private word. `class` is what a finding prints in its place.
struct Token {
    word: Vec<u8>,
    find: Regex,
    class: String,
    /// A hit only before a version: a name that is also a word.
    stamp: bool,
    /// The names kept as they are that hold this one, each with its offset there: no hit inside them.
    kept: Vec<(Vec<u8>, usize)>,
}

/// One row of the label map, `name<TAB>label<TAB>flag`.
#[derive(PartialEq)]
enum Row {
    Relabelled,
    Stamp,
    Kept,
}

#[derive(Default)]
pub struct Sources<'a> {
    /// The owner's words, one a line; None when the file cannot be read.
    pub tokens: Option<Vec<u8>>,
    pub map: Option<Vec<u8>>,
    pub home: &'a str,
    pub host: &'a str,
    /// git's global identity, the one that must not be in a public commit.
    pub git_name: &'a str,
    pub git_mail: &'a str,
    /// The clone's public name and login: never private words.
    pub public: [&'a str; 2],
}

pub struct Names {
    tokens: Vec<Token>,
    /// Matches in every line that can hold a hit, and in some that hold none.
    candidate: Regex,
    home: Vec<u8>,
    git_mail: Vec<u8>,
    /// The public name or login is on a list of private words.
    pub public_listed: bool,
    /// Rows of the label map that cannot be read.
    pub bad_rows: usize,
}

/// The shortest run of readable characters in a binary in which a word of under six counts. By chance alone the bytes
/// of a picture spell a word of three about once in ten megabytes, and hardly ever inside such a run.
const RUN: usize = 16;

/// A file with a zero byte, as text where it is one: UTF-16, or a text in which a few such bytes stand.
fn readable(data: &[u8]) -> Option<Cow<'_, [u8]>> {
    let zeros = |from: usize| data.iter().skip(from).step_by(2).filter(|b| **b == 0).count();
    let (even, odd) = (zeros(0), zeros(1));
    let wide = |count: usize, other: usize| count * 4 > data.len() && other * 10 < count;
    let decoded = match data {
        [0xFF, 0xFE, rest @ ..] => Some(utf16(rest, u16::from_le_bytes)),
        [0xFE, 0xFF, rest @ ..] => Some(utf16(rest, u16::from_be_bytes)),
        _ if wide(odd, even) => Some(utf16(data, u16::from_le_bytes)),
        _ if wide(even, odd) => Some(utf16(data, u16::from_be_bytes)),
        _ => None,
    };
    let text = decoded.map_or(Cow::Borrowed(data), Cow::Owned);
    let unprintable = text.iter().filter(|b| **b < 0x20 && !matches!(**b, b'\t' | b'\n' | b'\r' | 0x0C | 0x1B)).count();
    (unprintable * 20 <= text.len()).then_some(text)
}

fn utf16(data: &[u8], unit: fn([u8; 2]) -> u16) -> Vec<u8> {
    let units = data.as_chunks::<2>().0.iter().map(|pair| unit(*pair));
    char::decode_utf16(units).map(|c| c.unwrap_or(char::REPLACEMENT_CHARACTER)).collect::<String>().into_bytes()
}

/// Texts in UTF-16 inside a file that is none: from an even byte or an odd one, in either order. Nothing where none are.
fn parts(data: &[u8]) -> impl Iterator<Item = Vec<u8>> {
    let from_bytes: [fn([u8; 2]) -> u16; 2] = [u16::from_le_bytes, u16::from_be_bytes];
    let ways = if re!(r"(?:[\t\n\r -~]\x00){3}").is_match(data) { &from_bytes[..] } else { &[] };
    let ways: Vec<_> = ways.iter().flat_map(|unit| [(*unit, 0), (*unit, 1)]).collect();
    ways.into_iter().map(|(unit, from)| utf16(data.get(from..).unwrap_or_default(), unit))
}

/// Does a file hold what the pattern finds, in any of the readings `Names::scan_file` has?
pub fn holds(pattern: &Regex, data: &[u8]) -> bool {
    if pattern.is_match(data) {
        return true;
    }
    match readable(data) {
        _ if !data.contains(&0) => false,
        Some(text) => pattern.is_match(&text),
        None => parts(data).any(|text| pattern.is_match(&text)),
    }
}

pub fn is_word(byte: Option<&u8>) -> bool {
    byte.is_some_and(|b| b.is_ascii_alphanumeric() || *b == b'_')
}

/// A pattern for these very bytes.
pub fn literal(word: &[u8]) -> String {
    word.iter().map(|b| if b.is_ascii_alphanumeric() { char::from(*b).to_string() } else { format!("\\x{b:02X}") }).collect()
}

pub fn compile(pattern: &str) -> Result<Regex, Fail> {
    Ok(Regex::new(&format!("(?-u){pattern}"))?)
}

impl Names {
    pub fn new(from: &Sources) -> Result<Names, Fail> {
        let mut names = Names {
            tokens: Vec::new(),
            candidate: compile("$^")?,
            home: from.home.as_bytes().to_vec(),
            git_mail: from.git_mail.to_ascii_lowercase().into_bytes(),
            public_listed: false,
            bad_rows: 0,
        };
        let public: Vec<Vec<u8>> =
            from.public.iter().map(|p| p.to_ascii_lowercase().into_bytes()).filter(|p| !p.is_empty()).collect();
        for (index, line) in lines(from.tokens.as_deref().unwrap_or_default()).enumerate() {
            names.listed(line, format!("token:{}", index + 1), false, &public)?;
        }
        let first = names.tokens.len();
        let mut kept = Vec::new();
        for (index, line) in lines(from.map.as_deref().unwrap_or_default()).enumerate() {
            if line.is_empty() || line.starts_with(b"#") {
                continue;
            }
            let fields: Vec<&[u8]> = line.split(|b| *b == b'\t').collect();
            let field = |n: usize| fields.get(n).copied().unwrap_or_default();
            let flag = matches!(field(2), b"" | b"ruled" | b"stamp");
            if !matches!(fields.len(), 2 | 3) || field(0).is_empty() || field(1).is_empty() || !flag {
                names.bad_rows += 1;
            }
            let row = if field(0) == field(1) {
                Row::Kept
            } else if field(2) == b"stamp" {
                Row::Stamp
            } else {
                Row::Relabelled
            };
            if row == Row::Kept {
                kept.push(field(0).to_ascii_lowercase());
            } else {
                names.listed(field(0), format!("name:{}", index + 1), row == Row::Stamp, &public)?;
            }
        }
        for token in names.tokens.iter_mut().skip(first) {
            for name in &kept {
                let mut from = 0;
                while let Some(found) = token.find.find_at(name, from) {
                    token.kept.push((name.clone(), found.start()));
                    from = found.start() + 1;
                }
            }
        }
        for (word, class) in [(from.home, "home"), (from.host, "host"), (from.git_name, "git-name"), (from.git_mail, "git-email")]
        {
            let word = word.to_ascii_lowercase();
            let shown = public.iter().any(|p| p == word.as_bytes()) || (class == "git-email" && word.contains("noreply"));
            if !shown {
                names.add(word.as_bytes(), class.to_string(), false)?;
            }
        }
        let words: Vec<String> = names.tokens.iter().map(|t| format!("(?i:{})", literal(&t.word))).collect();
        let patterns = [
            r"/(?:home|Users)/[A-Za-z0-9._-]",
            r"(?:~|\$HOME|\$\{HOME\})/[A-Za-z0-9_]",
            r"[A-Za-z0-9._%+-]@[A-Za-z0-9-]+\.",
            r"(?:10|192\.168|172)\.[0-9]+\.[0-9]",
            r"[0-9A-Fa-f]{2}:[0-9A-Fa-f]{2}:[0-9A-Fa-f]{2}:",
        ];
        let all: Vec<&str> = words.iter().map(String::as_str).chain(patterns).collect();
        names.candidate = compile(&all.join("|"))?;
        Ok(names)
    }

    /// A row of one of the owner's lists. The clone's public name is no private word: on a list, it is a fault there.
    fn listed(&mut self, word: &[u8], class: String, stamp: bool, public: &[Vec<u8>]) -> Result<(), Fail> {
        if public.contains(&word.strip_suffix(b"\r").unwrap_or(word).to_ascii_lowercase()) {
            self.public_listed = true;
            return Ok(());
        }
        self.add(word, class, stamp)
    }

    fn add(&mut self, word: &[u8], class: String, stamp: bool) -> Result<(), Fail> {
        let word = word.strip_suffix(b"\r").unwrap_or(word).to_ascii_lowercase();
        if !word.is_empty() {
            let find = compile(&literal(&word))?;
            self.tokens.push(Token { word, find, class, stamp, kept: Vec::new() });
        }
        Ok(())
    }

    /// The classes a line holds a hit of.
    pub fn hits(&self, line: &[u8]) -> Vec<&str> {
        let low = line.to_ascii_lowercase();
        let mut found: Vec<&str> = self.tokens.iter().filter(|t| t.stands_in(&low)).map(|t| t.class.as_str()).collect();
        if self.foreign_home(line) {
            found.push("path");
        }
        if re!(r"(?:~|\$HOME|\$\{HOME\})/[A-Za-z0-9_]").is_match(line) {
            found.push("home-path");
        }
        if self.address(line) {
            found.push("mail");
        }
        if re!(r"(?:^|[^0-9.])(?:10\.[0-9]+\.[0-9]+\.[0-9]+|192\.168\.[0-9]+\.[0-9]+|172\.(?:1[6-9]|2[0-9]|3[01])\.[0-9]+\.[0-9]+)(?:[^0-9.]|$)").is_match(line) {
            found.push("ip");
        }
        if re!(r"(?:^|[^0-9A-Fa-f:])(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}(?:[^0-9A-Fa-f:]|$)").is_match(line) {
            found.push("mac");
        }
        found
    }

    /// A word of the owner's own is in it: of the lists, or this machine's and git's. The general patterns do not count.
    pub fn knows(&self, line: &[u8]) -> bool {
        let low = line.to_ascii_lowercase();
        self.tokens.iter().any(|t| t.stands_in(&low))
    }

    fn foreign_home(&self, line: &[u8]) -> bool {
        re!(r"/(?:home|Users)/[A-Za-z0-9._-]+").find_iter(line).any(|m| !self.own_or_example_home(m.as_bytes()))
    }

    fn own_or_example_home(&self, path: &[u8]) -> bool {
        let user = path.rsplit(|b| *b == b'/').next().unwrap_or_default();
        path == self.home || matches!(user, b"user" | b"username" | b"you" | b"me" | b"example" | b"name")
    }

    /// A mail address that is somebody's: not a noreply one, not a name RFC 2606 reserves, not `git@host`. And not a picture
    /// at a scale (`icon@2x.png`): none of those endings is a top-level domain.
    fn address(&self, line: &[u8]) -> bool {
        let shape = re!(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z][A-Za-z]+");
        let mut from = 0;
        while let Some(found) = shape.find_at(line, from) {
            let mut mail = found.as_bytes().to_ascii_lowercase();
            // After a backslash the first letter is an escape's (`\n@app.route` in a string literal). An address right
            // behind the last one has no character before it that is still to be read.
            if found.start() > from && line.get(found.start() - 1) == Some(&b'\\') {
                mail.remove(0);
            }
            from = found.end();
            let skipped = mail.starts_with(b"@")
                || mail == self.git_mail
                || re!(r"noreply|@example\.(?:com|org|net)$|\.(?:invalid|example)$|^git@").is_match(&mail)
                || re!(r"@(?:[0-9]\.)?[0-9]{1,2}x\.(?:png|jpe?g|webp|gif|svg|avif|json)$").is_match(&mail);
            if !skipped {
                return true;
            }
        }
        false
    }

    /// Every line of `data` that holds a hit, with its number.
    pub fn scan(&self, data: &[u8], mut take: impl FnMut(usize, Vec<&str>)) {
        let (mut from, mut counted, mut number) = (0, 0, 1);
        while let Some(found) = self.candidate.find_at(data, from) {
            let (before, after) = data.split_at(found.start());
            let start = before.iter().rposition(|b| *b == b'\n').map_or(0, |at| at + 1);
            let end = after.iter().position(|b| *b == b'\n').map_or(data.len(), |at| found.start() + at);
            number += data.get(counted..start).unwrap_or_default().iter().filter(|b| **b == b'\n').count();
            counted = start;
            let hits = self.hits(data.get(start..end).unwrap_or_default());
            if !hits.is_empty() {
                take(number, hits);
            }
            if end >= data.len() {
                break;
            }
            from = end + 1;
        }
    }

    /// `scan` for any file. In one that is no text only the owner's own words, names and folders count, and another
    /// user's home: an address or a number in a font or a program is its author's.
    pub fn scan_file(&self, data: &[u8], mut take: impl FnMut(usize, Vec<&str>)) {
        if !data.contains(&0) {
            return self.scan(data, take);
        }
        if let Some(text) = readable(data) {
            self.scan(&text, &mut take);
            // What two bytes at its start call UTF-16 can be a plain text all the same.
            if matches!(text, Cow::Owned(_)) {
                self.scan(data, &mut take);
            }
            return;
        }
        self.scan_runs(data, &mut take);
        // A program or a database keeps its texts in UTF-16. The four readings overlap and count their lines apart, so each
        // class counts once, where it was seen first.
        let mut seen: BTreeMap<String, usize> = BTreeMap::new();
        for text in parts(data) {
            self.scan_runs(&text, &mut |number, hits: Vec<&str>| {
                for class in hits {
                    let first = seen.entry(class.to_string()).or_insert(number);
                    *first = number.min(*first);
                }
            });
        }
        seen.iter().for_each(|(class, number)| take(*number, vec![class]));
    }

    /// Each run of readable characters that holds a hit, with the number of its line.
    fn scan_runs(&self, data: &[u8], take: &mut impl FnMut(usize, Vec<&str>)) {
        let shown = |b: &u8| matches!(*b, b'\t' | b' '..=b'~');
        let (mut from, mut counted, mut number) = (0, 0, 1);
        while let Some(found) = self.candidate.find_at(data, from) {
            let (before, after) = (data.get(..found.start()).unwrap_or_default(), data.get(found.end()..).unwrap_or_default());
            let start = before.iter().rposition(|b| !shown(b)).map_or(0, |at| at + 1);
            let end = found.end() + after.iter().position(|b| !shown(b)).unwrap_or(after.len());
            number += data.get(counted..start).unwrap_or_default().iter().filter(|b| **b == b'\n').count();
            counted = start;
            let run = data.get(start..end).unwrap_or_default();
            let low = run.to_ascii_lowercase();
            let long = run.len() >= RUN;
            let own = self.tokens.iter().filter(|t| (long || t.word.len() >= 6) && t.stands_in(&low));
            let mut hits: Vec<&str> = own.map(|t| t.class.as_str()).collect();
            hits.extend(self.foreign_home(run).then_some("path"));
            if !hits.is_empty() {
                take(number, hits);
            }
            from = end.max(from + 1);
            if from > data.len() {
                break;
            }
        }
    }

    /// A line that is printed holds no private word: one of the owner's lists is in it, inside a longer word too.
    pub fn holds_listed(&self, line: &[u8]) -> bool {
        let low = line.to_ascii_lowercase();
        self.tokens
            .iter()
            .any(|t| !t.stamp && (t.class.starts_with("token:") || t.class.starts_with("name:")) && t.find.is_match(&low))
    }
}

impl Token {
    fn stands_in(&self, low: &[u8]) -> bool {
        let short = self.word.len() < 6;
        let mut from = 0;
        while let Some(found) = self.find.find_at(low, from) {
            let (at, tail) = (found.start(), low.get(found.end()..).unwrap_or_default());
            let before = at.checked_sub(1).and_then(|i| low.get(i));
            let inside_word = is_word(self.word.first()) && is_word(before);
            let runs_on = short && is_word(self.word.last()) && is_word(tail.first());
            let no_version = self.stamp && !re!(r"^ v?[0-9]").is_match(tail);
            if !inside_word && !runs_on && !no_version && !self.covered(low, at) {
                return true;
            }
            from = at + 1;
        }
        false
    }

    /// The hit at `at` is a part of a name kept as it is, which stands there as a word. A kept name of six
    /// characters or more may run on, as a relabelled one may.
    fn covered(&self, low: &[u8], at: usize) -> bool {
        self.kept.iter().any(|(name, offset)| {
            let Some(start) = at.checked_sub(*offset) else { return false };
            let end = start + name.len();
            let before = start.checked_sub(1).and_then(|i| low.get(i));
            low.get(start..end) == Some(name.as_slice())
                && !(is_word(name.first()) && is_word(before))
                && !(name.len() < 6 && is_word(name.last()) && is_word(low.get(end)))
        })
    }
}

/// `release-check --names [<file>...]`: the label map's names in files, by default every tracked one, for a repo's own
/// checks. True when one is there.
pub fn in_files(map: &Path, files: &[OsString]) -> Result<bool, Fail> {
    let map = std::fs::read(map).map_err(|e| format!("the label map {}: {e}", map.display()))?;
    let mut tracked = Vec::new();
    if files.is_empty() {
        let list = Command::new("git").args(["ls-files", "-z"]).output()?;
        if !list.status.success() {
            return Err("git ls-files failed: name the files, or start in a repo".into());
        }
        // A file that is tracked and gone, or a link to a folder, holds no text.
        let paths = list.stdout.split(|b| *b == 0).map(|p| OsStr::from_bytes(p).to_os_string());
        tracked.extend(paths.filter(|p| Path::new(p).is_file()));
    }
    let names = Names::new(&Sources { map: Some(map), ..Sources::default() })?;
    let mut any = false;
    for file in files.iter().chain(&tracked) {
        let data = std::fs::read(file).map_err(|e| format!("{}: {e}", Path::new(file).display()))?;
        names.scan_file(&data, |number, hits| {
            for class in hits.into_iter().filter(|class| class.starts_with("name:")) {
                println!("FAIL {class} tree {}:{number}", printable(&text(file.as_encoded_bytes())));
                any = true;
            }
        });
    }
    Ok(any)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn names() -> Names {
        let map = b"zorb-player\ta player\t\nkit_\ta kit\tstamp\nzorb-player_view\tzorb-player_view\t\nzed\tan editor\t\nzed-x\tzed-x\t\n";
        Names::new(&Sources {
            tokens: Some(b"secret plan\nkip\n".to_vec()),
            map: Some(map.to_vec()),
            home: "/home/owner",
            host: "fixturebox",
            git_name: "Some Body",
            git_mail: "some@body.test",
            public: ["pubname", "publogin"],
        })
        .expect("names")
    }

    fn found(line: &str) -> String {
        names().hits(line.as_bytes()).join(" ")
    }

    #[test]
    fn a_word_is_a_hit_where_it_stands_as_one() {
        for (line, classes) in [
            ("the SECRET Plan", "token:1"),
            ("a kipper, skip", ""),
            ("a kip.", "token:2"),
            ("kitbag_kip", ""),
            ("on fixturebox2", "host"),
            ("xfixturebox", ""),
            ("by some body", "git-name"),
            ("kit_ 1.2", "name:2"),
            ("kit_ v2", "name:2"),
            ("kit_ too", ""),
            ("zorb-players", "name:1"),
            ("zorb-player_view", ""),
            ("zorb-player_view_test", ""),
            ("xzorb-player_view", ""),
            ("zorb-player_view and zorb-player", "name:1"),
            ("zed-x", ""),
            ("zed-xy", "name:4"),
        ] {
            assert_eq!(found(line), classes, "{line}");
        }
    }

    #[test]
    fn addresses_and_paths() {
        for (line, classes) in [
            ("a@b.test", "mail"),
            ("a@example.com x@users.noreply.github.com git@host.org", ""),
            ("a@example.com then b@c.org", "mail"),
            ("dark@2x.png icon@1.5x.webp img/a@3x.json", ""),
            ("a@2x.org", "mail"),
            ("a@b2x.png", "mail"),
            (r#"s = "x\n@app.route""#, ""),
            (r#"t = "a\nreal@host.zz""#, "mail"),
            ("some@body.test", "git-email"),
            ("/home/other/x", "path"),
            ("/home/user/x /home/owner/y", "home"),
            ("in ~/Music", "home-path"),
            ("${HOME}/x", "home-path"),
            ("192.168.1.10", "ip"),
            ("1.192.168.1.10, 8.8.8.8, 172.15.0.1", ""),
            ("172.16.0.1", "ip"),
            ("aa:bb:cc:dd:ee:ff", "mac"),
            ("aa:bb:cc:dd:ee:ff:00", ""),
        ] {
            assert_eq!(found(line), classes, "{line}");
        }
    }

    #[test]
    fn a_scan_gives_each_line_once_with_its_number() {
        let mut seen = Vec::new();
        names().scan(b"one\n\nkip and kip\nx\nsecret plan, /home/other/x\nlast kip", |n, hits| seen.push((n, hits.join(" "))));
        assert_eq!(seen, [(3, "token:2".into()), (5, "token:1 path".into()), (6, "token:2".into())]);
    }

    #[test]
    fn a_file_with_a_zero_byte_is_read_too() {
        let wide = |line: &str, unit: fn(u16) -> [u8; 2]| line.encode_utf16().flat_map(unit).collect::<Vec<u8>>();
        // Bytes that are no text, as a picture's are.
        let noise: Vec<u8> = (0..4000u32)
            .map(|n| (n.wrapping_mul(2_654_435_761) >> 13) as u8)
            .map(|b| if b.is_ascii_graphic() || b == b' ' { b & 0x1F } else { b })
            .chain([0, 1])
            .collect();
        let around = |inside: &[u8]| [&noise, inside, &noise].concat();
        let line = "one\nthe secret plan of a@b.test\n";
        for (what, data, seen) in [
            (
                "one zero byte in a text",
                [line.as_bytes(), b"and more of it, long enough to be a text\0"].concat(),
                "2 token:1 mail",
            ),
            ("UTF-16 with a mark", [b"\xFF\xFE".to_vec(), wide(line, u16::to_le_bytes)].concat(), "2 token:1 mail"),
            ("  the other way round", [b"\xFE\xFF".to_vec(), wide(line, u16::to_be_bytes)].concat(), "2 token:1 mail"),
            ("  without a mark", wide(line, u16::to_le_bytes), "2 token:1 mail"),
            ("  and that the other way round", wide(line, u16::to_be_bytes), "2 token:1 mail"),
            ("  the mark of one before a plain text", [b"\xFF\xFE", line.as_bytes(), b"\0"].concat(), "2 token:1 mail"),
            ("no text: a word, not an address", around(line.as_bytes()), "1 token:1"),
            ("  UTF-16 in it", around(&wide("the secret plan", u16::to_le_bytes)), "1 token:1"),
            ("  from an odd byte", around(&[b"\x90".to_vec(), wide("the secret plan", u16::to_be_bytes)].concat()), "1 token:1"),
            ("  another user's home", around(b"/home/other/x"), "1 path"),
            ("  a short word by itself", around(b" kip "), ""),
            ("  a short word in a sentence", around(b"it was made by kip in one go"), "1 token:2"),
            ("no text, and nothing in it", around(b"plain"), ""),
        ] {
            let mut found = Vec::new();
            names().scan_file(&data, |_, hits| found.push(format!("1 {}", hits.join(" "))));
            let pattern = compile("secret plan").expect("a pattern");
            assert_eq!(super::holds(&pattern, &data), data.len() < 100 || seen.contains("token:1"), "holds: {what}");
            let at = |number: &str| seen.replacen(number, "1", 1);
            assert_eq!(found.join(", "), if seen.starts_with('2') { at("2") } else { seen.to_string() }, "{what}");
        }
        let mut place = Vec::new();
        names().scan_file(&[b"\xFF\xFE".to_vec(), wide(line, u16::to_le_bytes)].concat(), |number, _| place.push(number));
        assert_eq!(place, [2]);
    }

    #[test]
    fn the_public_name_on_a_list_is_a_fault_of_the_list() {
        let from = |tokens: &[u8]| {
            Names::new(&Sources { tokens: Some(tokens.to_vec()), public: ["pubname", "publogin"], ..Sources::default() })
        };
        assert!(from(b"PubLogin\r\n").expect("names").public_listed);
        assert!(!from(b"pubname2\n\n").expect("names").public_listed);
    }

    #[test]
    fn a_global_name_that_is_public_is_no_private_word() {
        let from =
            |public| Names::new(&Sources { git_name: "Pub Name", public: [public, ""], ..Sources::default() }).expect("names");
        assert!(from("pub name").hits(b"by Pub Name").is_empty() && !from("pub name").public_listed);
        assert_eq!(from("other").hits(b"by Pub Name"), ["git-name"]);
    }

    #[test]
    fn a_printed_line_is_checked_inside_longer_words_too() {
        assert!(names().holds_listed(b"FAIL licence x:bekipped"));
        assert!(!names().holds_listed(b"FAIL licence x:kit_ 1.2"));
    }
}
