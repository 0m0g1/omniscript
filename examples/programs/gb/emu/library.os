// [emu] examples/programs/gb/emu/library.os: library entries: ids, names, add / remove, load / save, sort, filter. Included by emu.os (textual paste, order matters).
function pathAt(slot: int) => char* {
    return (&LPATH[slot * 260]) as char*;
}

function nameAt(slot: int) => char* {
    return (&LNAME[slot * 48]) as char*;
}

// Game id = 16 hex digits: two 32-bit hashes of the ROM's first 16 KB, mixed with the file size.
// Stored in LID[slot * 20]. Returns false (id left empty) when the file cannot be read.
function idCompute(slot: int) => bool {
    let ok: bool = false;
    let o: int = slot * 20;
    LID[o] = 0 as u8;
    let sz: i64 = 0 as i64;
    let n: int = 0;
    // A zipped game gets the id of the ROM inside, so its saves match the unzipped file.
    if (isZipPath(pathAt(slot))) {
        let zn: u64 = 0;
        let plat: int = -1;
        let rom: u8* = zipRom(pathAt(slot), &zn, &plat);
        if (rom != nullptr) {
            sz = zn as i64;
            n = 16384;
            if (zn < (16384 as u64)) { n = zn as int; }
            CMem.memcpy(IDBUF as void*, rom as void*, n as u64);
            CMem.free(rom as void*);
        }
    } else {
        let f: IO.File;
        if (f.open(pathAt(slot), IO.MODE_READ)) {
            sz = f.size();
            let want: i64 = 16384 as i64;
            if (sz < want) { want = sz; }
            if (want > 0) {
                let got: u64 = f.readBytes(IDBUF as void*, want as u64);
                n = got as int;
            }
            f.close();
        }
    }
    if (n > 0) {
        let h1: u32 = 0x811C9DC5;
        let h2: u32 = 0x1B873593;
        let m1: u32 = 16777619;
        let m2: u32 = 0x2545F491;
        h1 = h1 ^ (sz as u32);
        h2 = h2 + (sz as u32);
        for (let i: int = 0; i < n; i = i + 1) {
            let c: u32 = IDBUF[i] as u32;
            h1 = (h1 ^ c) * m1;
            h2 = (h2 ^ c) * m2;
            h2 = h2 ^ (h2 >> (15 as u32));
        }
        for (let k: int = 0; k < 8; k = k + 1) {
            let sh: u32 = (28 - k * 4) as u32;
            let d1: int = ((h1 >> sh) & (15 as u32)) as int;
            let d2: int = ((h2 >> sh) & (15 as u32)) as int;
            let c1: int = 48 + d1;
            if (d1 > 9) { c1 = 87 + d1; }
            let c2: int = 48 + d2;
            if (d2 > 9) { c2 = 87 + d2; }
            LID[o + k] = c1 as u8;
            LID[o + 8 + k] = c2 as u8;
        }
        LID[o + 16] = 0 as u8;
        ok = true;
    }
    return ok;
}

// <data>/profiles/<current profile>/<sub>/<game id><ext>, for example gameFile(slot, "saves", ".sav", &s).
function gameFile(slot: int, sub: char*, ext: char*, out: Str.String*) => void {
    let c0: int = LID[slot * 20];
    if (c0 == 0) { idCompute(slot); }
    profDirStr(PROF, out);
    out.append("/");
    out.append(sub);
    out.append("/");
    c0 = LID[slot * 20];
    if (c0 == 0) { out.append("unknown"); } else { out.append((&LID[slot * 20]) as char*); }
    out.append(ext);
}

// Same for a two-letter extension such as ".gb" (a = 'g', b = 'b').
function hasExt2(path: char*, a: int, b: int) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 3) {
        let c0: int = path[n - 3];
        let c1: int = path[n - 2];
        let c2: int = path[n - 1];
        r = (c0 == 46 && (c1 | 32) == a && (c2 | 32) == b);
    }
    return r;
}

