// SPDX-License-Identifier: GPL-3.0-or-later
//! What binary files say about themselves, read by exiftool: every value, and those of the pictures inside
//! them, since a cover keeps its own EXIF.
use crate::git::{Batch, Fail, Git, Scratch, lines, text};
use crate::re;
use std::collections::HashMap;
use std::io::Write;
use std::os::unix::ffi::OsStrExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::Mutex;

pub struct File {
    pub id: Vec<u8>,
    pub short: String,
    pub path: Vec<u8>,
    pub size: usize,
}

pub struct Value {
    pub short: String,
    pub path: Vec<u8>,
    pub tag: String,
    pub text: Vec<u8>,
    /// Of audio or video, whose artist is no private person.
    media: bool,
}

#[derive(Default)]
pub struct Found {
    pub values: Vec<Value>,
    /// exiftool opened every file it was given.
    pub complete: bool,
}

/// Files are written to TMPDIR a few at a time: a history of pictures is larger than the memory.
const BATCH_BYTES: usize = 32 << 20;
const BATCH_FILES: usize = 250;
const WORKERS: usize = 4;

/// None: there is no exiftool.
pub fn read(git: &Git, files: Vec<File>) -> Result<Option<Found>, Fail> {
    if crate::program("exiftool").is_none() {
        return Ok(None);
    }
    let mut batches: Vec<Vec<File>> = Vec::new();
    let mut size = 0;
    for file in files {
        match batches.last_mut() {
            Some(last) if last.len() < BATCH_FILES && size + file.size <= BATCH_BYTES => {
                size += file.size;
                last.push(file);
            }
            _ => {
                size = file.size;
                batches.push(vec![file]);
            }
        }
    }
    let workers = std::thread::available_parallelism().map_or(1, usize::from).min(WORKERS).min(batches.len());
    let next = Mutex::new(batches.iter().enumerate());
    let mut parts: Vec<(usize, Found)> = std::thread::scope(|scope| {
        let running: Vec<_> = (0..workers)
            .map(|_| {
                scope.spawn(|| -> Result<Vec<(usize, Found)>, String> {
                    let mut own = Vec::new();
                    loop {
                        let Some((index, batch)) = next.lock().map_err(|e| e.to_string())?.next() else { return Ok(own) };
                        own.push((index, one(git, batch).map_err(|e| e.to_string())?));
                    }
                })
            })
            .collect();
        running
            .into_iter()
            .map(|w| w.join().map_err(|_| "a thread that reads metadata ended early".to_string())?)
            .collect::<Result<Vec<_>, _>>()
    })?
    .into_iter()
    .flatten()
    .collect();
    parts.sort_by_key(|(index, _)| *index);
    let mut found = Found { complete: true, ..Found::default() };
    for (_, part) in parts {
        found.complete &= part.complete;
        found.values.extend(part.values);
    }
    Ok(Some(found))
}

fn one(git: &Git, files: &[File]) -> Result<Found, Fail> {
    let scratch = Scratch::new("metadata")?;
    let (own, inside) = (scratch.path().join("bin"), scratch.path().join("pics"));
    std::fs::create_dir(&own)?;
    std::fs::create_dir(&inside)?;
    // exiftool prints no header for a lone file, and the headers are counted: `none` is always the second one.
    std::fs::write(own.join("none"), "")?;
    std::fs::write(inside.join("none"), "")?;
    let mut batch = Batch::start(git)?;
    let mut list = vec![own.join("none")];
    let mut paths: HashMap<String, &File> = HashMap::new();
    for (number, file) in files.iter().enumerate() {
        let blob = batch.get(&file.id)?.ok_or("a blob of the history cannot be read")?;
        // By its number: two blobs may share the digits that are shown.
        let path = own.join(number.to_string());
        std::fs::write(&path, blob.data)?;
        list.push(path);
        paths.insert(number.to_string(), file);
    }
    let names = scratch.path().join("list");
    let mut found = Found { complete: true, ..Found::default() };
    values(&names, &list, &paths, &mut found)?;
    let taken = Command::new("exiftool")
        .args(["-config", "", "-q", "-q", "-a", "-b", "-W"])
        .arg(inside.join("%f_%t%-c.%s"))
        .args(["-Preview:all", "-@"])
        .arg(&names)
        .args(["-echo4", END])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .output()?;
    found.complete &= ended(taken.status.code(), &taken.stderr);
    let mut pictures: Vec<PathBuf> = std::fs::read_dir(&inside)?.map(|e| e.map(|e| e.path())).collect::<Result<_, _>>()?;
    pictures.sort();
    if pictures.len() > 1 {
        values(&names, &pictures, &paths, &mut found)?;
    }
    Ok(found)
}

/// What exiftool says on stderr once all files are done.
const END: &str = "release-check: all files done";

/// The run went through every file. Its exit code alone is no sign: it is 1 for one file of a kind it does not know.
fn ended(code: Option<i32>, said: &[u8]) -> bool {
    let mut rows: Vec<&[u8]> = lines(said).filter(|l| !l.is_empty()).collect();
    matches!(code, Some(0 | 1))
        && rows.pop() == Some(END.as_bytes())
        && rows.iter().all(|row| re!(r"^Error: (?:File is empty|Unknown file type|File format error) - ").is_match(row))
}

