// SPDX-License-Identifier: GPL-3.0-or-later
//! The `person` rows of the drop list: somebody else's commits under another name and address.
use super::tree::address;
use super::{Id, Raw, Stop};
use crate::git::{Fail, Git, lines};
use crate::names::{compile, is_word, literal};
use crate::re;
use regex::bytes::Regex;
use std::collections::{BTreeSet, HashSet};

/// One row. Its messages name its line, never what it says.
pub struct Person {
    /// The address they signed with, in small letters.
    pub was: Vec<u8>,
    pub name: Vec<u8>,
    pub mail: Vec<u8>,
    pub row: usize,
}

/// A row's fields; `None` for what no author line can hold.
pub fn read(was: &[u8], name: &[u8], mail: &[u8], row: usize) -> Option<Person> {
    let holds = |text: &[u8]| !text.is_empty() && !text.iter().any(|b| *b < b' ' || matches!(*b, b'<' | b'>' | 0x7F));
    let one_word = |text: &[u8]| holds(text) && !text.contains(&b' ');
    let fits = one_word(was) && one_word(mail) && holds(name) && name.trim_ascii() == name;
    fits.then(|| Person { was: was.to_ascii_lowercase(), name: name.to_vec(), mail: mail.to_vec(), row })
}

/// Refuses a row that gives the owner's commits away or takes them for somebody, and one whose new identity is not safe to
/// show. `relabelled` says whether the label map replaces a text.
pub fn check(
    people: &[Person],
    owner: impl Fn(&[u8]) -> bool,
    owner_name: &str,
    relabelled: impl Fn(&[u8]) -> bool,
) -> Result<(), Fail> {
    let mut seen = HashSet::new();
    let nobodys = re!(r"^[a-z0-9._-]+@[a-z0-9.-]+\.invalid$|^[0-9]+\+[a-z0-9-]+@users\.noreply\.github\.com$");
    for one in people {
        let mail = one.mail.to_ascii_lowercase();
        let why = if owner(&one.was) {
            "the address is one of the owner's"
        } else if !seen.insert(&one.was) {
            "the address stands in an earlier row"
        } else if owner(&mail) || one.name.eq_ignore_ascii_case(owner_name.as_bytes()) {
            "the new name or address is the owner's"
        } else if !nobodys.is_match(&mail) {
            "the new address could be somebody's: it has to end in .invalid, or be a GitHub noreply address with its number"
        } else if relabelled(&one.name) || relabelled(&one.mail) {
            "the label map replaces the new name or address"
        } else {
            continue;
        };
        return Err(Stop::refused(format!("drop list line {} (person): {why}", one.row)));
    }
    Ok(())
}

/// The name in an author, committer or tagger.
fn name(person: &[u8]) -> &[u8] {
    person.split(|b| *b == b'<').next().unwrap_or_default().trim_ascii()
}

/// Whether an old name can be looked for in this commit or tag. Its bytes are UTF-8 without a zero, and where its header names
/// another encoding they are ASCII and mean the same in that one: ISO-2022, HZ and UTF-7 write any name in ASCII bytes.
fn is_readable(data: &[u8]) -> bool {
    let utf8 = re!(r"(?i)^utf-?8$");
    let like_ascii = re!(r"(?i)^(?:us-ascii|latin1|iso-8859-[0-9]{1,2}|windows-125[0-9])$");
    let fits = |name: &[u8]| utf8.is_match(name) || data.is_ascii() && like_ascii.is_match(name);
    std::str::from_utf8(data).is_ok() && !data.contains(&0) && Raw::new(data).all("encoding").all(fits)
}

