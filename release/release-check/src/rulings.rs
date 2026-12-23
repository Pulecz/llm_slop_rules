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
//! read-through <commit> <date>   the owner ruled the session's candidate list up to <commit>; the newest row counts;
//!              it covers HEAD when every later commit touches only .release-check or .auditer-stamp, else the gate
//!              names the range whose added lines need the next candidate pass
//! ```
use crate::git::{lines, text};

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

#[cfg(test)]
mod tests {
    use super::Rulings;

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