// True for what a folder scan adds: .gb, .gbc, .gba, .psexe, .psx, .exe (PlayStation programs; checked on load).
function isRomName(path: char*) => bool {
    return hasExt2(path, 103, 98) || hasExt(path, 103, 98, 99) || hasExt(path, 103, 98, 97)
        || isPsexeName(path) || hasExt(path, 112, 115, 120) || hasExt(path, 101, 120, 101) || isN64Path(path)
        || isZipPath(path);
}

function lc(c: int) => int {
    let r: int = c;
    if (c >= 65 && c <= 90) { r = c + 32; }
    return r;
}

function setPlat(slot: int) => void {
    let p: char* = pathAt(slot);
    let v: int = 0;
    if (isPs1Path(p)) { v = 3; }
    else if (isN64Path(p)) { v = 4; }
    else if (hasExt(p, 103, 98, 97)) { v = 2; }
    else if (hasExt(p, 103, 98, 99)) { v = 1; }
    else if (isZipPath(p)) { let z: int = zipPlat(p); if (z > 0) { v = z; } }
    LPLAT[slot] = v;
}

// File name without folder, extension and "(USA)" / "[!]" tags.
function deriveName(slot: int) => void {
    let po: int = slot * 260;
    let no: int = slot * 48;
    let n: int = 0;
    let start: int = 0;
    let dot: int = -1;
    let go: bool = true;
    while (go) {
        let c: int = LPATH[po + n];
        if (c == 0) {
            go = false;
        } else {
            if (c == 92 || c == 47) { start = n + 1; dot = -1; }
            if (c == 46) { dot = n; }
            n = n + 1;
        }
    }
    let stop: int = n;
    if (dot > start) { stop = dot; }
    let cut: int = stop;
    for (let k: int = start; k < stop; k = k + 1) {
        let c: int = LPATH[po + k];
        if (cut == stop && (c == 40 || c == 91) && k > start) { cut = k; }
    }
    let tgo: bool = true;
    while (tgo && cut > start) {
        let tc: int = LPATH[po + cut - 1];
        if (tc == 32) { cut = cut - 1; } else { tgo = false; }
    }
    let m: int = 0;
    while (start + m < cut && m < 46) {
        LNAME[no + m] = LPATH[po + start + m];
        m = m + 1;
    }
    LNAME[no + m] = 0 as u8;
}

// True when the two paths have the same characters (== on two char* only compares addresses).
function samePath(a: char*, b: char*) => bool {
    let i: int = 0;
    while (a[i] != 0 as char && a[i] == b[i]) { i = i + 1; }
    return a[i] == b[i];
}

// Adds a ROM path to the library (or finds it). Returns its slot, -1 when the library is full.
function libAdd(path: char*) => int {
    let found: int = -1;
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        let cur: char* = pathAt(i);
        if (found < 0 && samePath(cur, path)) { found = i; }
    }
    if (found < 0 && LCOUNT < 400) {
        let off: int = LCOUNT * 260;
        let n: int = 0;
        let go: bool = true;
        while (go) {
            let c: int = path[n];
            if (c == 0 || n >= 259) {
                go = false;
            } else {
                LPATH[off + n] = c as u8;
                n = n + 1;
            }
        }
        LPATH[off + n] = 0 as u8;
        LPLAYS[LCOUNT] = 0;
        LSECS[LCOUNT] = 0;
        LLAST[LCOUNT] = 0;
        LFAV[LCOUNT] = 0;
        setPlat(LCOUNT);
        deriveName(LCOUNT);
        idCompute(LCOUNT);
        found = LCOUNT;
        LCOUNT = LCOUNT + 1;
    }
    return found;
}

