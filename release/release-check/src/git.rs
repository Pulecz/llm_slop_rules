// SPDX-License-Identifier: GPL-3.0-or-later
//! git, called as a program: its answers as bytes, and its objects through one `cat-file --batch`.
use std::io::{BufRead, BufReader, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};

/// A check that could not run ends the program: the text says which one.
pub type Fail = Box<dyn std::error::Error>;

#[derive(Clone, Default)]
pub struct Git {
    pub dir: PathBuf,
    /// The index a hook hands over for the commit being made, where the question is about that index.
    pub index: Option<PathBuf>,
}

pub struct Object {
    pub kind: Vec<u8>,
    pub data: Vec<u8>,
}

/// The repo's own settings start nothing (a signature check, a file watcher, a hook) and change no answer.
const SETTINGS: [&str; 7] = [
    "core.abbrev=12",
    "core.quotePath=false",
    "core.fsmonitor=false",
    "core.hooksPath=/dev/null",
    "log.showSignature=false",
    "log.showRoot=true",
    "i18n.logOutputEncoding=UTF-8",
];

/// What a hook inherits and `-C` does not undo: with GIT_DIR set, a call for one repo answers from another, or writes there.
/// All of `git rev-parse --local-env-vars` but the settings of the caller (GIT_CONFIG_*), and the two set below.
const INHERITED: [&str; 12] = [
    "GIT_DIR",
    "GIT_WORK_TREE",
    "GIT_IMPLICIT_WORK_TREE",
    "GIT_COMMON_DIR",
    "GIT_INDEX_FILE",
    "GIT_OBJECT_DIRECTORY",
    "GIT_ALTERNATE_OBJECT_DIRECTORIES",
    "GIT_PREFIX",
    "GIT_SHALLOW_FILE",
    "GIT_REPLACE_REF_BASE",
    "GIT_NAMESPACE",
    "GIT_CONFIG",
];

/// A program that may ask git itself, about the folder it is given and not the one a hook stands in.
pub fn on_its_own(command: &mut Command) -> &mut Command {
    INHERITED.iter().fold(command, |command, name| command.env_remove(name))
}

/// The most that is taken of one answer: a few small trees that hold each other ten times over list more files than any
/// memory has room for.
const ANSWER: u64 = 1 << 30;

impl Git {
    pub fn at(dir: impl Into<PathBuf>) -> Git {
        Git { dir: dir.into(), index: None }
    }

    pub fn command(&self, args: &[&str]) -> Command {
        let mut command = Command::new("git");
        command.arg("-C").arg(&self.dir);
        for setting in SETTINGS {
            command.args(["-c", setting]);
        }
        on_its_own(&mut command);
        if let Some(index) = &self.index {
            command.env("GIT_INDEX_FILE", index);
        }
        command.args(args).env("LC_ALL", "C").stdin(Stdio::null()).stderr(Stdio::null());
        // The objects as they are pushed: no replacement and no graft in front of them, and none fetched. A graft file
        // that cannot be there is silent; an empty one makes git print advice.
        command.env("GIT_NO_REPLACE_OBJECTS", "1").env("GIT_GRAFT_FILE", "/dev/null/none").env("GIT_NO_LAZY_FETCH", "1");
        command
    }

    /// The output of a call that has to work.
    pub fn read(&self, args: &[&str]) -> Result<Vec<u8>, Fail> {
        self.ask(args)?.ok_or_else(|| format!("git {} failed in {}", args.join(" "), self.dir.display()).into())
    }

    /// The output, or None when git says no.
    pub fn ask(&self, args: &[&str]) -> Result<Option<Vec<u8>>, Fail> {
        self.up_to(ANSWER, args)
    }

    /// `ask`, refused past `most` bytes.
    pub fn up_to(&self, most: u64, args: &[&str]) -> Result<Option<Vec<u8>>, Fail> {
        let mut child = self.command(args).stdout(Stdio::piped()).spawn().map_err(|e| format!("git cannot be started: {e}"))?;
        let mut out = Vec::new();
        child.stdout.take().ok_or("no pipe from git")?.take(most + 1).read_to_end(&mut out)?;
        if u64::try_from(out.len())? > most {
            // Our own child, by its handle; it only reads.
            child.kill().ok();
            child.wait()?;
            return Err(format!("git {} answers with over {} MB: refused", args.first().unwrap_or(&""), most >> 20).into());
        }
        Ok(child.wait()?.success().then_some(out))
    }

