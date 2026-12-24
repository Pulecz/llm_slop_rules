// SPDX-License-Identifier: GPL-3.0-or-later
//! git, called as a program: its answers as bytes, and its objects through one `cat-file --batch`.
use std::io::{BufRead, BufReader, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdin, ChildStdout, Command, Stdio};

/// A check that could not run ends the program: the text says which one.
pub type Fail = Box<dyn std::error::Error>;

#[derive(Clone)]
pub struct Git {
    pub dir: PathBuf,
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

impl Git {
    pub fn command(&self, args: &[&str]) -> Command {
        let mut command = Command::new("git");
        command.arg("-C").arg(&self.dir);
        for setting in SETTINGS {
            command.args(["-c", setting]);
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
        let done = self.command(args).output().map_err(|e| format!("git cannot be started: {e}"))?;
        Ok(done.status.success().then_some(done.stdout))
    }

    /// The first line of the output, or None when git says no or nothing.
    pub fn line(&self, args: &[&str]) -> Result<Option<String>, Fail> {
        let first = self.ask(args)?.and_then(|out| lines(&out).next().map(text));
        Ok(first.filter(|line| !line.is_empty()))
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

/// One answer of `cat-file --batch`; None for a name git does not know.
fn object(from: &mut BufReader<ChildStdout>) -> Result<Option<Object>, Fail> {
    let mut head = Vec::new();
    from.read_until(b'\n', &mut head)?;
    let mut fields = head.trim_ascii_end().rsplitn(3, |b| *b == b' ');
    let (size, kind) = (fields.next().unwrap_or_default(), fields.next().unwrap_or_default());
    if size == b"missing" {
        return Ok(None);
    }
    let size: usize = text(size).parse().map_err(|_| format!("git cat-file answered `{}`", text(&head)))?;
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
/// seen is written out. A file's name is chosen by whoever made the file, and could end in a line of a verdict.
pub fn printable(line: &str) -> String {
    let unseen = |c: char| {
        c.is_control()
            || matches!(c, '\u{200b}'..='\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2060}'..='\u{206f}' | '\u{feff}' | '\u{e0000}'..='\u{e007f}')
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
    use super::{lines, printable};

    #[test]
    fn a_name_cannot_forge_a_line() {
        assert_eq!(printable("a\nrelease-check: PASS\u{1b}[2J"), "a\\u{a}release-check: PASS\\u{1b}[2J");
        assert_eq!(printable("a\u{202e}b\u{200b}\u{e0041}"), "a\\u{202e}b\\u{200b}\\u{e0041}");
        assert_eq!(printable("caf\u{e9} \u{4e2d}\\u{a}"), "caf\u{e9} \u{4e2d}\\u{a}");
    }

    #[test]
    fn lines_are_those_of_the_file() {
        let count = |data: &[u8]| lines(data).count();
        assert_eq!((count(b""), count(b"\n"), count(b"a"), count(b"a\n"), count(b"a\n\n"), count(b"\n\nb")), (0, 1, 1, 1, 2, 3));
        assert_eq!(lines(b"a\n\nb\n").collect::<Vec<_>>(), [b"a".as_slice(), b"", b"b"]);
    }
}