/// The values of the files in `list`.
fn values(names: &Path, list: &[PathBuf], paths: &HashMap<String, &File>, found: &mut Found) -> Result<(), Fail> {
    let mut file = std::fs::File::create(names)?;
    for path in list {
        file.write_all(path.as_os_str().as_bytes())?;
        file.write_all(b"\n")?;
    }
    drop(file);
    let out = Command::new("exiftool")
        .args(["-config", "", "-a", "-u", "-G1", "-s2", "-ee3", "--System:all", "--Composite:all", "--ExifTool:all", "-@"])
        .arg(names)
        .args(["-echo4", END])
        .stdin(Stdio::null())
        .output()?;
    found.complete &= lines(&out.stderr).last() == Some(END.as_bytes());
    let out = out.stdout;
    let mark = [b"======== ", names.parent().unwrap_or(names).as_os_str().as_bytes(), b"/"].concat();
    let (mut headers, mut current, mut media) = (0, None, false);
    for line in lines(&out) {
        if line.starts_with(&mark) {
            headers += 1;
            let name = text(line.rsplit(|b| *b == b'/').next().unwrap_or_default());
            current = paths.get(name.split('_').next().unwrap_or_default());
            media = false;
            continue;
        }
        let (Some(file), Some(group)) = (current, re!(r"^\[[^\]]*\] +").find(line)) else { continue };
        let rest = line.get(group.end()..).unwrap_or_default();
        let colon = rest.iter().position(|b| *b == b':').unwrap_or(0);
        let (tag, value) = (text(rest.get(..colon).unwrap_or_default()), rest.get(colon + 2..).unwrap_or_default());
        if tag == "MIMEType" {
            media = value.starts_with(b"audio/") || value.starts_with(b"video/") || value == b"application/ogg";
            continue;
        }
        found.values.push(Value { short: file.short.clone(), path: file.path.clone(), tag, text: value.to_vec(), media });
    }
    found.complete &= headers == list.len();
    Ok(())
}

impl Value {
    /// The class of a field that is private by its name.
    pub fn class(&self) -> Option<&'static str> {
        let (tag, value) = (self.tag.as_bytes(), self.text.as_slice());
        if value.is_empty() || tag == b"GPSVersionID" {
            return None;
        }
        let device = re!(
            r"^(?:GPS|Location)|(?:SerialNumber|OwnerName|HostComputer|StoreAccount|UserName|LastModifiedBy|LastSavedBy|EncodedBy)$|^(?:FileOwner|Owner|OriginalOwner|Account)$"
        );
        let person = re!(
            r"^(?:Artist|Author|Authors|Creator|XPAuthor|By-line|Photographer|Credit|Copyright|CopyrightNotice|Rights|City|Country|State|Province-State|Sub-location)$"
        );
        if device.is_match(tag) || (!self.media && person.is_match(tag)) {
            return Some("metadata");
        }
        let dated = re!(r"^[0-9]{4}[:-].*[+-][0-9]{2}:?[0-9]{2}$").is_match(value) && re!(r"[0-9]:[0-9]").is_match(value);
        if dated && !re!(r"[+-]00:?00$").is_match(value) {
            return Some("metadata-offset");
        }
        (re!(r"^(?:OffsetTime|TimeZone)").is_match(tag) && re!(r"[1-9]").is_match(value)).then_some("metadata-offset")
    }
}

#[cfg(test)]
mod tests {
    use super::{Value, ended};

    #[test]
    fn a_run_that_broke_off_is_no_answer() {
        let end = "release-check: all files done\n";
        for (code, said, whole) in [
            (Some(0), end.to_string(), true),
            (Some(1), format!("Error: File is empty - /t/none\nError: Unknown file type - /t/3\n{end}"), true),
            (Some(1), format!("Error: Error creating /t/3_x.jpg\n{end}"), false),
            (Some(1), "Error: File is empty - /t/none\n".to_string(), false),
            (None, end.to_string(), false),
        ] {
            assert_eq!(ended(code, said.as_bytes()), whole, "{said}");
        }
    }

    #[test]
    fn fields_private_by_their_name() {
        for (tag, value, media, class) in [
            ("GPSLatitude", "1 deg", false, Some("metadata")),
            ("GPSVersionID", "2.3.0.0", false, None),
            ("CameraSerialNumber", "X1", true, Some("metadata")),
            ("Artist", "A Person", false, Some("metadata")),
            ("Artist", "A Band", true, None),
            ("Artist", "", false, None),
            ("CreateDate", "2026:01:02 10:00:00+02:00", false, Some("metadata-offset")),
            ("CreateDate", "2026:01:02 10:00:00+00:00", false, None),
            ("CreateDate", "2026:01:02 10:00:00", false, None),
            ("OffsetTime", "+02:00", false, Some("metadata-offset")),
            ("OffsetTime", "+00:00", false, None),
            ("Software", "ok 1.0", false, None),
        ] {
            let field = Value { short: String::new(), path: Vec::new(), tag: tag.into(), text: value.into(), media };
            assert_eq!(field.class(), class, "{tag} {value}");
        }
    }
}