    /// The first line of the output, or None when git says no or nothing.
    pub fn line(&self, args: &[&str]) -> Result<Option<String>, Fail> {
        let first = self.ask(args)?.and_then(|out| lines(&out).next().map(text));
        Ok(first.filter(|line| !line.is_empty()))
    }

    /// The commit that a record names by its id, whole or short; None when no commit fits, or more than one. Asked is the
    /// store of objects and never a name: git takes hex digits for a tag or a branch before it takes them for a commit, and
    /// whoever may make a tag can make a commit that begins like a short record too.
    pub fn commit(&self, id: &str) -> Result<Option<String>, Fail> {
        let mut commits = Vec::new();
        for object in lines(&self.read(&["rev-parse", &format!("--disambiguate={id}")])?).map(text) {
            if self.line(&["cat-file", "-t", &object])?.as_deref() == Some("commit") {
                commits.push(object);
            }
        }
        Ok(commits.pop().filter(|_| commits.is_empty()))
    }

    /// Every object of `names` in turn. Nothing is kept: a history is larger than the memory.
    pub fn each(&self, names: &[&[u8]], mut take: impl FnMut(usize, Object) -> Result<(), Fail>) -> Result<(), Fail> {
        let mut child =
            self.command(&["cat-file", "--batch", "--buffer"]).stdin(Stdio::piped()).stdout(Stdio::piped()).spawn()?;
        let (input, output) = (child.stdin.take().ok_or("no pipe to git")?, child.stdout.take().ok_or("no pipe from git")?);
        let mut output = BufReader::with_capacity(1 << 18, output);
        let result = std::thread::scope(|scope| {
            let writer = scope.spawn(move || {
                let mut input = std::io::BufWriter::new(input);
                for name in names {
                    input.write_all(name)?;
                    input.write_all(b"\n")?;
                }
                input.flush()
            });
            let mut result = Ok(());
            for (index, name) in names.iter().enumerate() {
                result = object(&mut output)
                    .and_then(|found| found.ok_or_else(|| format!("git has no object {}", text(name)).into()))
                    .and_then(|found| take(index, found));
                if result.is_err() {
                    break;
                }
            }
            // A reader that stopped early closes the pipe, so the writer ends too.
            drop(output);
            let wrote = writer.join().map_err(|_| Fail::from("the thread that asks git ended early"))?;
            result.and(wrote.map_err(Fail::from))
        });
        let status = child.wait()?;
        result?;
        if status.success() { Ok(()) } else { Err(format!("git cat-file ended with {status}").into()) }
    }
}

/// One answer of `cat-file --batch`; None for a name git does not know. An object is read whole, so one past the limit of
/// an answer is refused before there is room made for it.
fn object(from: &mut impl BufRead) -> Result<Option<Object>, Fail> {
    let mut head = Vec::new();
    from.read_until(b'\n', &mut head)?;
    let mut fields = head.trim_ascii_end().rsplitn(3, |b| *b == b' ');
    let (size, kind) = (fields.next().unwrap_or_default(), fields.next().unwrap_or_default());
    if size == b"missing" {
        return Ok(None);
    }
    let size: usize = text(size).parse().map_err(|_| format!("git cat-file answered `{}`", text(&head)))?;
    if u64::try_from(size)? > ANSWER {
        return Err(format!("git holds an object of over {} MB: refused", ANSWER >> 20).into());
    }
    let mut data = vec![0; size + 1];
    from.read_exact(&mut data)?;
    data.truncate(size);
    Ok(Some(Object { kind: kind.to_vec(), data }))
}

/// Single objects, asked one at a time.
pub struct Batch {
    child: Child,
    input: ChildStdin,
    output: BufReader<ChildStdout>,
}

impl Batch {
    pub fn start(git: &Git) -> Result<Batch, Fail> {
        let mut child = git.command(&["cat-file", "--batch"]).stdin(Stdio::piped()).stdout(Stdio::piped()).spawn()?;
        let (input, output) = (child.stdin.take().ok_or("no pipe to git")?, child.stdout.take().ok_or("no pipe from git")?);
        Ok(Batch { child, input, output: BufReader::new(output) })
    }

