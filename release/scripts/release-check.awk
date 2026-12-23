# SPDX-License-Identifier: GPL-3.0-or-later
# release-check.awk - the private-data scan of scripts/release-check.
# Input: records `loc US where US path US line US text`, loc one of tree, history, message,
# tag-message, author, committer, tagger, binary, aur (the PKGBUILD), and metadata or media:
# one metadata value of a binary, `line` its tag, media for audio and video. Variables:
#   tokens  the owner's tokens file, one fixed string per line
#   names   the label map's rows `name<TAB>kind<TAB>map line`: 0 a relabelled name, 1 one that is a
#           hit only before a version, 2 a name kept as it is, which is no hit and covers any
#           relabelled name inside it (`foo` in `foo_viewer`); it never covers a row of tokens
#   home, host, gname, gemail   derived tokens ($HOME, the host name, git's global identity)
#   pubname, publogin   the clone's public name and its noreply login: never tokens; on
#           the tokens list or the label map they fail setup instead
#   pathsf, refsf  every file name the history held, every ref name: a name holding a hit is
#           printed as path#N / ref#N, N its line in that file
#   accept  the `.release-check` accept rows `class<TAB>path<TAB>count`
#   counts  1: print only the counts
# Output: `FAIL|WARN|LIST <class> <place>` per hit, never the text; `ACCEPT-MISMATCH` lines;
# `count <class> <n>` lines; a last line `scan <fail> <warn> <list> <accepted>`.
function isword(ch) { return ch ~ /^[a-z0-9_]$/ }
# add_token(t, cls, st, listed): listed 1 for a row of the tokens file or the map.
function add_token(t, cls, st, listed) {
    t = tolower(t); sub(/\r$/, "", t)
    if (t == "") return
    if (t == tolower(pubname) || t == tolower(publogin)) {    # the public names are never tokens
        if (listed && !pubfail++) { if (!counts) print "FAIL setup the clone's public name or login is on the tokens list or the label map"; fail++ }
        return
    }
    nt++; tok[nt] = t; tcls[nt] = cls; tst[nt] = st
}
# cover(name, first): the kept name covers each place inside it where a relabelled name, tokens
# first..nt, stands: per token the kept name and the offset, read by covered().
function cover(name, first,   i, p, off) {
    name = tolower(name); sub(/\r$/, "", name)
    for (i = first; i <= nt; i++) {
        off = 0
        while ((p = index(substr(name, off + 1), tok[i])) > 0) { off += p; nc[i]++; cname[i, nc[i]] = name; coff[i, nc[i]] = off }
    }
}
# covered(i, low, at): the hit of token i at `at` lies inside a kept name standing there as a word; a
# kept name of six characters or more may run on, as a relabelled one may.
function covered(i, low, at,   j, q, c, l) {
    for (j = 1; j <= nc[i]; j++) {
        c = cname[i, j]; l = length(c); q = at - coff[i, j] + 1
        if (q < 1 || substr(low, q, l) != c) continue
        if (q > 1 && isword(substr(c, 1, 1)) && isword(substr(low, q - 1, 1))) continue
        if (l < 6 && isword(substr(c, l, 1)) && isword(substr(low, q + l, 1))) continue
        return 1
    }
    return 0
}
# hits(text): fills hit[1..nh] with the classes found in text.
function hits(text,   low, i, t, off, rest, p, before, tail, ok, s, m, user) {
    nh = 0; low = tolower(text)
    for (i = 1; i <= nt; i++) {
        t = tok[i]; off = 0; rest = low
        while ((p = index(rest, t)) > 0) {
            before = (off + p > 1) ? substr(low, off + p - 1, 1) : ""
            tail = substr(low, off + p + length(t))
            ok = !(isword(substr(t, 1, 1)) && isword(before))
            if (ok && length(t) < 6 && isword(substr(t, length(t), 1)) && isword(substr(tail, 1, 1))) ok = 0
            if (ok && tst[i] && tail !~ /^ v?[0-9]/) ok = 0
            if (ok && nc[i] && covered(i, low, off + p)) ok = 0
            if (ok) { hit[++nh] = tcls[i]; break }
            off += p; rest = substr(low, off + 1)
        }
    }
    s = text
    while (match(s, /\/(home|Users)\/[A-Za-z0-9._-]+/)) {
        m = substr(s, RSTART, RLENGTH); user = m; sub(/^\/(home|Users)\//, "", user); s = substr(s, RSTART + RLENGTH)
        if (m == home || user ~ /^(user|username|you|me|example|name)$/) continue
        hit[++nh] = "path"; break
    }
    if (text ~ /(~|\$HOME|\$\{HOME\})\/[A-Za-z0-9_][A-Za-z0-9._-]*/) hit[++nh] = "home-path"
    s = text
    while (match(s, /[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z][A-Za-z]+/)) {
        esc = RSTART > 1 && substr(s, RSTART - 1, 1) == "\\"
        m = tolower(substr(s, RSTART, RLENGTH)); s = substr(s, RSTART + RLENGTH)
        # After a backslash the first letter is an escape's (`\n@app.route` in a string literal):
        # dropped, and an empty local part is no address.
        if (esc) { m = substr(m, 2); if (m ~ /^@/) continue }
        # Reserved by RFC 2606 and never a host: example.com/.org/.net, .invalid, .example.
        if (m ~ /noreply/ || m ~ /@example\.(com|org|net)$/ || m ~ /\.(invalid|example)$/ || m ~ /^git@/ || (gemail != "" && m == tolower(gemail))) continue
        hit[++nh] = "mail"; break
    }
    if (text ~ /(^|[^0-9.])(10\.[0-9]+\.[0-9]+\.[0-9]+|192\.168\.[0-9]+\.[0-9]+|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]+\.[0-9]+)([^0-9.]|$)/)
        hit[++nh] = "ip"
    if (text ~ /(^|[^0-9A-Fa-f:])([0-9A-Fa-f][0-9A-Fa-f]:){5}[0-9A-Fa-f][0-9A-Fa-f]([^0-9A-Fa-f:]|$)/)
        hit[++nh] = "mac"
    return nh
}
# field(tag, value, loc): the class of a metadata field that is private by its name.
function field(tag, value, loc) {
    if (value == "" || tag == "GPSVersionID") return ""
    if (tag ~ /^(GPS|Location)/) return "metadata"
    if (tag ~ /(SerialNumber|OwnerName|HostComputer|StoreAccount|UserName|LastModifiedBy|LastSavedBy|EncodedBy)$/ || tag ~ /^(FileOwner|Owner|OriginalOwner|Account)$/) return "metadata"
    if (loc == "metadata" && tag ~ /^(Artist|Author|Authors|Creator|XPAuthor|By-line|Photographer|Credit|Copyright|CopyrightNotice|Rights|City|Country|State|Province-State|Sub-location)$/) return "metadata"
    if (value ~ /^[0-9][0-9][0-9][0-9][:-].*[+-][0-9][0-9]:?[0-9][0-9]$/ && value !~ /[+-]00:?00$/ && value ~ /[0-9]:[0-9]/) return "metadata-offset"
    if (tag ~ /^(OffsetTime|TimeZone)/ && value ~ /[1-9]/) return "metadata-offset"
    return ""
}
function level(cls) { return cls ~ /^(ip|mac|home-path|metadata-offset)$/ ? "WARN" : (cls == "binary" ? "LIST" : "FAIL") }
# record(cls, place, path): one hit, once per class and place; printed in END, after the accept rows.
function record(cls, place, path,   key) {
    key = cls " " place
    if (key in seen) return
    seen[key] = 1; nr++; rc[nr] = cls; rp[nr] = place; rpath[nr] = path
    if (path != "") per[cls SUBSEP path]++
}
function P(path) { return (path in maskp) ? "path#" maskp[path] : path }
function R(ref) { return (ref in maskr) ? "ref#" maskr[ref] : ref }
BEGIN {
    FS = US
    n = 0; while ((getline line < tokens) > 0) { n++; add_token(line, "token:" n, 0, 1) }
    close(tokens)
    first = nt + 1; nk = 0
    while ((getline line < names) > 0) {
        split(line, f, "\t")
        if (f[2] + 0 == 2) kept[++nk] = f[1]; else add_token(f[1], "name:" f[3], f[2] + 0, 1)
    }
    close(names)
    for (i = 1; i <= nk; i++) cover(kept[i], first)
    if (home != "") add_token(home, "home", 0)
    if (host != "") add_token(host, "host", 0)
    if (gname != "") add_token(gname, "git-name", 0)
    if (gemail != "" && tolower(gemail) !~ /noreply/) add_token(gemail, "git-email", 0)
    n = 0
    while ((getline line < pathsf) > 0) {
        n++; if (hits(line)) { maskp[line] = n; for (i = 1; i <= nh; i++) record(hit[i], "path-name path#" n, "") }
    }
    n = 0
    while ((getline line < refsf) > 0) {
        n++; if (hits(line)) { maskr[line] = n; for (i = 1; i <= nh; i++) record(hit[i], "ref-name ref#" n, "") }
    }
    while ((getline line < accept) > 0) { split(line, f, "\t"); na++; ac[na] = f[1]; ap[na] = f[2]; an[na] = f[3] + 0 }
}
{
    loc = $1; where = $2; path = $3; ln = $4
    text = $5; for (i = 6; i <= NF; i++) text = text FS $i
    if (loc == "binary") { record("binary", "binary " where " " P(path), path); next }
    if (loc == "metadata" || loc == "media") {
        # The tag of a free-form comment is the file's own text: numbered when it holds a hit itself.
        c = field(ln, text, loc); t = hits(ln) ? "tag#" NR : ln
        place = "metadata " where " " P(path) ":" t
        if (c != "") record(c, place, path)
        hits(ln " " text); for (i = 1; i <= nh; i++) record(hit[i], place, path)
        next
    }
    if (!hits(text)) next
    if (loc == "tree") { place = "tree " P(path) ":" ln; pp = path }
    else if (loc == "history") { place = "history " where " " P(path) ":" ln; pp = path }
    else if (loc == "message") { place = "message " where ":" ln; pp = "" }
    else if (loc == "tag-message") { place = "tag-message " R(where) ":" ln; pp = "" }
    else if (loc == "aur") { place = "aur PKGBUILD:" ln; pp = "" }
    else { place = loc " " (loc == "tagger" ? R(where) : where); pp = "" }
    for (i = 1; i <= nh; i++) record(hit[i], place, pp)
}
END {
    for (a = 1; a <= na; a++) {
        found = per[ac[a] SUBSEP ap[a]] + 0
        if (found == an[a]) { ok[ac[a] SUBSEP ap[a]] = 1; accepted += found }
        else { mism++; if (!counts) printf "FAIL accept-mismatch %s %s: ruled %d, found %d\n", ac[a], ap[a], an[a], found }
    }
    for (r = 1; r <= nr; r++) {
        if (rpath[r] != "" && ((rc[r] SUBSEP rpath[r]) in ok)) continue
        lv = level(rc[r]); k = rc[r]; sub(/:.*/, "", k); cnt[k]++
        if (lv == "FAIL") fail++; else if (lv == "WARN") warn++; else list++
        if (!counts) print lv, rc[r], rp[r]
    }
    split("token name home host git-name git-email path home-path mail ip mac metadata metadata-offset binary", order, " ")
    for (i = 1; i in order; i++) print "count", order[i], cnt[order[i]] + 0
    print "scan", fail + mism, warn + 0, list + 0, accepted + 0
}
