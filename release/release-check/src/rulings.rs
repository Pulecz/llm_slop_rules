// SPDX-License-Identifier: GPL-3.0-or-later
//! `.release-check`, the owner's rulings: tab-separated rows, `#` comments.
//!
//! ```text
//! accept <class> <path> <count> <reason>   a fixture's planted hits, or an upstream author's address in a licence
//!              notice the licence requires to keep, ruled once: the hits of that class in that file (tree and every
//!              history version) are accepted at exactly <count>, taken again after each edit of the file; for the
//!              class `wording`, the claims in that file at HEAD; for `licence` and `vendored`, <path> as the finding
//!              prints it, at HEAD
//! errata <model> <reason>   the trailers name a model that wrote nothing here
//! aur none <reason>   the project has no AUR package
//! contributor <commit> <reason>   the author and the committer of that commit are outside contributors the owner has
//!              looked at: a merge may bring their commits in, at an offset of their own, and their address may stand in
//!              commits and in `...-by:` lines. The row names a commit, so that it spells no address itself
//! read-through <commit> <date>   the owner ruled the session's candidate list up to <commit>; the newest row counts;
//!              it covers HEAD when every later commit touches only .release-check or .auditer-stamp, else the gate
//!              names the range whose added lines need the next candidate pass
//! ```
use crate::git::{lines, text};
use crate::re;
use std::collections::HashSet;

pub struct Accept {
    pub class: String,
    pub path: Vec<u8>,
    pub count: usize,
}

#[derive(Default)]
pub struct Rulings {
    pub accept: Vec<Accept>,
    pub errata: Vec<String>,
    pub no_package: bool,
    pub read_through: Option<String>,
    /// The commits of the `contributor` rows.
    pub contributors: Vec<String>,
    /// The numbers of the lines that are none of these rows.
    pub unknown: Vec<usize>,
}

impl Rulings {
    pub fn read(file: &[u8]) -> Rulings {
        let mut rulings = Rulings::default();
        for (index, line) in lines(file).enumerate().filter(|(_, l)| !l.is_empty() && !l.starts_with(b"#")) {
            let fields: Vec<&[u8]> = line.split(|b| *b == b'\t').collect();
            match fields[..] {
                [b"accept", class, path, count, reason]
                    if !reason.is_empty() && !count.is_empty() && count.iter().all(u8::is_ascii_digit) =>
                {
                    match text(count).parse() {
                        Ok(count) => rulings.accept.push(Accept { class: text(class), path: path.to_vec(), count }),
                        Err(_) => rulings.unknown.push(index + 1),
                    }
                }
                [b"errata", model, reason] if !model.is_empty() && !reason.is_empty() => rulings.errata.push(text(model)),
                [b"aur", b"none", reason] if !reason.is_empty() => rulings.no_package = true,
                [b"read-through", commit, _] => rulings.read_through = Some(text(commit)),
                // A name of a branch would let in whoever is there next.
                [b"contributor", commit, reason] if !reason.is_empty() && re!(r"^[0-9a-f]{7,64}$").is_match(commit) => {
                    rulings.contributors.push(text(commit));
                }
                _ => rulings.unknown.push(index + 1),
            }
        }
        rulings
    }

    /// The accept rows of a class, the last one for each path.
    pub fn last_of(&self, class: &str) -> Vec<&Accept> {
        let rows: Vec<&Accept> = self.accept.iter().filter(|row| row.class == class).collect();
        let later = |index: usize, path: &[u8]| rows.iter().skip(index + 1).any(|row| row.path == path);
        rows.iter().enumerate().filter(|(index, row)| !later(*index, &row.path)).map(|(_, row)| *row).collect()
    }
}

/// The addresses the `contributor` rows let in, in small letters.
#[derive(Default)]
pub struct Contributors {
    pub addresses: HashSet<Vec<u8>>,
    /// The rows that name no commit here.
    pub unknown: Vec<String>,
}

impl Contributors {
    pub fn has(&self, address: &[u8]) -> bool {
        self.addresses.contains(&address.to_ascii_lowercase())
    }

    /// A name with its address in `<>`, without the address where it is one of these.
    pub fn without(&self, person: &[u8]) -> Vec<u8> {
        re!(r"<([^<>\n]*)>")
            .replace_all(
                person,
                |found: &regex::bytes::Captures| if self.has(&found[1]) { Vec::new() } else { found[0].to_vec() },
            )
            .into_owned()
    }

    /// A commit's message, the same done to its `Signed-off-by:` lines and the like. The lines keep their numbers.
    pub fn without_in(&self, message: &[u8]) -> Vec<u8> {
        re!(r"(?im)^[a-z-]+-by:[^\n]*$").replace_all(message, |line: &regex::bytes::Captures| self.without(&line[0])).into_owned()
    }
}

#[cfg(test)]
mod tests {
    use super::{Contributors, Rulings};

    #[test]
    fn a_contributor_is_named_by_a_commit() {
        let rows = b"contributor\t0123abc\ta fix\ncontributor\tmain\ta fix\ncontributor\t0123abc\t\ncontributor\t0123ab\ta fix\n";
        let read = Rulings::read(rows);
        assert_eq!((read.contributors, read.unknown), (vec!["0123abc".to_string()], vec![2, 3, 4]));
    }

    #[test]
    fn an_address_goes_where_a_person_signs() {
        let known = Contributors { addresses: [b"ada@people.test".to_vec()].into(), unknown: Vec::new() };
        assert_eq!(known.without(b"Ada <Ada@People.test>"), b"Ada ");
        assert_eq!(known.without(b"Bob <bob@people.test>"), b"Bob <bob@people.test>");
        let message = b"see <ada@people.test>\n\nSigned-off-by: Ada <ada@people.test>\nReviewed-by: Bob <bob@people.test>\n";
        let left = b"see <ada@people.test>\n\nSigned-off-by: Ada \nReviewed-by: Bob <bob@people.test>\n";
        assert_eq!(known.without_in(message), left);
    }

    #[test]
    fn rows_and_what_is_none() {
        let read = Rulings::read(b"# a comment\n\naccept\tmail\ta.md\t2\twhy\naccept\tmail\ta.md\tx\twhy\naccept\tmail\ta.md\t2\t\naur\tnone\tno package\nread-through\tabc\t2026-01-01\nread-through\tdef\t2026-01-02\nerrata\tA Model\twrong\nnonsense\n");
        assert_eq!(read.unknown, [4, 5, 10]);
        assert_eq!((read.accept.len(), read.no_package, read.read_through.as_deref()), (1, true, Some("def")));
        assert_eq!(read.errata, ["A Model"]);
    }

    #[test]
    fn the_last_row_of_a_path_rules_it() {
        let read = Rulings::read(
            b"accept\twording\ta\t1\tw\naccept\twording\tb\t2\tw\naccept\twording\ta\t3\tw\naccept\tmail\ta\t9\tw\n",
        );
        assert_eq!(read.last_of("wording").iter().map(|r| r.count).collect::<Vec<_>>(), [2, 3]);
    }
}
