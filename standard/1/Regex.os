// standard/1/Regex.os
// Tier 4: small regex engine (no deps). Supports: literals . * + ? ^ $ [abc] [a-z] [^x] [[:digit:]] \d \w \s \D \W \S,
// groups ( ... ), alternation | at any depth, the counted repeats {n} {n,} {n,m} on atoms and groups, and the
// zero-width word assertions \b \B \< \>.
// No captures or back-references. `{` that does not start a valid interval is an ordinary character.
// Matching tracks the SET of positions a sub-pattern can reach (no exponential backtracking), so the match
// returned is the longest one from the leftmost start (POSIX style).
// Usage: Regex.match("^a+b", "aaab") / Regex.find(pat, text, &start, &len).
module CStr = import "standard/1/c/string.os";
module Str = import "standard/1/String.os";
module L = import "standard/1/List.os";

extern "C" fn malloc(size: u64) => void*;
extern "C" fn free(p: void*) => void;

function isWord(c: int) => bool { return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95; }
function isDig(c: int) => bool { return c >= 48 && c <= 57; }
function isSp(c: int) => bool { return c == 32 || (c >= 9 && c <= 13); }

// ---- bracket expressions and POSIX classes ----

// Length of a `[:name:]` item starting at q (counting the `[:` and `:]`), or 0 if q does not start one.
function classLen(q: char*) => u64 {
    let r: u64 = 0;
    if ((q[0] as int) == 91 && (q[1] as int) == 58) {
        let j: u64 = 2;
        while ((q[j] as int) != 0 && !((q[j] as int) == 58 && (q[j + 1] as int) == 93)) j = j + 1;
        if ((q[j] as int) != 0) r = j + 2;
    }
    return r;
}

// true if the n characters at p spell the C string lit
function nameEq(p: char*, n: u64, lit: char*) => bool {
    let ok: bool = (CStr.strlen(lit) == n);
    let k: u64 = 0;
    while (ok && k < n) {
        if ((p[k] as int) != (lit[k] as int)) ok = false;
        k = k + 1;
    }
    return ok;
}

function classKnown(p: char*, n: u64) => bool {
    return nameEq(p, n, "digit") || nameEq(p, n, "alpha") || nameEq(p, n, "alnum") || nameEq(p, n, "upper") ||
           nameEq(p, n, "lower") || nameEq(p, n, "space") || nameEq(p, n, "blank") || nameEq(p, n, "punct") ||
           nameEq(p, n, "xdigit") || nameEq(p, n, "cntrl") || nameEq(p, n, "print") || nameEq(p, n, "graph");
}