/// What may not be left of these people in the new history: their addresses, and each name they signed with, unless it
/// stands in their new one. A commit or tag in which that cannot be looked for is refused.
pub fn old_words(source: &Git, order: &[Id], people: &[Person]) -> Result<BTreeSet<Vec<u8>>, Fail> {
    let mut words: BTreeSet<Vec<u8>> = people.iter().map(|p| p.was.clone()).collect();
    if people.is_empty() {
        return Ok(words);
    }
    let mut add = |signed: &[u8]| -> Result<(), Fail> {
        let was = address(signed);
        let Some(one) = people.iter().find(|p| p.was == was) else { return Ok(()) };
        let name = name(signed);
        if !name.is_empty() && !words.contains(name) && !finds(&one.name, name)? {
            words.insert(name.to_vec());
        }
        Ok(())
    };
    let refs = source.read(&["for-each-ref", "--format=%(objecttype) %(objectname)"])?;
    let tags = lines(&refs).filter_map(|line| line.strip_prefix(b"tag ")).map(<[u8]>::to_vec).collect::<Vec<_>>();
    for (what, ids) in [("commit", order), ("tag", tags.as_slice())] {
        source.each(&ids.iter().map(Vec::as_slice).collect::<Vec<_>>(), |index, object| {
            if !is_readable(&object.data) {
                let id = ids.get(index).map(|id| String::from_utf8_lossy(id).into_owned()).unwrap_or_default();
                let why = "is not written in UTF-8, where the old name of a person row cannot be looked for: not supported";
                return Err(Stop::refused(format!("{what} {id} {why}")));
            }
            let raw = Raw::new(&object.data);
            ["author", "committer", "tagger"].into_iter().filter_map(|key| raw.one(key)).try_for_each(&mut add)
        })?;
    }
    Ok(words)
}

/// `word` stands in `text`, not inside a longer word.
fn finds(text: &[u8], word: &[u8]) -> Result<bool, Fail> {
    Ok(pattern(&BTreeSet::from([word.to_vec()]))?.is_some_and(|p| p.is_match(text)))
}

/// The same word in the bytes of Latin-1, when they are others and it can be written so.
fn latin1(word: &[u8]) -> Option<Vec<u8>> {
    let word = std::str::from_utf8(word).ok().filter(|word| !word.is_ascii())?;
    word.chars().map(|c| u8::try_from(u32::from(c)).ok()).collect()
}

/// Finds any of the words: an address in any case, a name as it was written, since many a name is a word too. A name of two
/// words is found where a text was wrapped between them, and one that is not ASCII in a file in Latin-1 as well.
pub fn pattern(words: &BTreeSet<Vec<u8>>) -> Result<Option<Regex>, Fail> {
    if words.is_empty() {
        return Ok(None);
    }
    let old: Vec<Vec<u8>> = words.iter().filter_map(|word| latin1(word)).collect();
    let one = |word: &Vec<u8>| {
        let before = if is_word(word.first()) { "(?:^|[^A-Za-z0-9_])" } else { "" };
        let after = if is_word(word.last()) { "(?:$|[^A-Za-z0-9_])" } else { "" };
        let any_case = if word.contains(&b'@') { "(?i)" } else { "" };
        let word = word.split(|b| *b == b' ').map(literal).collect::<Vec<_>>().join(r"[\t\n\r ]+");
        format!("(?:{any_case}{before}{word}{after})")
    };
    Ok(Some(compile(&format!("(?:{})", words.iter().chain(&old).map(one).collect::<Vec<_>>().join("|")))?))
}

#[cfg(test)]
mod tests {
    use super::{Person, check, is_readable, latin1, name, pattern, read};
    use std::collections::BTreeSet;

    fn row(was: &str, name: &str, mail: &str) -> Person {
        read(was.as_bytes(), name.as_bytes(), mail.as_bytes(), 3).expect("a row")
    }

    #[test]
    fn a_row_holds_what_an_author_line_can() {
        assert!(read(b"", b"a guest", b"guest@app.invalid", 1).is_none());
        assert!(read(b"Ada <ada@example.org>", b"a guest", b"guest@app.invalid", 1).is_none());
        assert!(read(b"ada@example.org", b" a guest", b"guest@app.invalid", 1).is_none());
        assert!(read(b"ada@example.org", b"a <guest>", b"guest@app.invalid", 1).is_none());
        assert_eq!(row("Ada@Example.org", "a guest", "guest@app.invalid").was, b"ada@example.org");
    }

