// SPDX-License-Identifier: GPL-3.0-or-later
//! The README's "Why not" sections. A missing section fails, and so does "No prior art found" without the
//! searches' date; a number without version and date, a claim without its evidence, or a listed word warns.
use crate::git::{Fail, lines};
use crate::{Run, re};

/// The section being read.
#[derive(Default)]
struct Section {
    level: usize,
    /// The last table row and its line, until the next line says that it is no header.
    row: Option<(Vec<u8>, usize)>,
    unproven: Vec<usize>,
    no_prior_art: Option<usize>,
    dated: bool,
}

type Lines = Vec<(&'static str, String)>;

/// An id (`D-912`, `bench:C-7`) or a link.
fn evidence(line: &[u8]) -> bool {
    re!(r"(?:^|[^A-Za-z0-9])(?:[a-z0-9_]+:)?[A-Z]-[0-9]+|https?://|\]\(").is_match(line)
}

impl Section {
    fn end_row(&mut self, out: &mut Lines) {
        let Some((row, number)) = self.row.take() else { return };
        // A cited id and a link are evidence, not measured numbers.
        let bare = re!(r"\]\([^)]*\)|https?://[^ |)]*|(?:[a-z0-9_]+:)?[A-Z]-[0-9]+").replace_all(&row, b"".as_slice());
        let version =
            re!(r"(?:^|[^0-9A-Za-z.])v?[0-9]+\.[0-9]+").is_match(&bare) && re!(r"[0-9]{4}-[0-9]{2}-[0-9]{2}").is_match(&bare);
        if re!(r"[0-9]").is_match(&bare) && !version {
            out.push(("WARN", format!("README.md:{number}: a number without the other tool's version and the date")));
        }
        if !evidence(&row) {
            self.unproven.push(number);
        }
    }

    fn end(mut self, out: &mut Lines) {
        self.end_row(out);
        match self.no_prior_art {
            Some(number) if !self.dated => {
                out.push(("FAIL", format!("README.md:{number}: \"No prior art found\" without the searches and their date")))
            }
            Some(_) => {}
            None => out.extend(
                self.unproven.iter().map(|n| ("WARN", format!("README.md:{n}: a claim without a B-n, D-nnn, trust row or link"))),
            ),
        }
    }
}

fn read(readme: &[u8]) -> Lines {
    let (mut out, mut section, mut found, mut fence): (Lines, Option<Section>, bool, bool) = (Vec::new(), None, false, false);
    for (index, line) in lines(readme).enumerate() {
        let number = index + 1;
        if re!(r"^ *(?:```|~~~)").is_match(line) {
            fence = !fence;
            continue;
        }
        if fence {
            continue;
        }
        let low = line.to_ascii_lowercase();
        if let Some(heading) = re!(r"^#+ ").find(line) {
            let level = heading.len() - 1;
            if section.as_ref().is_some_and(|s| level <= s.level) {
                section.take().into_iter().for_each(|s| s.end(&mut out));
            }
            if section.is_none() && re!(r"^#+ +why not(?:[^a-z]|$)").is_match(&low) {
                section = Some(Section { level, ..Section::default() });
                found = true;
            }
            continue;
        }
        let Some(section) = section.as_mut() else { continue };
        if re!(r"^ *\|[ :|-]*$").is_match(line) {
            // The line under a table's header.
            section.row = None;
        } else {
            section.end_row(&mut out);
            if re!(r"^ *\|").is_match(line) {
                section.row = Some((line.to_vec(), number));
            } else if re!(r"^ *(?:[-*+]|[0-9]+\.) ").is_match(line) && !evidence(line) {
                section.unproven.push(number);
            }
        }
        if re!(r"no prior art found").is_match(&low) {
            section.no_prior_art = Some(number);
        }
        section.dated |= re!(r"[0-9]{4}-[0-9]{2}-[0-9]{2}").is_match(line);
        let listed = re!(
            r"^(?:bloated|clunky|slow|slower|heavy|heavier|lighter|lightweight|faster|safer|better|worse|modern|outdated|sluggish)$"
        );
        if low.split(|b| !b.is_ascii_lowercase()).any(|word| listed.is_match(word)) {
            out.push(("WARN", format!("README.md:{number}: a word from the comparison list")));
        }
    }
    section.into_iter().for_each(|s| s.end(&mut out));
    if !found {
        out.push(("FAIL", "README.md has no \"Why not\" section".to_string()));
    }
    out
}

pub fn check(run: &mut Run) -> Result<(), Fail> {
    let before = run.out.fails;
    let found = match run.file("README.md")? {
        Some(readme) => read(&readme),
        None => {
            run.out.say("FAIL", "comparison", "README.md missing at HEAD");
            Vec::new()
        }
    };
    for (level, what) in &found {
        run.out.say(level, "comparison", what);
    }
    let warns = found.iter().filter(|(level, _)| *level == "WARN").count();
    run.out.line(&format!("comparison: {} FAIL, {warns} WARN", run.out.fails - before));
    Ok(())
}