function libRemove(slot: int) => void {
    for (let i: int = slot; i < LCOUNT - 1; i = i + 1) {
        for (let k: int = 0; k < 260; k = k + 1) { LPATH[i * 260 + k] = LPATH[(i + 1) * 260 + k]; }
        for (let k: int = 0; k < 48; k = k + 1) { LNAME[i * 48 + k] = LNAME[(i + 1) * 48 + k]; }
        LPLAYS[i] = LPLAYS[i + 1];
        LSECS[i] = LSECS[i + 1];
        LLAST[i] = LLAST[i + 1];
        LFAV[i] = LFAV[i + 1];
        LPLAT[i] = LPLAT[i + 1];
        for (let k: int = 0; k < 20; k = k + 1) { LID[i * 20 + k] = LID[(i + 1) * 20 + k]; }
    }
    if (LCOUNT > 0) { LCOUNT = LCOUNT - 1; }
}

function libSave() => void {
    let out: Str.String;
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        out.appendInt(LPLAYS[i]);
        out.append("|");
        out.appendInt(LSECS[i]);
        out.append("|");
        out.appendInt(LLAST[i]);
        out.append("|");
        out.appendInt(LFAV[i]);
        out.append("|");
        out.append((&LID[i * 20]) as char*);
        out.append("|");
        out.append(pathAt(i));
        out.append("\n");
    }
    let f: IO.File;
    if (f.open(LIB_FILE, IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
    settingsSave();
}

// Reads a library file. legacy = the old gb_library.txt format (settings header line, no id field); only the migration uses it.
// Returns false when there is no library file.
function libLoadFrom(file: char*, legacy: bool) => bool {
    let ok: bool = false;
    let n: int = 0;
    LCOUNT = 0;
    let f: IO.File;
    if (f.open(file, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 262144) {
            let got: u64 = f.readBytes(LIBBUF as void*, sz as u64);
            n = got as int;
            ok = true;
        }
        f.close();
    }
    let pos: int = 0;
    while (pos < n) {
        for (let k: int = 0; k < 8; k = k + 1) { NUM[k] = 0; }
        let fld: int = 0;
        let col: int = 0;
        let hdr: bool = false;
        let plen: int = 0;
        let idlen: int = 0;
        let off: int = LCOUNT * 260;
        let ioff: int = LCOUNT * 20;
        let eol: bool = false;
        while (!eol && pos < n) {
            let b: int = LIBBUF[pos];
            pos = pos + 1;
            if (b == 10) {
                eol = true;
            } else if (b != 13) {
                if (col == 0 && b == 35) {
                    hdr = true;
                } else if (hdr || fld < 4) {
                    if (b == 124) {
                        if (fld < 7) { fld = fld + 1; }
                    } else if (b >= 48 && b <= 57) {
                        NUM[fld] = NUM[fld] * 10 + (b - 48);
                    }
                } else if (!legacy && fld == 4) {
                    if (b == 124) {
                        fld = 5;
                    } else if (idlen < 16 && LCOUNT < 400) {
                        LID[ioff + idlen] = b as u8;
                        idlen = idlen + 1;
                    }
                } else {
                    if (plen < 259 && LCOUNT < 400) {
                        LPATH[off + plen] = b as u8;
                        plen = plen + 1;
                    }
                }
                col = col + 1;
            }
        }
        if (hdr) {
            if (legacy) {
                G_PAL = NUM[0] % 4;
                G_MUTE = NUM[1] % 2;
                G_PAD = 1 - (NUM[2] % 2);
                G_SORT = NUM[3] % 3;
                G_FILT = NUM[4] - 1;
                if (G_FILT > 4) { G_FILT = -1; }
            }
        } else if (plen > 0 && LCOUNT < 400) {
            LPATH[off + plen] = 0 as u8;
            if (idlen == 16) { LID[ioff + 16] = 0 as u8; } else { LID[ioff] = 0 as u8; }
            LPLAYS[LCOUNT] = NUM[0];
            LSECS[LCOUNT] = NUM[1];
            LLAST[LCOUNT] = NUM[2];
            LFAV[LCOUNT] = NUM[3] % 2;
            setPlat(LCOUNT);
            deriveName(LCOUNT);
            LCOUNT = LCOUNT + 1;
        }
    }
    // games without a stored id (old files, hand-edited files): work it out from the ROM
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        let c0: int = LID[i * 20];
        if (c0 == 0) { idCompute(i); }
    }
    return ok;
}