    #[test]
    fn a_new_identity_is_nobody_elses() {
        let says = |people: &[Person]| {
            let owner = |mail: &[u8]| mail == b"owner@example.com" || mail == b"7+owner@users.noreply.github.com";
            check(people, owner, "Owner", |text| text.windows(7).any(|w| w == b"zorblax")).err().map(|e| e.to_string())
        };
        assert_eq!(says(&[row("ada@example.org", "a guest", "guest@app.invalid")]), None);
        assert_eq!(says(&[row("ada@example.org", "Ada", "12+ada@users.noreply.github.com")]), None);
        for (was, name, mail, why) in [
            ("OWNER@example.com", "a guest", "guest@app.invalid", "one of the owner's"),
            ("ada@example.org", "owner", "guest@app.invalid", "is the owner's"),
            ("ada@example.org", "a guest", "7+Owner@users.noreply.github.com", "is the owner's"),
            ("ada@example.org", "a guest", "guest@example.com", "could be somebody's"),
            ("ada@example.org", "a guest", "ada@users.noreply.github.com", "could be somebody's"),
            ("ada@example.org", "zorblax guest", "guest@app.invalid", "the label map"),
            ("ada@example.org", "a guest", "guest@zorblax.invalid", "the label map"),
        ] {
            let said = says(&[row(was, name, mail)]).unwrap_or_default();
            assert!(said.starts_with("drop list line 3 (person): ") && said.contains(why), "{was} {name} {mail}: {said}");
        }
        let twice = [row("ada@example.org", "a", "a@b.invalid"), row("Ada@example.org", "b", "a@b.invalid")];
        assert!(says(&twice).is_some_and(|said| said.contains("an earlier row")));
    }

    #[test]
    fn a_commit_is_read_when_its_bytes_say_what_they_say() {
        let made = |header: &str, body: &[u8]| [b"tree 1\nauthor A <a@b> 1 +0000\n", header.as_bytes(), b"\n", body].concat();
        for (header, body, reads) in [
            ("", b"fine".as_slice(), true),
            ("", "caf\u{e9}".as_bytes(), true),
            ("", b"caf\xE9", false),
            ("", b"b\0y\0 \0M\0a\0x\0", false),
            ("encoding UTF-8\n", "caf\u{e9}".as_bytes(), true),
            ("encoding ISO-8859-15\n", b"fine", true),
            ("encoding ISO-8859-1\n", "caf\u{e9}".as_bytes(), false),
            ("encoding windows-1250\n", b"fine", true),
            ("encoding latin1\n", b"fine", true),
            ("encoding US-ASCII\n", b"fine", true),
            ("encoding ISO-2022-JP\n", b"\x1B$B%^\x1B(B", false),
            ("encoding UTF-7\n", b"J+APY-rg", false),
            ("encoding HZ-GB-2312\n", b"~{VPND~}", false),
            ("encoding UTF-8\nencoding UTF-7\n", b"J+APY-rg", false),
            // The word in a message, or in the lines of a signature, is no header.
            ("", b"encoding UTF-7\n", true),
        ] {
            assert_eq!(is_readable(&made(header, body)), reads, "{header:?} {body:?}");
        }
    }

    #[test]
    fn a_name_in_latin1_is_found_and_no_other_word() {
        assert_eq!(latin1("J\u{f6}rg".as_bytes()).as_deref(), Some(b"J\xF6rg".as_slice()));
        assert_eq!(latin1(b"Max"), None);
        assert_eq!(latin1("\u{17d}ofie".as_bytes()), None);
        let find = pattern(&BTreeSet::from(["J\u{f6}rg \u{d6}".as_bytes().to_vec()])).expect("a pattern").expect("words");
        assert!(find.is_match(b"by J\xF6rg\n\xD6."));
        assert!(!find.is_match(b"by J\xF6rn \xD6."));
    }

    #[test]
    fn a_name_is_found_as_it_was_written_and_an_address_in_any_case() {
        let words = BTreeSet::from([
            b"Max".to_vec(),
            b"Ada L".to_vec(),
            "J\u{f6}rg \u{d6}".as_bytes().to_vec(),
            b"max@example.org".to_vec(),
        ]);
        let find = pattern(&words).expect("a pattern").expect("words");
        for (text, found) in [
            ("by Max.", true),
            ("Max", true),
            ("one\nMax\n", true),
            ("Maximum, max, xMax", false),
            ("<MAX@Example.org>", true),
            ("climax@example.org", false),
            ("with J\u{f6}rg \u{d6}!", true),
            ("with J\u{f6}rg\n\u{d6}!", true),
            ("by Ada \r\n  L.", true),
            ("by AdaL, Ada, L", false),
        ] {
            assert_eq!(find.is_match(text.as_bytes()), found, "{text}");
        }
        assert!(pattern(&BTreeSet::new()).expect("none").is_none());
        assert_eq!(name(b"Ada L <ada@example.org> 1 +0000"), b"Ada L");
    }
}
