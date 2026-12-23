# SPDX-License-Identifier: GPL-3.0-or-later
# scrub-history.awk - one text through the history scrub.
# Called by scripts/scrub-history, once per blob, message, set of paths or ref name. Variables:
#   names   rows `name<TAB>label<TAB>rule<TAB>map line`, longest name first; rule 1 for a row
#           flagged `stamp`, 2 for a name that must end where a word ends (the derived
#           home directory), 3 for a name kept as it is with a relabelled one inside it, 0 otherwise
#   mode    text: names, then cited hashes
#           path: names only, a label's spaces as '-', stamp rows never apply
#           left: labels masked, then count what a text pass would still replace (a check)
#   kind    the counts' column: blob, message, name
#   olds    every old commit, full hash, one per line (text)
#   cmap    `old new` per commit rewritten so far (text)
#   fmap    `old new` of another repo's rewrite, or empty (text)
#   counts  file the counts are appended to: `map line<TAB>kind<TAB>n`; kind `kept` for a stamp
#           row's uses without a version, `missed` in left mode
# A name matches where it starts a word; a name under six characters must also end one (a longer
# name may run on, so a plural is replaced too, unless its rule is 2); a stamp row only where one space and a version
# (`v` optional, then a digit) follow. Each match becomes a placeholder first and its label only
# at the end, so a label is never matched again; a kept name goes the same way and comes back as
# written, counted nowhere. A cited hash is a 7 to 40 character lowercase
# hex word that is the prefix of exactly one old commit; it becomes the new hash at the same
# length. A cited commit not rewritten yet, or an ambiguous prefix, exits 3.
function isword(ch) { return ch ~ /^[A-Za-z0-9_]$/ }
function version_follows(s) { return s ~ /^ v?[0-9]/ }
function index_hashes(file, idx,   line, f) {
    while ((getline line < file) > 0) {
        split(line, f, " ")
        idx[substr(f[1], 1, 7)] = idx[substr(f[1], 1, 7)] " " f[1]
    }
    close(file)
}
function resolve(word, idx,   list, n, i, hit, k) {
    n = split(idx[substr(word, 1, 7)], list, " ")
    hit = ""; k = 0
    for (i = 1; i <= n; i++) if (index(list[i], word) == 1) { hit = list[i]; k++ }
    if (k > 1) { printf "scrub-history: cited hash %s is ambiguous\n", word > "/dev/stderr"; exit 3 }
    return hit
}
# names(s): every row's matches replaced by placeholders, counted per row.
function swap_names(s,   i, t, out, rest, p, before, tail, ok) {
    for (i = 1; i <= nn; i++) {
        if (stamp[i] && mode == "path") continue
        t = nm[i]; out = ""; rest = s
        while ((p = index(rest, t)) > 0) {
            before = (p > 1) ? substr(rest, p - 1, 1) : substr(out, length(out), 1)
            tail = substr(rest, p + length(t))
            ok = !(isword(substr(t, 1, 1)) && isword(before))
            if (ok && (length(t) < 6 || rule[i] == 2) && isword(substr(t, length(t), 1)) && isword(substr(tail, 1, 1))) ok = 0
            if (ok && stamp[i] && !version_follows(tail)) { kept[i]++; ok = 0 }
            if (ok) { hits[i]++; out = out substr(rest, 1, p - 1) "\001" i "\002"; rest = tail }
            else { out = out substr(rest, 1, p); rest = substr(rest, p + 1) }
        }
        s = out rest
    }
    return s
}
function swap_hashes(s,   out, w, before, after, old) {
    out = ""
    while (match(s, /[0-9a-f]+/)) {
        w = substr(s, RSTART, RLENGTH)
        # gawk's substr(s, 0, 1) is the first character, not an empty string: test RSTART first
        before = (RSTART > 1) ? substr(s, RSTART - 1, 1) : substr(out, length(out), 1)
        after = substr(s, RSTART + RLENGTH, 1)
        if (RLENGTH >= 7 && RLENGTH <= 40 && !isword(before) && !isword(after)) {
            if ((old = resolve(w, own)) != "") {
                if (!(old in cm)) { printf "scrub-history: %s cites commit %s, not rewritten yet\n", kind, w > "/dev/stderr"; exit 3 }
                w = substr(cm[old], 1, RLENGTH)
            } else if ((old = resolve(w, foreign)) != "") w = substr(fm[old], 1, RLENGTH)
        }
        out = out substr(s, 1, RSTART - 1) w
        s = substr(s, RSTART + RLENGTH)
    }
    return out s
}
function labels(s,   i, lab) {
    while (match(s, /\001[0-9]+\002/)) {
        i = substr(s, RSTART + 1, RLENGTH - 2) + 0
        lab = lb[i]; if (mode == "path" && rule[i] != 3) gsub(/ /, "-", lab)
        s = substr(s, 1, RSTART - 1) lab substr(s, RSTART + RLENGTH)
    }
    return s
}
# mask(s): every label, as written and dashed, hidden before left mode counts names.
function mask(s,   i, t, p) {
    for (i = 1; i <= nl; i++) { t = ml[i]; while ((p = index(s, t)) > 0) s = substr(s, 1, p - 1) "\003" substr(s, p + length(t)) }
    return s
}
BEGIN {
    FS = "\t"
    while ((getline line < names) > 0) {
        split(line, f, "\t"); nn++; nm[nn] = f[1]; lb[nn] = f[2]; rule[nn] = f[3] + 0; stamp[nn] = (rule[nn] == 1); row[nn] = f[4]
        # A kept name is no label to hide: it would hide the start of a longer relabelled name too.
        if (mode == "left" && rule[nn] != 3) { ml[++nl] = f[2]; d = f[2]; if (gsub(/ /, "-", d)) ml[++nl] = d }
    }
    close(names)
    if (mode == "left") {
        # longest label first, so a label inside a longer one is hidden with it
        for (i = 2; i <= nl; i++) { t = ml[i]; for (j = i - 1; j >= 1 && length(ml[j]) < length(t); j--) ml[j + 1] = ml[j]; ml[j + 1] = t }
    }
    if (mode == "text") {
        index_hashes(olds, own)
        while ((getline line < cmap) > 0) { split(line, f, " "); cm[f[1]] = f[2] }
        close(cmap)
        if (fmap != "") {
            index_hashes(fmap, foreign)
            while ((getline line < fmap) > 0) { split(line, f, " "); fm[f[1]] = f[2] }
            close(fmap)
        }
    }
}
/[\001\002\003]/ { printf "scrub-history: a %s holds a control byte the scrub uses as a marker\n", kind > "/dev/stderr"; exit 2 }
mode == "left" { swap_names(mask($0)); next }
{
    s = swap_names($0)
    if (mode == "text") s = swap_hashes(s)
    print labels(s)
}
END {
    for (i = 1; i <= nn; i++) {
        if (rule[i] == 3) continue
        if (mode == "left") { if (hits[i]) printf "%s\tmissed\t%d\n", row[i], hits[i] >> counts; continue }
        if (hits[i]) printf "%s\t%s\t%d\n", row[i], kind, hits[i] >> counts
        if (kept[i]) printf "%s\tkept\t%d\n", row[i], kept[i] >> counts
    }
}