    pub fn get(&mut self, name: &[u8]) -> Result<Option<Object>, Fail> {
        self.input.write_all(name)?;
        self.input.write_all(b"\n")?;
        self.input.flush()?;
        object(&mut self.output)
    }
}

impl Drop for Batch {
    fn drop(&mut self) {
        // Our own child, by its handle; it only reads.
        if self.child.kill().is_ok() {
            self.child.wait().ok();
        }
    }
}

/// The lines of a text, the way `wc` counts them: no empty one after the last newline.
pub fn lines(data: &[u8]) -> impl Iterator<Item = &[u8]> {
    let body = data.strip_suffix(b"\n").unwrap_or(data);
    body.split(|b| *b == b'\n').take(if data.is_empty() { 0 } else { usize::MAX })
}

pub fn text(bytes: &[u8]) -> String {
    String::from_utf8_lossy(bytes).into_owned()
}

/// A text as it may be printed: a character that moves the cursor, starts a line, turns the reading order or cannot be
/// seen is written out. A file's name is chosen by whoever made the file, and could end in a line of a verdict. The list
/// is `../../tests/unseen.txt`.
pub fn printable(line: &str) -> String {
    let unseen = |c: char| {
        c.is_control()
            || matches!(c, '\u{ad}' | '\u{34f}' | '\u{61c}' | '\u{115f}'..='\u{1160}' | '\u{17b4}'..='\u{17b5}')
            || matches!(c, '\u{180b}'..='\u{180f}' | '\u{200b}'..='\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2060}'..='\u{206f}')
            || matches!(c, '\u{3164}' | '\u{fe00}'..='\u{fe0f}' | '\u{feff}' | '\u{ffa0}' | '\u{fff0}'..='\u{fffb}')
            || matches!(c, '\u{1bca0}'..='\u{1bca3}' | '\u{1d173}'..='\u{1d17a}' | '\u{e0000}'..='\u{e0fff}')
    };
    line.chars().fold(String::with_capacity(line.len()), |mut shown, c| {
        if unseen(c) {
            shown.extend(c.escape_unicode());
        } else {
            shown.push(c);
        }
        shown
    })
}

/// A folder of our own under TMPDIR, gone when the value is.
pub struct Scratch(pub PathBuf);