function classHas(p: char*, n: u64, c: int) => bool {
    let r: bool = false;
    let alpha: bool = (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
    if (nameEq(p, n, "digit")) r = isDig(c);
    else if (nameEq(p, n, "alpha")) r = alpha;
    else if (nameEq(p, n, "alnum")) r = alpha || isDig(c);
    else if (nameEq(p, n, "upper")) r = c >= 65 && c <= 90;
    else if (nameEq(p, n, "lower")) r = c >= 97 && c <= 122;
    else if (nameEq(p, n, "space")) r = isSp(c);
    else if (nameEq(p, n, "blank")) r = c == 32 || c == 9;
    else if (nameEq(p, n, "punct")) r = (c >= 33 && c <= 47) || (c >= 58 && c <= 64) || (c >= 91 && c <= 96) || (c >= 123 && c <= 126);
    else if (nameEq(p, n, "xdigit")) r = isDig(c) || (c >= 65 && c <= 70) || (c >= 97 && c <= 102);
    else if (nameEq(p, n, "cntrl")) r = (c >= 1 && c < 32) || c == 127;
    else if (nameEq(p, n, "print")) r = c >= 32 && c < 127;
    else if (nameEq(p, n, "graph")) r = c > 32 && c < 127;
    return r;
}

// p points at '['. Returns the length of the whole bracket expression (through the closing ']'), or 0 if unclosed.
// A ']' right after '[' or '[^' is a literal; `[:name:]` items may contain ']' only as their own terminator.
function bracketEnd(p: char*) => u64 {
    let i: u64 = 1;
    if ((p[i] as int) == 94) i = i + 1;
    if ((p[i] as int) == 93) i = i + 1;
    while ((p[i] as int) != 0 && (p[i] as int) != 93) {
        let cl: u64 = classLen((p as u64 + i) as char*);
        if (cl > 0) i = i + cl; else i = i + 1;
    }
    let r: u64 = 0;
    if ((p[i] as int) == 93) r = i + 1;
    return r;
}

// true if every `[:name:]` inside the bracket expression (bl characters long) names a known class
function classesKnown(p: char*, bl: u64) => bool {
    let ok: bool = true;
    let i: u64 = 1;
    while (ok && i < bl) {
        let cl: u64 = classLen((p as u64 + i) as char*);
        if (cl > 0) {
            ok = classKnown((p as u64 + i + 2) as char*, cl - 4);
            i = i + cl;
        } else {
            i = i + 1;
        }
    }
    return ok;
}

// ---- atoms ----

// the letter after a backslash that makes a zero-width word assertion: \b \B \< \>
function isWordAssert(e: int) => bool { return e == 98 || e == 66 || e == 60 || e == 62; }

// Length in pattern chars of one atom starting at p.
function atomLen(p: char*) => u64 {
    let r: u64 = 1;
    if ((p[0] as int) == 92) {
        r = 2;
    } else if ((p[0] as int) == 91) {
        let bl: u64 = bracketEnd(p);
        if (bl > 0) r = bl;
    }
    return r;
}

// Does atom at p match character c?
function atomMatch(p: char*, c: int) => bool {
    if (c == 0) return false;
    let a: int = p[0] as int;
    if (a == 46) return true;
    if (a == 92) {
        let e: int = p[1] as int;
        if (e == 100) return isDig(c);
        if (e == 68) return !isDig(c);
        if (e == 119) return isWord(c);
        if (e == 87) return !isWord(c);
        if (e == 115) return isSp(c);
        if (e == 83) return !isSp(c);
        if (e == 110) return c == 10;
        if (e == 116) return c == 9;
        return c == e;
    }
    if (a == 91 && bracketEnd(p) > 0) {
        let i: u64 = 1;
        let neg: bool = false;
        if ((p[i] as int) == 94) { neg = true; i = i + 1; }
        let hit: bool = false;
        let first: bool = true;
        while ((p[i] as int) != 0 && ((p[i] as int) != 93 || first)) {
            first = false;
            let lo: int = p[i] as int;
            let cl: u64 = classLen((p as u64 + i) as char*);
            if (cl > 0) {
                if (classHas((p as u64 + i + 2) as char*, cl - 4, c)) hit = true;
                i = i + cl;
            } else if ((p[i + 1] as int) == 45 && (p[i + 2] as int) != 93 && (p[i + 2] as int) != 0) {
                let hi: int = p[i + 2] as int;
                if (c >= lo && c <= hi) hit = true;
                i = i + 3;
            } else {
                if (c == lo) hit = true;
                i = i + 1;
            }
        }
        return hit != neg;
    }
    return a == c;
}

// ---- pattern structure ----

// p points at '('. Returns the index of the matching ')', or 0 if the group is not closed.
function groupEnd(p: char*) => u64 {
    let i: u64 = 1;
    let depth: u64 = 1;
    while ((p[i] as int) != 0 && depth > 0) {
        let c: int = p[i] as int;
        if (c == 92) {
            if ((p[i + 1] as int) != 0) i = i + 2; else i = i + 1;
        } else if (c == 91) {
            let bl: u64 = bracketEnd((p as u64 + i) as char*);
            if (bl > 0) i = i + bl; else i = i + 1;
        } else if (c == 40) {
            depth = depth + 1;
            i = i + 1;
        } else if (c == 41) {
            depth = depth - 1;
            i = i + 1;
        } else {
            i = i + 1;
        }
    }
    let r: u64 = 0;
    if (depth == 0) r = i - 1;
    return r;
}

// Index (>= from, <= plen) of the next '|' that is not inside a group or bracket, or plen if there is none.
function nextBar(p: char*, plen: u64, from: u64) => u64 {
    let i: u64 = from;
    let depth: u64 = 0;
    let found: bool = false;
    while (i < plen && !found) {
        let c: int = p[i] as int;
        if (c == 92) {
            i = i + 2;
        } else if (c == 91) {
            let bl: u64 = bracketEnd((p as u64 + i) as char*);
            if (bl > 0) i = i + bl; else i = i + 1;
        } else if (c == 40) {
            depth = depth + 1;
            i = i + 1;
        } else if (c == 41) {
            if (depth > 0) depth = depth - 1;
            i = i + 1;
        } else if (c == 124 && depth == 0) {
            found = true;
        } else {
            i = i + 1;
        }
    }
    if (i > plen) i = plen;
    return i;
}

function countParens(p: char*) => u64 {
    let n: u64 = 0;
    let i: u64 = 0;
    while ((p[i] as int) != 0) {
        if ((p[i] as int) == 40) n = n + 1;
        i = i + 1;
    }
    return n;
}

// p points at '{'. Returns the length of a valid {n}, {n,} or {n,m} (and sets *mn / *mx), or 0 when it is not
// an interval, in which case '{' is an ordinary character.
function parseInterval(p: char*, mn: u64*, mx: u64*) => u64 {
    let res: u64 = 0;
    let i: u64 = 1;
    let a: u64 = 0;
    let digits: u64 = 0;
    while (isDig(p[i] as int)) {
        a = a * 10 + (((p[i] as int) - 48) as u64);
        digits = digits + 1;
        i = i + 1;
    }
    if (digits > 0) {
        if ((p[i] as int) == 125) {
            mn[0] = a;
            mx[0] = a;
            res = i + 1;
        } else if ((p[i] as int) == 44) {
            i = i + 1;
            let b: u64 = 0;
            let bd: u64 = 0;
            while (isDig(p[i] as int)) {
                b = b * 10 + (((p[i] as int) - 48) as u64);
                bd = bd + 1;
                i = i + 1;
            }
            if ((p[i] as int) == 125) {
                mn[0] = a;
                if (bd == 0) mx[0] = 0xFFFFFFFFFFFFFFFF; else mx[0] = b;
                res = i + 1;
            }
        }
    }
    return res;
}

// Length of the quantifier at p (* + ? or {..}), setting its bounds; 0 if p does not start one.
function qLen(p: char*, mn: u64*, mx: u64*) => u64 {
    let c: int = p[0] as int;
    let r: u64 = 0;
    if (c == 42) { mn[0] = 0; mx[0] = 0xFFFFFFFFFFFFFFFF; r = 1; }
    else if (c == 43) { mn[0] = 1; mx[0] = 0xFFFFFFFFFFFFFFFF; r = 1; }
    else if (c == 63) { mn[0] = 0; mx[0] = 1; r = 1; }
    else if (c == 123) { r = parseInterval(p, mn, mx); }
    return r;
}

// ---- position sets ----
// A match is computed over SETS of text positions (one byte per position 0..m, relative to the text start):
// "which positions can this part of the pattern have reached?". That keeps groups and nested quantifiers
// polynomial instead of exponential, and the longest match is simply the highest position in the final set.

struct Ctx {
    t: char* = nullptr;      // text at the current start position
    m1: u64 = 0;             // strlen(t) + 1: the width of every set
    off: u64 = 0;            // index of t within the whole text (for ^)
    total: u64 = 0;          // length of the whole text (for $)
    ws: char* = nullptr;     // scratch memory: a stack of sets
    top: u64 = 0;            // sets in use
}

function zeroSet(s: char*, n: u64) => void {
    let k: u64 = 0;
    while (k < n) { s[k] = 0 as char; k = k + 1; }
}

function copySet(d: char*, s: char*, n: u64) => void {
    let k: u64 = 0;
    while (k < n) { d[k] = s[k]; k = k + 1; }
}

// d |= s. Returns true if d gained at least one position.
function orInto(d: char*, s: char*, n: u64) => bool {
    let added: bool = false;
    let k: u64 = 0;
    while (k < n) {
        if ((s[k] as int) != 0 && (d[k] as int) == 0) { d[k] = 1 as char; added = true; }
        k = k + 1;
    }
    return added;
}

function anySet(s: char*, n: u64) => bool {
    let any: bool = false;
    let k: u64 = 0;
    while (k < n) {
        if ((s[k] as int) != 0) any = true;
        k = k + 1;
    }
    return any;
}

// Takes the next scratch set (zeroed). Callers restore c.top to release what they took.
function grab(c: Ctx*) => char* {
    let s: char* = (c.ws as u64 + c.top * c.m1) as char*;
    c.top = c.top + 1;
    zeroSet(s, c.m1);
    return s;
}

// R |= every position reachable by matching p[0..plen) from any position in S.
// mode 0: p may contain top-level '|'. mode 1: p is a single sequence of items.
function evalPat(p: char*, plen: u64, c: Ctx*, S: char*, R: char*, mode: int) => void {
    let saved: u64 = c.top;
    let m1: u64 = c.m1;
    if (mode == 0) {
        let tmp: char* = grab(c);
        let from: u64 = 0;
        let going: bool = true;
        while (going) {
            let e: u64 = nextBar(p, plen, from);
            zeroSet(tmp, m1);
            evalPat((p as u64 + from) as char*, e - from, c, S, tmp, 1);
            orInto(R, tmp, m1);
            if (e >= plen) going = false; else from = e + 1;
        }
    } else {
        let cur: char* = grab(c);
        let nxt: char* = grab(c);
        copySet(cur, S, m1);
        let i: u64 = 0;
        while (i < plen) {
            let itemTop: u64 = c.top;
            zeroSet(nxt, m1);
            let ch: int = p[i] as int;
            let kind: int = 0;          // 0 atom, 1 group, 2 ^, 3 $, 4 word assertion (\b \B \< \>)
            let ilen: u64 = 1;          // pattern chars taken by the item itself
            let ql: u64 = 0;            // pattern chars taken by its quantifier(s)
            let body: char* = p;
            let blen: u64 = 0;
            if (ch == 94) {
                kind = 2;
            } else if (ch == 36) {
                kind = 3;
            } else if (ch == 92 && isWordAssert(p[i + 1] as int)) {
                kind = 4;
                ilen = 2;
            } else if (ch == 40) {
                let ge: u64 = groupEnd((p as u64 + i) as char*);
                if (ge > 0) {
                    kind = 1;
                    ilen = ge + 1;
                    blen = ge - 1;
                    body = (p as u64 + i + 1) as char*;
                }
            } else {
                ilen = atomLen((p as u64 + i) as char*);
            }

            if (kind == 2 || kind == 3 || kind == 4) {
                let k: u64 = 0;
                while (k < m1) {
                    if ((cur[k] as int) != 0) {
                        if (kind == 2 && c.off + k == 0) nxt[k] = 1 as char;
                        if (kind == 3 && c.off + k == c.total) nxt[k] = 1 as char;
                        if (kind == 4) {
                            // word before / after position k (the text before t counts: off + k > 0)
                            let pw: bool = false;
                            if (c.off + k > 0) {
                                let pc: char* = (c.t as u64 + k - 1) as char*;
                                pw = isWord(pc[0] as int);
                            }
                            let nw: bool = isWord(c.t[k] as int);
                            let w: int = p[i + 1] as int;
                            if (w == 98 && pw != nw) nxt[k] = 1 as char;             // \b
                            if (w == 66 && pw == nw) nxt[k] = 1 as char;             // \B
                            if (w == 60 && !pw && nw) nxt[k] = 1 as char;            // \<
                            if (w == 62 && pw && !nw) nxt[k] = 1 as char;            // \>
                        }
                    }
                    k = k + 1;
                }
            } else {
                let qmin: u64 = 1;
                let qmax: u64 = 1;
                ql = qLen((p as u64 + i + ilen) as char*, &qmin, &qmax);
                if (ql > 0) {
                    // stacked quantifiers (a+*, (x?)+): fold into one pair of bounds
                    let more: bool = true;
                    while (more) {
                        let c2: int = p[i + ilen + ql] as int;
                        if (c2 == 42) { qmin = 0; qmax = 0xFFFFFFFFFFFFFFFF; ql = ql + 1; }
                        else if (c2 == 43) { qmax = 0xFFFFFFFFFFFFFFFF; ql = ql + 1; }
                        else if (c2 == 63) { qmin = 0; ql = ql + 1; }
                        else { more = false; }
                    }
                }
                let res: char* = grab(c);
                let X: char* = grab(c);
                let Y: char* = grab(c);
                copySet(X, cur, m1);
                if (qmin == 0) copySet(res, cur, m1);
                let cnt: u64 = 0;
                let go: bool = true;
                while (go && cnt < qmax) {
                    zeroSet(Y, m1);
                    if (kind == 1) {
                        evalPat(body, blen, c, X, Y, 0);
                    } else {
                        let k2: u64 = 0;
                        while (k2 + 1 < m1) {
                            if ((X[k2] as int) != 0 && atomMatch((p as u64 + i) as char*, c.t[k2] as int)) Y[k2 + 1] = 1 as char;
                            k2 = k2 + 1;
                        }
                    }
                    cnt = cnt + 1;
                    if (cnt >= qmin) {
                        if (!orInto(res, Y, m1)) go = false;      // nothing new: further repeats add nothing either
                    } else {
                        if (!anySet(Y, m1)) go = false;           // dead end before the minimum was reached
                    }
                    copySet(X, Y, m1);
                }
                copySet(nxt, res, m1);
            }
            copySet(cur, nxt, m1);
            c.top = itemTop;
            i = i + ilen + ql;
        }
        orInto(R, cur, m1);
    }
    c.top = saved;
}

// Longest match of pat (any '|' alternatives, groups, repeats) starting exactly at t, as a length, or -1.
// `base` is the start of the whole text (for ^ and $).
function matchAlts(pat: char*, t: char*, base: char*) => i64 {
    let m: u64 = CStr.strlen(t);
    let m1: u64 = m + 1;
    let sets: u64 = 6 * (countParens(pat) + 2) + 4;
    let mem: char* = malloc(sets * m1) as char*;
    let best: i64 = -1;
    if (mem != nullptr) {
        let cx: Ctx;
        cx.t = t;
        cx.m1 = m1;
        cx.off = (t as u64) - (base as u64);
        cx.total = cx.off + m;
        cx.ws = mem;
        cx.top = 0;
        let S: char* = grab(&cx);
        let R: char* = grab(&cx);
        S[0] = 1 as char;
        evalPat(pat, CStr.strlen(pat), &cx, S, R, 0);
        let k: u64 = 0;
        while (k < m1) {
            if ((R[k] as int) != 0) best = k as i64;
            k = k + 1;
        }
        free(mem as void*);
    }
    return best;
}

// true if the whole text matches (anchored both ends)
function matchAll(pat: char*, text: char*) => bool {
    let r: i64 = matchAlts(pat, text, text);
    return r >= 0 && (r as u64) == CStr.strlen(text);
}

// finds first match: sets start index and length
function find(pat: char*, text: char*, start: u64*, len: u64*) => bool {
    let i: u64 = 0;
    let found: bool = false;
    let going: bool = true;
    while (going) {
        let r: i64 = matchAlts(pat, (text as u64 + i) as char*, text);
        if (r >= 0) {
            start[0] = i;
            len[0] = r as u64;
            found = true;
            going = false;
        } else if ((text[i] as int) == 0) {
            going = false;
        } else {
            i = i + 1;
        }
    }
    return found;
}

function test(pat: char*, text: char*) => bool { let s: u64 = 0; let l: u64 = 0; return find(pat, text, &s, &l); }

struct Match {
    start: u64 = 0;
    len: u64 = 0;
}

// true if the pattern is well formed for this engine: no unclosed [...] or (...), no stray ')', no trailing
// backslash, no unknown [:class:], no {n,m} with n > m, and no quantifier with nothing to repeat at the start
// of the pattern, of a group or of an alternative. Empty alternatives (a| , (|a) , ()) are valid.
function validate(pat: char*) => bool {
    let ok: bool = true;
    let i: u64 = 0;
    let depth: u64 = 0;
    let atStart: bool = true;
    while (ok && (pat[i] as int) != 0) {
        let c: int = pat[i] as int;
        if (c == 92) {
            if ((pat[i + 1] as int) == 0) ok = false;
            else { i = i + 2; atStart = false; }
        } else if (c == 91) {
            let bl: u64 = bracketEnd((pat as u64 + i) as char*);
            if (bl == 0) {
                ok = false;
            } else {
                ok = classesKnown((pat as u64 + i) as char*, bl);
                i = i + bl;
                atStart = false;
            }
        } else if (c == 40) {
            depth = depth + 1;
            atStart = true;
            i = i + 1;
        } else if (c == 41) {
            if (depth == 0) ok = false;
            else { depth = depth - 1; atStart = false; i = i + 1; }
        } else if (c == 124) {
            atStart = true;
            i = i + 1;
        } else if (c == 42 || c == 43 || c == 63) {
            if (atStart) ok = false;
            i = i + 1;
        } else if (c == 123) {
            let mn: u64 = 0;
            let mx: u64 = 0;
            let il: u64 = parseInterval((pat as u64 + i) as char*, &mn, &mx);
            if (il == 0) {
                atStart = false;
                i = i + 1;
            } else {
                if (atStart || mn > mx) ok = false;
                i = i + il;
            }
        } else {
            if (c != 94) atStart = false;
            i = i + 1;
        }
    }
    if (ok && depth != 0) ok = false;
    return ok;
}

// Like find(), but starts scanning at index `from` (anchors still refer to the start of text).
function findFrom(pat: char*, text: char*, from: u64, start: u64*, len: u64*) => bool {
    let n: u64 = CStr.strlen(text);
    let i: u64 = from;
    let found: bool = false;
    let go: bool = true;
    while (go && i <= n) {
        let r: i64 = matchAlts(pat, (text as u64 + i) as char*, text);
        if (r >= 0) {
            start[0] = i;
            len[0] = r as u64;
            found = true;
            go = false;
        } else {
            i = i + 1;
        }
    }
    return found;
}

// Appends every non-overlapping match (left to right) to out.
function findAll(pat: char*, text: char*, out: L.List<Match>*) => bool {
    let n: u64 = CStr.strlen(text);
    let pos: u64 = 0;
    let ok: bool = true;
    let go: bool = true;
    while (go && ok && pos <= n) {
        let ms: u64 = 0;
        let ml: u64 = 0;
        if (!findFrom(pat, text, pos, &ms, &ml)) {
            go = false;
        } else {
            let m: Match;
            m.start = ms;
            m.len = ml;
            ok = out.push(m);
            if (ml == 0) pos = ms + 1; else pos = ms + ml;
        }
    }
    return ok;
}

function countMatches(pat: char*, text: char*) => u64 {
    let found: L.List<Match>;
    findAll(pat, text, &found);
    let n: u64 = found.len;
    found.free();
    return n;
}

function replaceImpl(pat: char*, text: char*, repl: char*, all: bool, out: Str.String*) => bool {
    let n: u64 = CStr.strlen(text);
    let pos: u64 = 0;
    let copied: u64 = 0;
    let ok: bool = true;
    let go: bool = true;
    while (go && ok && pos <= n) {
        let rs: u64 = 0;
        let rl: u64 = 0;
        if (!findFrom(pat, text, pos, &rs, &rl)) {
            go = false;
        } else {
            ok = out.appendN((text as u64 + copied) as char*, rs - copied);
            if (ok) ok = out.append(repl);
            copied = rs + rl;
            if (rl == 0) pos = rs + 1; else pos = rs + rl;
            if (!all) go = false;
        }
    }
    if (ok) ok = out.appendN((text as u64 + copied) as char*, n - copied);
    return ok;
}

// Appends text with every match replaced by repl.
function replaceAll(pat: char*, text: char*, repl: char*, out: Str.String*) => bool {
    return replaceImpl(pat, text, repl, true, out);
}

// Appends text with only the first match replaced.
function replaceFirst(pat: char*, text: char*, repl: char*, out: Str.String*) => bool {
    return replaceImpl(pat, text, repl, false, out);
}

// Splits text around non-empty matches. Parts are new Strings: free with Text.freeParts(&out).
function split(pat: char*, text: char*, out: L.List<Str.String>*) => bool {
    let n: u64 = CStr.strlen(text);
    let pos: u64 = 0;
    let copied: u64 = 0;
    let ok: bool = true;
    let go: bool = true;
    while (go && ok && pos <= n) {
        let ss: u64 = 0;
        let sl: u64 = 0;
        if (!findFrom(pat, text, pos, &ss, &sl)) {
            go = false;
        } else if (sl == 0) {
            pos = ss + 1;
        } else {
            let part: Str.String;
            ok = part.appendN((text as u64 + copied) as char*, ss - copied);
            if (ok) ok = out.push(part);
            copied = ss + sl;
            pos = copied;
        }
    }
    if (ok) {
        let last: Str.String;
        ok = last.appendN((text as u64 + copied) as char*, n - copied);
        if (ok) ok = out.push(last);
    }
    return ok;
}

// Backslash-escapes the characters this dialect treats as special: \ . * + ? ^ $ [ ] | ( ) { }
function escapeLiteral(s: char*, out: Str.String*) => bool {
    let ok: bool = true;
    let i: u64 = 0;
    while (ok && (s[i] as int) != 0) {
        let c: int = s[i] as int;
        if (c == 92 || c == 46 || c == 42 || c == 43 || c == 63 || c == 94 || c == 36 || c == 91 || c == 93 || c == 124 || c == 40 || c == 41 || c == 123 || c == 125) {
            ok = out.appendChar(92 as char);
        }
        if (ok) ok = out.appendChar(s[i]);
        i = i + 1;
    }
    return ok;
}
