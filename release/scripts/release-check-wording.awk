# SPDX-License-Identifier: GPL-3.0-or-later
# release-check-wording.awk - release-check's wording check.
#
# A claim is a first-person authorship claim in the owner's ruled forms (2026-12-10, "authorship
# verbs only"):
#   "I" or "i", "I've", "I have", up to one adverb, then wrote, written, built, made, coded,
#     programmed, developed, implemented, created or designed;
#   "my code", "my own code";
#   one of those verbs, then "by me".
# Quotations are blanked before matching: double and curly double quotes, single quotes (a quote
# mark only after a non-letter; an apostrophe inside a word is none), backtick spans; in prose
# (Markdown, text files, commit messages) also fenced blocks and blockquote lines. Prose is read
# a paragraph at a time (a table row, a heading and a list item each start one), so a claim or a
# quotation wrapped over a line break is seen whole; code a line at a time.
#
# Input: release-check's record stream, fields split by US: kind, id, path, line, text. Only the
# HEAD tree's records ("tree") and commit messages ("message") are read, no old version of a file.
# Variables: accept, a file of `path<TAB>count` rows (the wording accept rows of .release-check);
# counts, 1 to print no place.
# Output: `FAIL wording tree <path>:<line>` and `FAIL wording message <commit>:<line>`, never the
# text; `FAIL accept-mismatch wording <path>: ruled N, found M`; a last line
# `wording <fail> <accepted>`. Needs LC_ALL=C: the curly quotes are matched as UTF-8 bytes.

BEGIN {
    FS = US
    LDQ = "\342\200\234"; RDQ = "\342\200\235"; LSQ = "\342\200\230"; RSQ = "\342\200\231"
    B = "(^|[^A-Za-z0-9_])"; E = "([^A-Za-z0-9_]|$)"; S = "[ \t]+"
    VERB = "(wrote|written|built|made|coded|programmed|developed|implemented|created|designed)"
    ADVERB = "((also|just|then|first|once|originally|personally|mostly|actually|initially|partly|entirely|myself)" S ")?"
    CLAIM[1] = B "[Ii](('|" RSQ ")ve|" S "have)?" S ADVERB VERB E
    CLAIM[2] = B "[Mm]y" S "(own" S ")?code" E
    CLAIM[3] = B VERB S "((entirely|solely|all|only)" S ")?by" S "me" E
    # The cheap test a paragraph passes before any quotation is blanked.
    WHO = B "([Ii]|[Mm]y|me)" E
    WORD = "(wrote|written|built|made|coded|programmed|developed|implemented|created|designed|code)"
    QUOTES[1] = "`[^`]*`"
    QUOTES[2] = "\"[^\"]*\""
    QUOTES[3] = LDQ "([^\342]|\342[^\200]|\342\200[^\235])*" RDQ
    QUOTES[4] = "(^|[^A-Za-z0-9])'([^']|[A-Za-z]'[A-Za-z])*'"
    QUOTES[5] = LSQ "[^\342]*" RSQ
    HASHES = "################################################################"
    while ((getline row < accept) > 0) { split(row, f, "\t"); ruled[f[1]] = f[2] + 0 }
    key = ""
}

# A string of n '#', the width of the text it stands in for.
function hashes(n) {
    while (length(HASHES) < n) HASHES = HASHES HASHES
    return substr(HASHES, 1, n)
}

# Every match of re in s blanked; the length of s is kept, so offsets still map to lines.
function blank(s, re,    done) {
    done = ""
    while (match(s, re)) {
        done = done substr(s, 1, RSTART - 1) hashes(RLENGTH)
        s = substr(s, RSTART + RLENGTH)
    }
    return done s
}

function hit(ln) {
    if (ln in seen) return
    seen[ln] = 1
    if (kind == "tree") { per[path]++; hits[++nh] = "tree " path ":" ln; hitpath[nh] = path }
    else { hits[++nh] = "message " id ":" ln; hitpath[nh] = "" }
}

# The paragraph in buf (lines lnum[1..np], starting at offsets at[1..np]) checked and emptied.
function check(    s, q, c, rest, base, pos, i, ln) {
    if (np == 0) return
    if (buf ~ WHO && buf ~ WORD) {
        s = buf
        for (q = 1; q <= 5; q++) s = blank(s, QUOTES[q])
        for (c = 1; c <= 3; c++) {
            rest = s; base = 0
            while (match(rest, CLAIM[c])) {
                pos = base + RSTART
                if (substr(s, pos, 1) !~ /[A-Za-z]/) pos++
                ln = lnum[1]
                for (i = 2; i <= np && at[i] <= pos; i++) ln = lnum[i]
                hit(ln)
                base += RSTART + RLENGTH - 1
                rest = substr(s, base + 1)
            }
        }
    }
    buf = ""; np = 0
}

function append(text, ln) {
    if (np > 0) buf = buf " "
    np++; lnum[np] = ln; at[np] = length(buf) + 1
    buf = buf text
}

function line_in(text, ln) {
    if (!prose) { append(text, ln); check(); return }
    if (text ~ /^[ \t]*(```|~~~)/) { check(); fence = !fence; return }
    if (fence) return
    if (text ~ /^[ \t]*$/ || text ~ /^[ \t]*>/) { check(); return }
    if (text ~ /^[ \t]*[|#]/) { check(); append(text, ln); check(); return }
    if (text ~ /^[ \t]*([-*+]|[0-9]+[.)])[ \t]/) check()
    append(text, ln)
}

$1 != "tree" && $1 != "message" { next }
{
    k = $1 SUBSEP $2 SUBSEP $3
    if (k != key) {
        check()
        key = k; kind = $1; id = $2; path = $3; fence = 0; delete seen
        prose = kind == "message" || path ~ /\.(md|markdown|txt|rst)$/
    }
    text = $5; for (i = 6; i <= NF; i++) text = text FS $i
    line_in(text, $4)
}

END {
    check()
    for (p in ruled) {
        if (per[p] + 0 == ruled[p]) { ok[p] = 1; accepted += ruled[p] }
        else { fail++; if (!counts) printf "FAIL accept-mismatch wording %s: ruled %d, found %d\n", p, ruled[p], per[p] + 0 }
    }
    for (i = 1; i <= nh; i++) {
        if (hitpath[i] != "" && (hitpath[i] in ok)) continue
        fail++
        if (!counts) print "FAIL wording " hits[i]
    }
    print "wording", fail + 0, accepted + 0
}