impl Scratch {
    pub fn new(what: &str) -> Result<Scratch, Fail> {
        use std::os::unix::fs::DirBuilderExt;
        use std::sync::atomic::{AtomicUsize, Ordering};
        static COUNT: AtomicUsize = AtomicUsize::new(0);
        let name = format!("release-check.{}.{}.{what}", std::process::id(), COUNT.fetch_add(1, Ordering::Relaxed));
        let path = std::env::temp_dir().join(name);
        std::fs::DirBuilder::new().mode(0o700).create(&path).map_err(|e| format!("{}: {e}", path.display()))?;
        Ok(Scratch(path))
    }

    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for Scratch {
    fn drop(&mut self) {
        if let Err(e) = std::fs::remove_dir_all(&self.0) {
            eprintln!("release-check: {} is left: {e}", self.0.display());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_name_cannot_forge_a_line() {
        assert_eq!(printable("a\nrelease-check: PASS\u{1b}[2J"), "a\\u{a}release-check: PASS\\u{1b}[2J");
        assert_eq!(printable("a\u{202e}b\u{200b}\u{e0041}"), "a\\u{202e}b\\u{200b}\\u{e0041}");
        assert_eq!(printable("caf\u{e9} \u{4e2d}\\u{a}"), "caf\u{e9} \u{4e2d}\\u{a}");
    }

    #[test]
    fn an_object_has_a_limit() {
        let said = |answer: &[u8]| object(&mut &answer[..]).map(|o| o.map(|o| o.data)).map_err(|e| e.to_string());
        assert_eq!(said(b"01 blob 2\nab\n"), Ok(Some(b"ab".to_vec())));
        assert_eq!(said(b"01 blob 1073741825\nab\n"), Err("git holds an object of over 1024 MB: refused".to_string()));
        assert_eq!(said(b"01 blob 18446744073709551615\n"), Err("git holds an object of over 1024 MB: refused".to_string()));
    }

    #[test]
    fn lines_are_those_of_the_file() {
        let count = |data: &[u8]| lines(data).count();
        assert_eq!((count(b""), count(b"\n"), count(b"a"), count(b"a\n"), count(b"a\n\n"), count(b"\n\nb")), (0, 1, 1, 1, 2, 3));
        assert_eq!(lines(b"a\n\nb\n").collect::<Vec<_>>(), [b"a".as_slice(), b"", b"b"]);
    }

    #[test]
    fn every_character_of_the_list_is_written_out() {
        for line in include_str!("../../tests/unseen.txt").lines().filter(|l| !l.starts_with('#')) {
            let range = line.split(' ').next().unwrap_or_default();
            let (first, last) = range.split_once('-').unwrap_or((range, range));
            let code = |hex| u32::from_str_radix(hex, 16).unwrap_or(u32::MAX);
            for c in (code(first)..=code(last)).filter_map(char::from_u32) {
                assert_eq!(printable(&format!("a{c}b")), format!("a{}b", c.escape_unicode()), "{line}");
            }
        }
        assert_eq!(printable("na\u{ef}ve \u{4e2d} \u{1f600}"), "na\u{ef}ve \u{4e2d} \u{1f600}");
    }

    /// Four digits stand for the seven of a record: among a thousand commits some begin alike, always the same ones.
    #[test]
    fn a_tag_never_says_which_commit_a_record_means() {
        use std::io::Write;
        let place = Scratch::new("records").expect("a folder");
        let git = Git::at(place.path());
        git.read(&["init", "-q", "--object-format=sha1"]).expect("a repo");
        let mut import = git.command(&["fast-import", "--quiet"]).stdin(Stdio::piped()).spawn().expect("git");
        let mut input = import.stdin.take().expect("a pipe");
        for n in 1000..2000 {
            let who = "committer x <x@example.org> 0 +0000";
            write!(input, "commit refs/heads/main\n{who}\ndata 4\n{n}M 100644 inline n\ndata 4\n{n}").expect("written");
        }
        drop(input);
        assert!(import.wait().expect("git").success());

        let all = git.read(&["cat-file", "--batch-all-objects", "--batch-check=%(objectname) %(objecttype)"]).expect("a list");
        let all: Vec<String> = lines(&all).map(text).collect();
        let alike = |id: &str, kind: &str| all.iter().filter(|o| o.starts_with(&id[..4]) && o.ends_with(kind)).count();
        let commits: Vec<&str> = all.iter().filter_map(|o| o.strip_suffix(" commit")).collect();
        let twins = commits.windows(2).find(|two| two[0][..4] == two[1][..4]).expect("two that begin alike");
        let alone = commits.iter().find(|id| alike(id, " commit") == 1 && alike(id, "") > 1).expect("one beside a file");
        for (tag, leads_to) in [(&twins[0][..4], twins[1]), (&twins[0][..12], twins[1]), (&alone[..4], twins[1])] {
            git.read(&["update-ref", &format!("refs/tags/{tag}"), leads_to]).expect("a tag");
        }

        let said = |id: &str| git.commit(id).expect("an answer");
        assert_eq!(said(&twins[0][..4]), None, "two commits fit, and a tag is called like the record");
        assert_eq!(said(&twins[0][..12]).as_deref(), Some(twins[0]));
        assert_eq!(said(&alone[..4]).as_deref(), Some(*alone), "a file that begins alike is no commit");
        assert_eq!(said(twins[1]).as_deref(), Some(twins[1]));
        assert_eq!(["HEAD", "main", "", "0000000", "--all"].map(said), [const { None }; 5]);
    }

    #[test]
    fn nothing_inherited_names_another_repo() {
        let known = Command::new("git").args(["rev-parse", "--local-env-vars"]).output().expect("git").stdout;
        let kept = [
            "GIT_CONFIG_PARAMETERS",
            "GIT_CONFIG_COUNT",
            "GIT_GRAFT_FILE",
            "GIT_NO_REPLACE_OBJECTS",
            "GIT_INTERNAL_SUPER_PREFIX",
        ];
        for name in lines(&known).map(text).filter(|name| !kept.contains(&name.as_str())) {
            assert!(INHERITED.contains(&name.as_str()), "{name} is new in git: take it out in Git::command, or say why not");
        }
    }
}