// Case-insensitive substring test of the game name.
function nameHas(slot: int, q: char*) => bool {
    let qn: int = 0;
    while (q[qn] != 0 as char) { qn = qn + 1; }
    let no: int = slot * 48;
    let nl: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = LNAME[no + nl];
        if (c == 0) { go = false; } else { nl = nl + 1; }
    }
    let ok: bool = false;
    if (qn == 0) { ok = true; }
    for (let i: int = 0; i + qn <= nl; i = i + 1) {
        let m: bool = true;
        for (let k: int = 0; k < qn; k = k + 1) {
            let a: int = LNAME[no + i + k];
            let b: int = q[k];
            if (lc(a) != lc(b)) { m = false; }
        }
        if (m) { ok = true; }
    }
    return ok;
}

function cmpName(a: int, b: int) => int {
    let ao: int = a * 48;
    let bo: int = b * 48;
    let k: int = 0;
    let r: int = 0;
    let go: bool = true;
    while (go) {
        let ca: int = LNAME[ao + k];
        let cb: int = LNAME[bo + k];
        ca = lc(ca);
        cb = lc(cb);
        if (ca != cb) {
            r = ca - cb;
            go = false;
        } else if (ca == 0) {
            go = false;
        } else {
            k = k + 1;
        }
    }
    return r;
}

// True when slot a should be listed before slot b.
function before(a: int, b: int, mode: int) => bool {
    let r: bool = false;
    if (mode == 1) {
        r = cmpName(a, b) < 0;
    } else if (mode == 2) {
        if (LPLAYS[a] != LPLAYS[b]) { r = LPLAYS[a] > LPLAYS[b]; } else { r = cmpName(a, b) < 0; }
    } else {
        if (LLAST[a] != LLAST[b]) { r = LLAST[a] > LLAST[b]; } else { r = cmpName(a, b) < 0; }
    }
    return r;
}

function rebuildView(q: char*) => void {
    VCOUNT = 0;
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        let ok: bool = true;
        if (G_FILT >= 0 && G_FILT <= 2 && LPLAT[i] != G_FILT) { ok = false; }
        if (G_FILT == 3 && LFAV[i] == 0) { ok = false; }
        if (G_FILT == 4 && LPLAT[i] != 3) { ok = false; }
        if (G_FILT == 5 && LPLAT[i] != 4) { ok = false; }
        if (ok && !nameHas(i, q)) { ok = false; }
        if (ok) {
            VIEW[VCOUNT] = i;
            VCOUNT = VCOUNT + 1;
        }
    }
    for (let i: int = 1; i < VCOUNT; i = i + 1) {
        let j: int = i;
        let go: bool = true;
        while (go && j > 0) {
            let x: int = VIEW[j];
            let y: int = VIEW[j - 1];
            if (before(x, y, G_SORT)) {
                VIEW[j] = y;
                VIEW[j - 1] = x;
                j = j - 1;
            } else {
                go = false;
            }
        }
    }
}

function fmtAgo(last: int, now: int, out: Str.String*) => void {
    if (last <= 0) {
        out.append("never played");
    } else {
        let d: int = now - last;
        if (d < 60) {
            out.append("just now");
        } else if (d < 3600) {
            out.appendInt(d / 60);
            out.append("m ago");
        } else if (d < 86400) {
            out.appendInt(d / 3600);
            out.append("h ago");
        } else {
            out.appendInt(d / 86400);
            out.append("d ago");
        }
    }
}

function fmtDur(s: int, out: Str.String*) => void {
    let h: int = s / 3600;
    let m: int = (s % 3600) / 60;
    if (h > 0) {
        out.appendInt(h);
        out.append("h ");
    }
    out.appendInt(m);
    out.append("m");
}
