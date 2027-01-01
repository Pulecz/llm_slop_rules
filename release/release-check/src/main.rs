// SPDX-License-Identifier: GPL-3.0-or-later
//! release-check - the check before a project's first push. ../scripts/release-check starts it and says how it is used.
//!
//! Prints one line per finding, `FAIL|WARN|LIST <class> <place>`, never the matched text: a session may read the output
//! and quote it into published text. Then one summary line per check and the verdict. Nothing is read from the working
//! tree or the index: a commit gate's repo has neither. A check that could not run is a FAIL, never a pass.
mod aur;
mod comparison;
mod credit;
mod dependencies;
mod gate;
mod git;
mod metadata;
mod names;
mod private;
mod rulings;
mod scrub;
mod settings;
mod wording;

use git::{Batch, Fail, Git, printable, text};
use names::{Names, Sources};
use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::ffi::OsString;
use std::io::{BufWriter, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::rc::Rc;

/// A pattern of our own over bytes, made once.
#[macro_export]
macro_rules! re {
    ($pattern:expr) => {{
        static PATTERN: std::sync::LazyLock<regex::bytes::Regex> =
            std::sync::LazyLock::new(|| regex::bytes::Regex::new(concat!("(?-u)", $pattern)).expect("a pattern of our own"));
        &*PATTERN
    }};
}

const USAGE: &str = "usage: release-check [--counts] [--only <check>[,<check>]] [--rev <commit> | --next <commit>] [<repo>]
       release-check --staged [--counts] [<repo>]
       release-check --authors [--rev <commit> | --next <commit>] [<repo>]
       release-check --names [<file>...]
checks: private-data wording identity presence comparison credit dependencies aur settings gate";

type Check = fn(&mut Run) -> Result<(), Fail>;

/// The checks in their order, as `--only` names them.
const CHECKS: [(&str, Check); 10] = [
    ("private-data", private::check),
    ("wording", wording::check),
    ("identity", gate::identity),
    ("presence", gate::presence),
    ("comparison", comparison::check),
    ("credit", credit::check),
    ("dependencies", dependencies::check),
    ("aur", aur::check),
    ("settings", settings::check),
    ("gate", gate::gate),
];

#[derive(Default)]
struct Options {
    counts: bool,
    authors: bool,
    /// The checks that run; empty for all of them.
    only: Vec<&'static str>,
    /// The commit in place of HEAD.
    rev: Option<String>,
    /// `rev` is a commit of one's own, about to be made: its `.release-check` rules. Another's never rules on itself.
    next: bool,
    /// What is staged in place of a commit, and no history.
    staged: bool,
    repo: PathBuf,
}

impl Options {
    /// None for a call the usage does not name.
    fn read(args: &[OsString]) -> Option<Options> {
        let mut options = Options::default();
        let mut args = args.iter();
        while let Some(arg) = args.next() {
            match arg.to_str() {
                Some("--counts") => options.counts = true,
                Some("--authors") => options.authors = true,
                Some("--staged") => options.staged = true,
                Some("--only") => {
                    for name in args.next()?.to_str()?.split(',') {
                        options.only.push(CHECKS.iter().find(|(known, _)| *known == name)?.0);
                    }
                }
                Some(flag @ ("--rev" | "--next")) if options.rev.is_none() => {
                    options.next = flag == "--next";
                    options.rev = Some(args.next()?.to_str().filter(|r| !r.starts_with('-'))?.to_string());
                }
                Some(flag) if flag.starts_with('-') => return None,
                _ if options.repo.as_os_str().is_empty() && !arg.is_empty() => options.repo = PathBuf::from(arg),
                _ => return None,
            }
        }
        if options.authors && (options.counts || !options.only.is_empty()) {
            return None;
        }
        if options.staged {
            if options.authors || options.rev.is_some() || !options.only.is_empty() {
                return None;
            }
            options.only.push("private-data");
        }
        if options.repo.as_os_str().is_empty() {
            options.repo = PathBuf::from(".");
        }
        Some(options)
    }

    fn wants(&self, check: &str) -> bool {
        self.only.is_empty() || self.only.contains(&check)
    }
}

/// What is printed, and how many FAILs were.
pub struct Report {
    out: BufWriter<std::io::Stdout>,
    /// Only the summary lines, for a repo that holds personal data.
    counts: bool,
    fails: usize,
}

impl Report {
    fn say(&mut self, level: &str, class: &str, what: &str) {
        self.fails += usize::from(level == "FAIL");
        if !self.counts {
            self.line(&format!("{level} {class} {what}"));
        }
    }

    fn line(&mut self, line: &str) {
        // Nobody reads on: the exit code still tells the verdict.
        writeln!(self.out, "{}", printable(line)).ok();
    }
}

pub struct Entry {
    /// A symbolic link: the blob is where it leads.
    link: bool,
    kind: Vec<u8>,
    id: Vec<u8>,
    path: Vec<u8>,
}

/// The files of the commit that is checked.
#[derive(Default)]
pub struct Tree {
    entries: Vec<Entry>,
    by_path: HashMap<Vec<u8>, usize>,
}

impl Tree {
    fn read(git: &Git, commit: &str) -> Result<Tree, Fail> {
        // <mode> <kind> <id>\t<path>
        let listed = git.up_to(256 << 20, &["ls-tree", "-r", "-z", commit])?.ok_or("git cannot list the commit's files")?;
        Tree::of(&listed, |fields| match fields {
            [mode, kind, id] => Some((mode.to_vec(), kind.to_vec(), id.to_vec())),
            _ => None,
        })
    }

    /// What the next commit would hold.
    fn staged(git: &Git) -> Result<Tree, Fail> {
        // <mode> <id> <stage>\t<path>; a folder that is another repo has the mode 160000.
        Tree::of(&git.read(&["ls-files", "-s", "-z"])?, |fields| match fields {
            [mode, id, _] => {
                Some((mode.to_vec(), if *mode == b"160000" { b"commit".to_vec() } else { b"blob".to_vec() }, id.to_vec()))
            }
            _ => None,
        })
    }

    fn of(rows: &[u8], read: impl Fn(&[&[u8]]) -> Option<(Vec<u8>, Vec<u8>, Vec<u8>)>) -> Result<Tree, Fail> {
        let mut tree = Tree::default();
        for row in rows.split(|b| *b == 0).filter(|r| !r.is_empty()) {
            let tab = row.iter().position(|b| *b == b'\t').ok_or("git listed a file without a name")?;
            let (head, path) = row.split_at(tab);
            let path = path.get(1..).unwrap_or_default().to_vec();
            let fields: Vec<&[u8]> = head.split(|b| *b == b' ').collect();
            let (mode, kind, id) = read(&fields).ok_or("git listed a file in a form this program does not know")?;
            tree.by_path.insert(path.clone(), tree.entries.len());
            tree.entries.push(Entry { link: mode == b"120000", kind, id, path });
        }
        Ok(tree)
    }

    fn has(&self, path: &str) -> bool {
        self.by_path.contains_key(path.as_bytes())
    }
}

/// Annotated tags: the name of the ref, and the tag as it is stored.
type Tags = Vec<(Vec<u8>, Vec<u8>)>;

/// The clone's own user.name and user.email, which the world sees.
#[derive(Default)]
pub struct Public {
    name: String,
    mail: String,
}

pub struct Run {
    out: Report,
    git: Git,
    /// The commit that is checked; None in a repo without one.
    head: Option<String>,
    /// The end of the owner's own line of commits: HEAD, or the commit of `--next`.
    own: Option<String>,
    /// `head` was named by `--rev`: the history is what leads to it, and the tags.
    named: bool,
    staged: bool,
    has_commits: bool,
    tree: Tree,
    public: Public,
    names: Names,
    rulings: rulings::Rulings,
    writers: credit::Writers,
    wording_follows: bool,
    old_claims: Option<wording::Old>,
    pkgbuild: Option<PathBuf>,
    pkgbuild_text: Option<Vec<u8>>,
    /// The git that `file` asks: one for the whole run. A process for each of a million names took an hour.
    files: RefCell<Option<Batch>>,
}

impl Run {
    /// A git call over the whole history.
    fn revisions<'a>(&'a self, args: &[&'a str]) -> Vec<&'a str> {
        let mut args: Vec<&str> = args.to_vec();
        match self.head.as_deref().filter(|_| self.named) {
            Some(commit) => args.extend(["--tags", commit]),
            None => args.push("--all"),
        }
        args
    }

    /// Whom the rulings' `contributor` rows let in: the author and the committer of each commit they name.
    fn contributors(&self) -> Result<rulings::Contributors, Fail> {
        let mut known = rulings::Contributors::default();
        for commit in &self.rulings.contributors {
            let said = match self.git.commit(commit)? {
                Some(id) => self.git.ask(&["log", "-1", "--format=%ae%n%ce", &id, "--"])?,
                None => None,
            };
            match said {
                Some(both) => known.addresses.extend(git::lines(&both).map(<[u8]>::to_ascii_lowercase)),
                None => known.unknown.push(commit.clone()),
            }
        }
        Ok(known)
    }

    /// Whether what this ref holds is read. A branch beside the commit of `--rev` goes nowhere with it.
    fn reads_ref(&self, name: &[u8]) -> bool {
        !self.named || name.starts_with(b"refs/tags/")
    }

    /// A file of the commit that is checked.
    fn file(&self, path: &str) -> Result<Option<Vec<u8>>, Fail> {
        let Some(entry) = self.tree.by_path.get(path.as_bytes()).and_then(|at| self.tree.entries.get(*at)) else {
            return Ok(None);
        };
        self.content(entry)
    }

    /// What an entry of the tree holds, when it is a file.
    fn content(&self, entry: &Entry) -> Result<Option<Vec<u8>>, Fail> {
        if entry.kind != b"blob" {
            return Ok(None);
        }
        let mut files = self.files.borrow_mut();
        let mut batch = match files.take() {
            Some(batch) => batch,
            None => Batch::start(&self.git)?,
        };
        // After an error the answers no longer fit the questions, so that git is not asked again.
        let found = batch.get(&entry.id)?;
        *files = Some(batch);
        Ok(found.map(|object| object.data))
    }

    /// What `ask` says of each of these files, with its path. A content is read and asked once and its answer kept once, however
    /// many names it has: a tree of a few kilobytes can name one large file a million times. What is no file holds nothing, and
    /// has answers of its own: a tree made by hand can give a submodule the id of a file.
    fn asked<T>(
        &self,
        wanted: impl Fn(&[u8]) -> bool,
        ask: impl Fn(&[u8], &[u8]) -> T,
        kind: impl Fn(&[u8]) -> u8,
    ) -> Result<Vec<(Vec<u8>, Rc<T>)>, Fail> {
        let (mut known, mut said) = (HashMap::<(&[u8], &[u8], u8), Rc<T>>::new(), Vec::new());
        for entry in self.tree.entries.iter().filter(|entry| wanted(&entry.path)) {
            let key = (&entry.id[..], &entry.kind[..], kind(&entry.path));
            let answer = match known.get(&key) {
                Some(answer) => Rc::clone(answer),
                None => {
                    let answer = Rc::new(ask(&entry.path, &self.content(entry)?.unwrap_or_default()));
                    known.insert(key, Rc::clone(&answer));
                    answer
                }
            };
            said.push((entry.path.clone(), answer));
        }
        Ok(said)
    }

    /// Every annotated tag, with its name: its text, and that of a tag it names in turn. One that several names lead to is read
    /// once, under the first.
    fn tags(&self) -> Result<Tags, Fail> {
        let refs = self.git.read(&["for-each-ref", "--format=%(objecttype) %(objectname) %(refname)", "refs/tags"])?;
        let (mut batch, mut tags, mut read) = (Batch::start(&self.git)?, Vec::new(), HashSet::new());
        for row in git::lines(&refs).filter_map(|l| l.strip_prefix(b"tag ")) {
            let (id, name) = row.split_at(row.iter().position(|b| *b == b' ').ok_or("a tag has no name")?);
            let (mut next, name) = (id.to_vec(), name.trim_ascii_start());
            if !read.insert(next.clone()) {
                continue;
            }
            while let Some(tag) = batch.get(&next)?.filter(|object| object.kind == b"tag") {
                let field = |key: &[u8]| git::lines(&tag.data).take(2).find_map(|l| l.strip_prefix(key)).map(<[u8]>::to_vec);
                next = field(b"object ").ok_or("a tag names no object")?;
                let inner = field(b"type ").is_some_and(|kind| kind == b"tag");
                tags.push((name.to_vec(), tag.data));
                // A thousand tags in a row, each with a name of its own, are a thousand texts and not half a million.
                if !inner || !read.insert(next.clone()) {
                    break;
                }
            }
        }
        Ok(tags)
    }

    /// Somebody in a commit's header is the owner: under the public name or login, or by a word of the owner's lists.
    fn is_owner(&self, name: &[u8], address: &[u8]) -> bool {
        let login = self.public.mail.rsplit('+').next().unwrap_or_default().as_bytes();
        let tail = address.rsplit(|b| *b == b'+').next().unwrap_or_default();
        name.trim_ascii().eq_ignore_ascii_case(self.public.name.as_bytes())
            || tail.eq_ignore_ascii_case(login)
            || self.names.knows(&[name, b" <", address, b">"].concat())
    }

    /// A file or ref name as it may be printed.
    fn shown(&self, name: &[u8]) -> String {
        if self.names.hits(name).is_empty() { text(name) } else { "a name withheld: it holds a private word".to_string() }
    }
}

/// The path of a program on PATH.
pub fn program(name: &str) -> Option<PathBuf> {
    use std::os::unix::fs::PermissionsExt;
    std::env::split_paths(&std::env::var_os("PATH")?)
        .map(|folder| folder.join(name))
        .find(|p| p.metadata().is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o111 != 0))
}

fn setting(name: &str) -> Option<String> {
    std::env::var(name).ok().filter(|value| !value.is_empty())
}

/// The folder of the owner's two private files.
fn private_folder() -> PathBuf {
    let config =
        setting("XDG_CONFIG_HOME").map_or_else(|| Path::new(&setting("HOME").unwrap_or_default()).join(".config"), PathBuf::from);
    config.join("public_release_standard")
}

fn label_map() -> PathBuf {
    setting("PUBLIC_RELEASE_LABELS").map_or_else(|| private_folder().join("labels.tsv"), PathBuf::from)
}

fn prepare(repo: &Path, options: &Options) -> Result<Run, Fail> {
    let counts = options.counts || options.authors;
    let mut out = Report { out: BufWriter::new(std::io::stdout()), counts, fails: 0 };
    // The hook's index, or a copy somebody made to ask about: `--staged` alone reads one.
    let index = std::env::var_os("GIT_INDEX_FILE").filter(|_| options.staged).map(std::path::absolute).transpose()?;
    let git = Git { dir: repo.to_path_buf(), index };
    let tokens =
        std::fs::read(setting("PUBLIC_RELEASE_TOKENS").map_or_else(|| private_folder().join("tokens"), PathBuf::from)).ok();
    if tokens.is_none() {
        out.say("FAIL", "setup", "tokens file missing or unreadable");
    }
    let map = std::fs::read(label_map()).ok();
    if map.is_none() {
        out.say("FAIL", "setup", "label map missing or unreadable");
    }
    let public = Public {
        name: git.line(&["config", "user.name"])?.unwrap_or_default(),
        mail: git.line(&["config", "user.email"])?.unwrap_or_default(),
    };
    let noreply = re!(r"^[0-9]+\+([A-Za-z0-9-]+)@users\.noreply\.github\.com$");
    let login = noreply.captures(public.mail.as_bytes()).and_then(|m| m.get(1)).map(|m| text(m.as_bytes())).unwrap_or_default();
    let host = match std::env::var("RELEASE_CHECK_HOST") {
        Ok(host) => host,
        Err(_) => text(&std::process::Command::new("uname").arg("-n").output()?.stdout).trim_end().to_string(),
    };
    let names = Names::new(&Sources {
        tokens,
        map,
        home: &setting("HOME").unwrap_or_default(),
        host: &host,
        git_name: &git.line(&["config", "--global", "user.name"])?.unwrap_or_default(),
        git_mail: &git.line(&["config", "--global", "user.email"])?.unwrap_or_default(),
        public: [&public.name, &login],
    })?;
    if names.bad_rows > 0 {
        out.say("FAIL", "setup", &format!("label map: {} rows malformed or unruled", names.bad_rows));
    }
    if public.name.is_empty() || public.mail.is_empty() {
        out.say("FAIL", "setup", "git config user.name or user.email unset in this clone");
    } else if login.is_empty() {
        out.say("FAIL", "setup", "the clone's user.email is not a GitHub noreply address");
    }
    let named = options.rev.is_some();
    let head = git.line(&["rev-parse", "-q", "--verify", &format!("{}^{{commit}}", options.rev.as_deref().unwrap_or("HEAD"))])?;
    if named && head.is_none() {
        return Err("--rev names no commit of this repo".into());
    }
    let own = if named && !options.next { git.line(&["rev-parse", "-q", "--verify", "HEAD^{commit}"])? } else { None };
    let own = own.or_else(|| head.clone());
    let staged = options.staged;
    let tree = match head.as_deref() {
        _ if staged => Tree::staged(&git)?,
        Some(commit) => Tree::read(&git, commit)?,
        None => Tree::default(),
    };
    let has_commits = !staged && (named || git.line(&["rev-list", "--all", "-n", "1"])?.is_some());
    let pkgbuild = setting("PUBLIC_RELEASE_PKGBUILD").map(PathBuf::from);
    let pkgbuild_text = pkgbuild.as_ref().and_then(|path| std::fs::read(path).ok());
    let (rulings, writers) = Default::default();
    let wording_follows = options.wants("wording");
    let mut run = Run {
        out,
        git,
        head,
        own,
        named,
        staged,
        has_commits,
        tree,
        public,
        names,
        rulings,
        writers,
        wording_follows,
        old_claims: None,
        pkgbuild,
        pkgbuild_text,
        files: RefCell::new(None),
    };
    // The rulings are HEAD's, or those of the commit one is about to make: never the working tree's (a gate's repo has
    // none, and an edit that is not committed makes it another file), and never those of a commit `--rev` names, which
    // would rule on itself.
    let own = run.file(".release-check")?;
    if named && !options.next {
        let ruling = run.git.ask(&["cat-file", "blob", "HEAD:.release-check"])?;
        if own != ruling {
            run.out.say("WARN", "setup", "the commit's .release-check is not HEAD's; HEAD's rows apply");
        }
        run.rulings = ruling.map(|rows| rulings::Rulings::read(&rows)).unwrap_or_default();
    }
    let beside = if named || staged { None } else { std::fs::read(run.git.dir.join(".release-check")).ok() };
    match (own, beside) {
        _ if named && !options.next => {}
        (Some(own), beside) => {
            if beside.is_some_and(|file| file != own) {
                run.out.say("WARN", "setup", ".release-check differs from HEAD's; HEAD's rows apply");
            }
            run.rulings = rulings::Rulings::read(&own);
        }
        (None, Some(_)) => run.out.say("WARN", "setup", ".release-check is not committed; no rows apply"),
        (None, None) => {}
    }
    for number in std::mem::take(&mut run.rulings.unknown) {
        run.out.say("FAIL", "setup", &format!(".release-check:{number}: not an accept, read-through, errata or aur row"));
    }
    if options.authors || options.wants("credit") || options.wants("aur") {
        run.writers = credit::Writers::read(&run)?;
    }
    Ok(run)
}

fn start(args: &[OsString]) -> Result<ExitCode, Fail> {
    if let Some((_, files)) = args.split_first().filter(|(first, _)| *first == "--names") {
        return Ok(ExitCode::from(u8::from(names::in_files(&label_map(), files)?)));
    }
    let Some(options) = Options::read(args) else {
        eprintln!("{USAGE}");
        return Ok(ExitCode::from(2));
    };
    let Some(repo) = Git::at(&options.repo).line(&["rev-parse", "--show-toplevel"])? else {
        eprintln!("release-check: not a git repository: {}", printable(&options.repo.display().to_string()));
        return Ok(ExitCode::from(2));
    };
    let mut run = prepare(Path::new(&repo), &options)?;
    if options.authors {
        print!("{}", run.writers.file(&run.public.name));
        return Ok(ExitCode::SUCCESS);
    }
    for (_, check) in CHECKS.iter().filter(|(name, _)| options.wants(name)) {
        check(&mut run)?;
    }
    let passed = run.out.fails == 0;
    let verdict = if passed { "PASS".to_string() } else { format!("FAIL ({})", run.out.fails) };
    // A pass of some checks is not a pass: the line says which ran.
    let part = match options.only[..] {
        [] => String::new(),
        _ if options.staged => ", only private-data in what is staged".to_string(),
        _ => format!(", only {}", options.only.join(", ")),
    };
    run.out.line(&format!("release-check: {verdict}{part}"));
    run.out.out.flush().ok();
    Ok(ExitCode::from(u8::from(!passed)))
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    // The other command of this folder: ../scripts/scrub-history starts it.
    if let Some((_, args)) = args.split_first().filter(|(first, _)| *first == "--scrub-history") {
        return scrub::start(args).unwrap_or_else(|e| {
            eprintln!("scrub-history: {}", printable(&e.to_string()));
            ExitCode::from(scrub::code(&e))
        });
    }
    start(&args).unwrap_or_else(|e| {
        eprintln!("release-check: {}", printable(&e.to_string()));
        ExitCode::from(2)
    })
}
