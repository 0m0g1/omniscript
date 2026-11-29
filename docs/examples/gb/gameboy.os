// docs/examples/gb/gameboy.os
// Game Boy, Game Boy Color and Game Boy Advance emulator application. The core is picked by file extension:
// ".gba" uses gba.os, anything else uses gb.os.
//
// Run:    .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gameboy.os
//         (set ROM_PATH below, pass a ROM as an argument, or type a path in the window and press Enter)
// Build:  .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gameboy.os --make -o gameboy.exe
//         then drop a .gb / .gba file onto gameboy.exe, or run: gameboy.exe game.gba
//
// Library: opens first; recent games, search, platform filter, favourites, sort, last-frame thumbnails (library in gb_library.txt).
// Keys:   Arrows = d-pad, Z = A, X = B, Enter = Start, Backspace = Select, A = L, S = R (GBA)
//         P pause, R reset, Tab (hold) fast-forward, C colour palette (GB), M mute, Esc = back to library / quit
//         Library: Up/Down/PgUp/PgDn select, Enter play, wheel scrolls. On-screen Pad button for mouse/touch play.
// Saves:  GB battery-backed games keep their save RAM in "<rom path>.sav" next to the ROM
//         (MBC3 games with a clock also store the clock and catch up on the real time that passed).
//         GBA games use 128K flash, kept in "<rom path>.sav" the same way.
// Sound:  44.1 kHz stereo through OpenAL (gbsound_al.os). GB: four-channel APU. GBA: Direct Sound only.
// Carts:  GB / GBC: no mapper, MBC1, MBC2, MBC3 (+clock), MBC5, up to 2 MB (GBC mode when header 0x143 bit 7 is set). GBA: up to 32 MB.
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module Str = import "standard/1/String.os";
module Time = import "standard/1/Time.os";
module C = import "standard/1/Canvas.os";
module GB = import "gb.os";
module GBA = import "gba.os";
module UI = import "standard/1/Ui.os";
module SND = import "gbsound_al.os";
module D = import "standard/1/Dialogs.os";
module Fs = import "standard/1/Fs.os";
module L = import "standard/1/List.os";

// ---- settings ----
// Optional ROM to start straight into ("" = show the game library).
let ROM_PATH: char* = "";
let PAD_H: int = 190;         // height of the on-screen pad panel
let BAR_H: int = 52;          // height of one toolbar row in pixels
let ROW_H: int = 106;          // height of one library row
let LIST_Y: int = 104;        // y where the library list starts (two header rows)

let RBUF: u8[2097152];
let SAVEBUF: u8[131072];
let RTCB: u8[16];
let PIX: u8[92160];
let PAL: u8[48];
let FFB: i16[8192];           // fast-forward audio: every 6th stereo sample of the frames run in one tick

function setPal(p: int, s: int, r: int, g: int, b: int) => void {
    let i: int = (p * 4 + s) * 3;
    PAL[i] = r as u8;
    PAL[i + 1] = g as u8;
    PAL[i + 2] = b as u8;
}

// 4 palettes of 4 shades (light to dark): green, grey, pocket, warm.
function initPalettes() => void {
    setPal(0, 0, 0xE0, 0xF8, 0xD0);
    setPal(0, 1, 0x88, 0xC0, 0x70);
    setPal(0, 2, 0x34, 0x68, 0x56);
    setPal(0, 3, 0x08, 0x18, 0x20);
    setPal(1, 0, 0xFF, 0xFF, 0xFF);
    setPal(1, 1, 0xAA, 0xAA, 0xAA);
    setPal(1, 2, 0x55, 0x55, 0x55);
    setPal(1, 3, 0x00, 0x00, 0x00);
    setPal(2, 0, 0xC4, 0xCF, 0xA1);
    setPal(2, 1, 0x8B, 0x95, 0x6D);
    setPal(2, 2, 0x4D, 0x53, 0x3C);
    setPal(2, 3, 0x1F, 0x1F, 0x1F);
    setPal(3, 0, 0xFC, 0xE8, 0xC0);
    setPal(3, 1, 0xD8, 0xA0, 0x60);
    setPal(3, 2, 0x80, 0x50, 0x30);
    setPal(3, 3, 0x20, 0x10, 0x08);
}

function paletteName(p: int) => char* {
    let n: char* = "Palette: green";
    if (p == 1) { n = "Palette: grey"; }
    if (p == 2) { n = "Palette: pocket"; }
    if (p == 3) { n = "Palette: warm"; }
    return n;
}

// True when the path ends in ".gba" (any letter case).
function isGbaPath(path: char*) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 4) {
        let c0: int = path[n - 4];
        let c1: int = path[n - 3];
        let c2: int = path[n - 2];
        let c3: int = path[n - 1];
        // '.' = 46, 'g' = 103, 'b' = 98, 'a' = 97; "| 32" lowercases letters
        r = (c0 == 46 && (c1 | 32) == 103 && (c2 | 32) == 98 && (c3 | 32) == 97);
    }
    return r;
}

// Reads a GB file into RBUF. Returns the byte count, or -1 on failure.
function loadFile(path: char*) => int {
    let f: IO.File;
    let n: int = -1;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 2097152) {
            let got: u64 = f.readBytes(RBUF as void*, sz as u64);
            n = got as int;
        }
        f.close();
    }
    return n;
}

// Reads a GBA file straight into the core's ROM buffer. Returns the byte count, or -1 on failure.
function loadGbaFile(adv: GBA.GameBoyAdvance*, path: char*) => int {
    let f: IO.File;
    let n: int = -1;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 33554432) {
            let got: u64 = f.readBytes(adv.romPtr() as void*, sz as u64);
            n = got as int;
        }
        f.close();
    }
    return n;
}

// Loads the .sav file (if any) into cart RAM and the MBC3 clock, and remembers it as the last saved state.
function loadSave(gb: GB.GameBoy*, path: char*) => void {
    let n: int = gb.ramBytes;
    for (let i: int = 0; i < 131072; i = i + 1) { SAVEBUF[i] = 0 as u8; }
    if (gb.battery && (n > 0 || gb.rtc)) {
        let f: IO.File;
        if (f.open(path, IO.MODE_READ)) {
            let sz: i64 = f.size();
            let want: i64 = n as i64;
            if (sz < want) { want = sz; }
            if (want > 0) { f.readBytes(gb.ramPtr() as void*, want as u64); }
            if (gb.rtc && sz >= ((n + 16) as i64)) {
                f.readBytes(RTCB as void*, 16 as u64);
                let now: int = Time.unixSeconds() as int;
                gb.rtcImport(RTCB, now);
            }
            f.close();
        }
        let p: u8* = gb.ramPtr();
        for (let i: int = 0; i < n; i = i + 1) { SAVEBUF[i] = p[i]; }
    }
}

// Writes the .sav file if cart RAM (or the clock) changed since the last write. force also writes the
// clock of MBC3 games. Returns true when a file was written.
function syncSave(gb: GB.GameBoy*, path: char*, force: bool) => bool {
    let wrote: bool = false;
    let n: int = gb.ramBytes;
    if (gb.battery && (n > 0 || gb.rtc)) {
        let p: u8* = gb.ramPtr();
        let diff: bool = false;
        if (force && gb.rtc) { diff = true; }
        if (gb.rtcDirty) { diff = true; }
        for (let i: int = 0; i < n; i = i + 1) {
            if (p[i] != SAVEBUF[i]) { diff = true; }
        }
        if (diff) {
            let f: IO.File;
            if (f.open(path, IO.MODE_WRITE)) {
                if (n > 0) { f.writeBytes(p as void*, n as u64); }
                if (gb.rtc) {
                    let now: int = Time.unixSeconds() as int;
                    gb.rtcExport(RTCB, now);
                    f.writeBytes(RTCB as void*, 16 as u64);
                }
                f.close();
                for (let i: int = 0; i < n; i = i + 1) { SAVEBUF[i] = p[i]; }
                gb.rtcDirty = false;
                wrote = true;
            }
        }
    }
    return wrote;
}

// Loads a GBA .sav file into the core's flash, if there is one.
function loadGbaSave(adv: GBA.GameBoyAdvance*, path: char*) => void {
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 131072) { sz = 131072; }
        if (sz > 0) { f.readBytes(adv.savePtr() as void*, sz as u64); }
        f.close();
    }
}

// Writes the GBA flash to disk if the game changed it. Returns true when a file was written.
function syncGbaSave(adv: GBA.GameBoyAdvance*, path: char*) => bool {
    let wrote: bool = false;
    if (adv.saveDirty) {
        let f: IO.File;
        if (f.open(path, IO.MODE_WRITE)) {
            f.writeBytes(adv.savePtr() as void*, 131072 as u64);
            f.close();
            adv.saveDirty = false;
            wrote = true;
        }
    }
    return wrote;
}

// Appends every step-th stereo frame of p[0..na) to FFB (after n frames already there). Returns the new count.
function decimate(p: i16*, na: int, step: int, n: int) => int {
    let cnt: int = n;
    for (let j: int = 0; j < na; j = j + step) {
        if (cnt < 4000) {
            FFB[cnt * 2] = p[j * 2];
            FFB[cnt * 2 + 1] = p[j * 2 + 1];
            cnt = cnt + 1;
        }
    }
    return cnt;
}

// GLFW key code for GB joypad index 0 Right, 1 Left, 2 Up, 3 Down, 4 A, 5 B, 6 Select, 7 Start.
function keyCode(idx: int) => int {
    let k: int = 0;
    if (idx == 0) { k = 262; }
    if (idx == 1) { k = 263; }
    if (idx == 2) { k = 265; }
    if (idx == 3) { k = 264; }
    if (idx == 4) { k = 90; }
    if (idx == 5) { k = 88; }
    if (idx == 6) { k = 259; }
    if (idx == 7) { k = 257; }
    return k;
}

// GLFW key code for GBA index 0 A, 1 B, 2 Select, 3 Start, 4 Right, 5 Left, 6 Up, 7 Down, 8 R, 9 L.
function gbaKeyCode(idx: int) => int {
    let k: int = 0;
    if (idx == 0) { k = 90; }
    if (idx == 1) { k = 88; }
    if (idx == 2) { k = 259; }
    if (idx == 3) { k = 257; }
    if (idx == 4) { k = 262; }
    if (idx == 5) { k = 263; }
    if (idx == 6) { k = 265; }
    if (idx == 7) { k = 264; }
    if (idx == 8) { k = 83; }
    if (idx == 9) { k = 65; }
    return k;
}

// Profiles: 0 keeps the old file names; profile N (N >= 1) adds ".p<N+1>" to .sav / .thumb files.
let PROF: int = 0;
let PCOUNT: int = 0;
let PNAME: u8[144];            // 6 profiles x 24 bytes
let PBUF: u8[512];
let LIBNAME: u8[48];
function profSuffix(out: Str.String*) => void {
    if (PROF > 0) {
        out.append(".p");
        out.appendInt(PROF + 1);
    }
}

// Loads a ROM into the matching core. Returns 0 = failed, 1 = GB, 2 = GBA. Sets savePath.
function loadGame(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, path: char*, savePath: Str.String*) => int {
    let kind: int = 0;
    savePath.set(path);
    profSuffix(savePath);
    savePath.append(".sav");
    if (isGbaPath(path)) {
        let n: int = loadGbaFile(adv, path);
        if (n > 0) {
            if (adv.romReady(n)) {
                loadGbaSave(adv, savePath.cstr());
                kind = 2;
            }
        }
    } else {
        let n: int = loadFile(path);
        if (n > 0) {
            if (gb.loadRom(RBUF, n)) {
                // don't carry the previous game's cart RAM over
                let p: u8* = gb.ramPtr();
                for (let i: int = 0; i < gb.ramBytes; i = i + 1) { p[i] = 0 as u8; }
                loadSave(gb, savePath.cstr());
                kind = 1;
            }
        }
    }
    return kind;
}

function flushSave(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, kind: int, path: char*, force: bool) => bool {
    let w: bool = false;
    if (kind == 1) { w = syncSave(gb, path, force); }
    if (kind == 2) { w = syncGbaSave(adv, path); }
    return w;
}

// ================= game library (persisted in gb_library.txt, next to where you launch) =================
// line 1:  #pal|mute|pad|sort|filter+1        other lines:  plays|seconds|lastPlayedUnix|favourite|path
let LIB_FILE: char* = "gb_library.txt";
let LPATH: u8[31200];          // 120 slots x 260 bytes
let LNAME: u8[5760];           // 120 slots x 48 bytes (display name)
let LPLAYS: int[120];
let LSECS: int[120];
let LLAST: int[120];
let LFAV: int[120];
let LPLAT: int[120];           // 0 GB, 1 GBC, 2 GBA
let VIEW: int[120];            // library slots after filter + sort
let NUM: int[8];
let LIBBUF: u8[65536];
let TBUF: u8[153600];
let TEXI: u32[48];             // thumbnail images of the visible rows
let TEXS: int[48];             // which slot each of those images shows (-1 = none)
let LCOUNT: int = 0;
let VCOUNT: int = 0;
let G_PAL: int = 0;
let G_MUTE: int = 0;
let G_PAD: int = 1;
let G_SORT: int = 0;           // 0 recent, 1 A-Z, 2 most played
let G_MOUSE: bool = false;
let G_FILT: int = -1;          // -1 all, 0 GB, 1 GBC, 2 GBA, 3 favourites

function pathAt(slot: int) => char* {
    return (&LPATH[slot * 260]) as char*;
}

function nameAt(slot: int) => char* {
    return (&LNAME[slot * 48]) as char*;
}

function hasExt(path: char*, a: int, b: int, c: int) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 4) {
        let c0: int = path[n - 4];
        let c1: int = path[n - 3];
        let c2: int = path[n - 2];
        let c3: int = path[n - 1];
        r = (c0 == 46 && (c1 | 32) == a && (c2 | 32) == b && (c3 | 32) == c);
    }
    return r;
}

function lc(c: int) => int {
    let r: int = c;
    if (c >= 65 && c <= 90) { r = c + 32; }
    return r;
}

function setPlat(slot: int) => void {
    let p: char* = pathAt(slot);
    let v: int = 0;
    if (hasExt(p, 103, 98, 97)) { v = 2; }
    else if (hasExt(p, 103, 98, 99)) { v = 1; }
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

// Adds a ROM path to the library (or finds it). Returns its slot, -1 when the library is full.
function libAdd(path: char*) => int {
    let found: int = -1;
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        let cur: char* = pathAt(i);
        if (found < 0 && cur == path) { found = i; }
    }
    if (found < 0 && LCOUNT < 120) {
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
    }
    if (LCOUNT > 0) { LCOUNT = LCOUNT - 1; }
}

function libSave() => void {
    let out: Str.String;
    out.append("#");
    out.appendInt(G_PAL);
    out.append("|");
    out.appendInt(G_MUTE);
    out.append("|");
    out.appendInt(1 - G_PAD);
    out.append("|");
    out.appendInt(G_SORT);
    out.append("|");
    out.appendInt(G_FILT + 1);
    out.append("\n");
    for (let i: int = 0; i < LCOUNT; i = i + 1) {
        out.appendInt(LPLAYS[i]);
        out.append("|");
        out.appendInt(LSECS[i]);
        out.append("|");
        out.appendInt(LLAST[i]);
        out.append("|");
        out.appendInt(LFAV[i]);
        out.append("|");
        out.append(pathAt(i));
        out.append("\n");
    }
    let f: IO.File;
    if (f.open(LIB_FILE, IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
}

// Returns false when there is no library file yet.
function libLoad() => bool {
    let ok: bool = false;
    let n: int = 0;
    LCOUNT = 0;
    let f: IO.File;
    if (f.open(LIB_FILE, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 65536) {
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
        let off: int = LCOUNT * 260;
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
                } else {
                    if (plen < 259 && LCOUNT < 120) {
                        LPATH[off + plen] = b as u8;
                        plen = plen + 1;
                    }
                }
                col = col + 1;
            }
        }
        if (hdr) {
            G_PAL = NUM[0] % 4;
            G_MUTE = NUM[1] % 2;
            G_PAD = 1 - (NUM[2] % 2);
            G_SORT = NUM[3] % 3;
            G_FILT = NUM[4] - 1;
            if (G_FILT > 3) { G_FILT = -1; }
        } else if (plen > 0 && LCOUNT < 120) {
            LPATH[off + plen] = 0 as u8;
            LPLAYS[LCOUNT] = NUM[0];
            LSECS[LCOUNT] = NUM[1];
            LLAST[LCOUNT] = NUM[2];
            LFAV[LCOUNT] = NUM[3] % 2;
            setPlat(LCOUNT);
            deriveName(LCOUNT);
            LCOUNT = LCOUNT + 1;
        }
    }
    return ok;
}

// First run only: add the ROMs that earlier versions had hard-coded (only those that exist).
function seedOne(p: char*) => void {
    let f: IO.File;
    if (f.open(p, IO.MODE_READ)) {
        f.close();
        let s: int = libAdd(p);
    }
}

function seedKnown() => void {
    seedOne(r"docs\examples\gb\roms\Legend of Zelda, The - Oracle of Ages (USA, Australia).gbc");
    seedOne(r"docs\examples\gb\roms\Pokemon - Gold Version (USA, Europe) (SGB Enhanced) (GB Compatible).gbc");
    seedOne(r"docs\examples\gb\roms\Pokemon Trading Card Game (USA, Australia) (SGB Enhanced) (GB Compatible).gbc");
    seedOne(r"docs\examples\gb\roms\tobutobugirl\tobutobugirl\tobu.gb");
    seedOne(r"docs\examples\gb\roms\pakupakugb.gb");
    seedOne(r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba");
    seedOne(r"docs\examples\gb\roms\Grand Theft Auto Advance\Grand Theft Auto Advance (USA).gba");
    seedOne(r"docs\examples\gb\roms\Summon Night_ Swordcraft Story\Summon Night - Swordcraft Story (USA).gba");
    seedOne(r"docs\examples\gb\roms\Legend of Zelda, The_ The Minish Cap\Legend of Zelda, The - The Minish Cap (USA).gba");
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

// Thumbnail = the last frame of the game, stored raw RGBA next to the ROM as "<rom>.thumb".
function saveThumb(slot: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => void {
    if (slot >= 0 && kind != 0) {
        let p: u8* = PIX;
        let n: int = 92160;
        if (kind == 2) {
            p = adv.framebuffer();
            n = 153600;
        } else if (gb.cgb) {
            p = gb.framebufferRgba();
        }
        let tp: Str.String;
        tp.set(pathAt(slot));
        profSuffix(&tp);
        tp.append(".thumb");
        let f: IO.File;
        if (f.open(tp.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(p as void*, n as u64);
            f.close();
        }
    }
}

function loadThumb(slot: int, pen: C.Pen2D*) => u32 {
    let id: u32 = 0;
    let tp: Str.String;
    tp.set(pathAt(slot));
    profSuffix(&tp);
    tp.append(".thumb");
    let w: int = 160;
    let h: int = 144;
    let need: int = 92160;
    if (LPLAT[slot] == 2) {
        w = 240;
        h = 160;
        need = 153600;
    }
    let f: IO.File;
    if (f.open(tp.cstr(), IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz == (need as i64)) {
            let got: u64 = f.readBytes(TBUF as void*, sz as u64);
            if (got == (need as u64)) { id = pen.createImage(TBUF, w, h); }
        }
        f.close();
    }
    return id;
}

function clearTex(pen: C.Pen2D*) => void {
    for (let j: int = 0; j < 48; j = j + 1) {
        if (TEXI[j] != 0) { pen.freeImage(TEXI[j]); }
        TEXI[j] = 0;
        TEXS[j] = -1;
    }
}

// Universal button ids: 0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select 7 Start 8 L 9 R. Returns the core's joypad index, -1 if none.
function nativeBit(kind: int, u: int) => int {
    let b: int = -1;
    if (kind == 2) {
        if (u == 0) { b = 4; }
        if (u == 1) { b = 5; }
        if (u == 2) { b = 6; }
        if (u == 3) { b = 7; }
        if (u == 4) { b = 0; }
        if (u == 5) { b = 1; }
        if (u == 6) { b = 2; }
        if (u == 7) { b = 3; }
        if (u == 8) { b = 9; }
        if (u == 9) { b = 8; }
    } else {
        if (u < 8) { b = u; }
    }
    return b;
}

function padBit(kind: int, u: int, n: UI.Node*) => int {
    let m: int = 0;
    if (n.active || (n.hover && G_MOUSE)) {
        let b: int = nativeBit(kind, u);
        if (b >= 0) { m = 1 << b; }
    }
    return m;
}

// Adds every .gba/.gbc/.gb under a folder (up to 3 levels deep). Returns how many were new.
function scanFolder(path: char*, depth: int) => int {
    let added: int = 0;
    let es: L.List<Fs.Entry>;
    if (Fs.scan(path, &es)) {
        let n: int = es.len as int;
        for (let i: int = 0; i < n; i = i + 1) {
            let e: Fs.Entry* = es.ptr(i as u64);
            let nm: char* = e.name.cstr();
            let c0: int = nm[0];
            if (c0 != 46) {
                let full: Str.String;
                full.set(path);
                full.append("/");
                full.append(nm);
                if (e.isDir) {
                    if (depth < 3) { added = added + scanFolder(full.cstr(), depth + 1); }
                } else if (hasExt(nm, 103, 98, 97) || hasExt(nm, 103, 98, 99)) {
                    let was: int = LCOUNT;
                    let sl: int = libAdd(full.cstr());
                    if (LCOUNT > was) { added = added + 1; }
                }
            }
        }
        Fs.freeEntries(&es);
    }
    return added;
}

function profName(i: int) => char* {
    return (&PNAME[i * 24]) as char*;
}

function profSet(i: int, src: char*) => void {
    let n: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = src[n];
        if (c == 0 || n >= 22) {
            go = false;
        } else {
            if (c < 32) { c = 32; }
            PNAME[i * 24 + n] = c as u8;
            n = n + 1;
        }
    }
    PNAME[i * 24 + n] = 0 as u8;
}

function profilesSave() => void {
    let out: Str.String;
    for (let i: int = 0; i < PCOUNT; i = i + 1) {
        out.append(profName(i));
        out.append("\n");
    }
    let f: IO.File;
    if (f.open("gb_profiles.txt", IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
}

function profilesLoad() => void {
    PCOUNT = 0;
    let n: int = 0;
    let f: IO.File;
    if (f.open("gb_profiles.txt", IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 512) {
            let got: u64 = f.readBytes(PBUF as void*, sz as u64);
            n = got as int;
        }
        f.close();
    }
    let pos: int = 0;
    let len: int = 0;
    while (pos < n) {
        let b: int = PBUF[pos];
        pos = pos + 1;
        if (b == 10 || b == 13) {
            if (len > 0 && PCOUNT < 6) {
                PNAME[PCOUNT * 24 + len] = 0 as u8;
                PCOUNT = PCOUNT + 1;
            }
            len = 0;
        } else if (len < 22 && PCOUNT < 6) {
            PNAME[PCOUNT * 24 + len] = b as u8;
            len = len + 1;
        }
    }
    if (len > 0 && PCOUNT < 6) {
        PNAME[PCOUNT * 24 + len] = 0 as u8;
        PCOUNT = PCOUNT + 1;
    }
    if (PCOUNT == 0) {
        profSet(0, "Player 1");
        PCOUNT = 1;
        profilesSave();
    }
}

// Points LIB_FILE at the library file of profile p.
function libFileFor(p: int) => void {
    let t: Str.String;
    t.set("gb_library");
    if (p > 0) {
        t.append("_");
        t.appendInt(p + 1);
    }
    t.append(".txt");
    let sp: char* = t.cstr();
    let n: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = sp[n];
        if (c == 0 || n >= 44) {
            go = false;
        } else {
            LIBNAME[n] = c as u8;
            n = n + 1;
        }
    }
    LIBNAME[n] = 0 as u8;
    LIB_FILE = (&LIBNAME[0]) as char*;
}

// Makes profile p the active one and loads its library. A profile without a library file yet
// starts with the same games as profile 1, with empty play counts and favourites.
function openProfile(p: int) => void {
    PROF = p;
    libFileFor(p);
    if (!libLoad()) {
        if (p == 0) {
            seedKnown();
        } else {
            libFileFor(0);
            libLoad();
            for (let i: int = 0; i < LCOUNT; i = i + 1) {
                LPLAYS[i] = 0;
                LSECS[i] = 0;
                LLAST[i] = 0;
                LFAV[i] = 0;
            }
            libFileFor(p);
        }
        libSave();
    }
}

// A real <button> with the "btn" class. With the patched Ui (button = styled box) CSS reaches it fully;
// with the old Ui it still works, only drawn by the native widget.
function mkBtn(par: UI.Node*, t: char*) => UI.Node* {
    let b: UI.Node* = par.button(t);
    b.setAttr("class", "btn");
    return b;
}

function spacer(par: UI.Node*, w: float, h: float) => void {
    let n: UI.Node* = par.box();
    n.width = w;
    n.height = h;
}

function padBtn(par: UI.Node*, t: char*, w: float, h: float, cls: char*) => UI.Node* {
    let b: UI.Node* = mkBtn(par, t);
    b.width = w;
    b.height = h;
    b.setAttr("class", cls);
    let hi: int = h as int;
    b.setStyle(`line-height: ${hi}px; text-align: center;`);
    return b;
}

function chipOn(n: UI.Node*, on: bool) => void {
    if (on) { n.setAttr("class", "chip on"); } else { n.setAttr("class", "chip"); }
}

function main(argc: int, argv: char**) => int {
    initPalettes();
    Console.println("gameboy.os build: v21 pad fits");
    let gb: GB.GameBoy;
    let adv: GBA.GameBoyAdvance;
    let savePath: Str.String;
    let sub: Str.String;

    profilesLoad();
    let startScreen: int = 0;
    startScreen = 2;
    let startPath: char* = ROM_PATH;
    if (argc > 1) { startPath = argv[1]; }
    let launchSlot: int = -1;
    let startPending: bool = false;
    let sp0: int = startPath[0];
    if (sp0 != 0) { startPending = true; }

    let app: C.Canvas;
    if (!app.init()) { return 2; }
    let win: C.Win* = app.createWindow("Omni Handheld", 800, 620);
    if (win == nullptr) {
        app.quit();
        return 3;
    }

    let ui: UI.Ui;
    ui.init(win);
    ui.addCss(".btn { background-color: #2a2a3d; color: #e8e8f0; border-radius: 10px; border: 1px solid #3d3d57; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }");
    ui.addCss(".btn:hover { background-color: #3a3a58; border-color: #5B7CFA; }");
    ui.addCss(".primary { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
    ui.addCss(".primary:hover { background-color: #6f8cff; }");
    ui.addCss(".mini { background-color: #2a2a3d; color: #e8e8f0; border-radius: 8px; border: 1px solid #3d3d57; padding: 6px 0px; text-align: center; cursor: pointer; }");
    ui.addCss(".mini:hover { background-color: #3a3a58; border-color: #5B7CFA; }");
    ui.addCss("input { background-color: #1b1b27; color: #ffffff; border-radius: 8px; border: 1px solid #3d3d57; }");
    ui.addCss("button:hover { background-color: #3f3f58; }");
    ui.addCss(".gcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 14px; box-shadow: 0px 4px 12px rgba(0,0,0,0.45); cursor: pointer; }");
    ui.addCss(".gcard:hover { background-color: #26263a; }");
    ui.addCss(".pgb { border-color: #4a6a2a; }");
    ui.addCss(".pgbc { border-color: #5a3d8a; }");
    ui.addCss(".pgba { border-color: #2a5a9a; }");
    ui.addCss(".sel { border-color: #8FA8FF; background-color: #22223a; }");
    ui.addCss(".chip { background-color: #1f1f2e; color: #b8b8cc; border-radius: 16px; border: 1px solid #34344c; padding: 6px 16px; text-align: center; cursor: pointer; }");
    ui.addCss(".chip:hover { background-color: #2c2c42; }");
    ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; border-color: #5B7CFA; }");
    ui.addCss(".bar { background-color: #181824; background-image: linear-gradient(180deg, #23233a, #151522); }");
    ui.addCss(".bar2 { background-color: #14141e; background-image: linear-gradient(180deg, #181826, #12121c); }");
    ui.addCss(".gbar { background-color: #181824; background-image: linear-gradient(180deg, #23233a, #151522); }");
    ui.addCss(".padb { background-color: #2b2b44; color: #ffffff; border-radius: 12px; border: 1px solid #4a4a72; padding: 0px; white-space: nowrap; }");
    ui.addCss(".padb:hover { background-color: #36365a; }");
    ui.addCss(".padb:active { background-color: #5B7CFA; }");
    ui.addCss(".abtn { background-color: #8E3B6B; color: #ffffff; border-radius: 38px; border: 2px solid #b05a8c; font-size: 22px; font-weight: bold; padding: 0px; }");
    ui.addCss(".abtn:hover { background-color: #a64a80; }");
    ui.addCss(".abtn:active { background-color: #d9689f; }");
    ui.addCss(".padpanel { background-color: #14141e; background-image: linear-gradient(180deg, #1a1a2a, #0e0e16); }");
    ui.addCss(".pbtn { display: block; background-color: #1b1b27; color: #ffffff; border-radius: 14px; border: 2px solid #34344c; font-size: 20px; margin-bottom: 10px; padding: 14px 0px; text-align: center; cursor: pointer; }");
    ui.addCss(".pbtn:hover { background-color: #2c2c42; border-color: #5B7CFA; }");
    let root: UI.Node* = ui.root();
    root.style("background-color: #111118;");

    // ---------- library screen ----------
    let libScr: UI.Node* = root.box();
    let libTop: UI.Node* = libScr.row();
    libTop.gap = 8.0;
    libTop.padding = 8.0;
    libTop.setAttr("class", "bar");
    let libTitle: UI.Node* = libTop.label("OMNI HANDHELD");
    libTitle.setStyle("font-size: 20px; font-weight: bold; color: #8FA8FF; padding: 6px 14px;");
    let searchIn: UI.Node* = libTop.input();
    searchIn.width = 320.0;
    let spH: UI.Node* = libTop.box();
    spH.grow = 1.0;
    let profBtn: UI.Node* = mkBtn(libTop, "Profile");
    let addB: UI.Node* = mkBtn(libTop, "Add game");
    let scanB: UI.Node* = mkBtn(libTop, "Scan folder");
    addB.setAttr("class", "btn primary");
    let libChips: UI.Node* = libScr.row();
    libChips.gap = 8.0;
    libChips.padding = 8.0;
    libChips.setAttr("class", "bar2");
    let cAll: UI.Node* = mkBtn(libChips, "All");
    let cGb: UI.Node* = mkBtn(libChips, "GB");
    let cGbc: UI.Node* = mkBtn(libChips, "GBC");
    let cGba: UI.Node* = mkBtn(libChips, "GBA");
    let cFav: UI.Node* = mkBtn(libChips, "Fav");
    let spC: UI.Node* = libChips.box();
    spC.grow = 1.0;
    let sortB: UI.Node* = mkBtn(libChips, "Sort: Recent");
    let cntL: UI.Node* = libChips.label("");
    cntL.setStyle("color: #9a9ab0; padding: 6px 10px;");
    let emptyL: UI.Node* = libScr.label("No games here yet. Use Add game or Scan folder, or clear the filter and search.");
    emptyL.setStyle("color: #9a9ab0; font-size: 18px; padding: 40px;");
    let listBox: UI.Node* = libScr.box();
    let gridRows: UI.Node*[6];
    let rowN: UI.Node*[48];
    let favB: UI.Node*[48];
    let rmB: UI.Node*[48];
    let imN: UI.Node*[48];
    let phN: UI.Node*[48];
    let ttlN: UI.Node*[48];
    let chipN: UI.Node*[48];
    let metaN: UI.Node*[48];
    for (let rr: int = 0; rr < 6; rr = rr + 1) {
        let gr: UI.Node* = listBox.row();
        gr.gap = 12.0;
        gr.padding = 6.0;
        gridRows[rr] = gr;
        for (let cc: int = 0; cc < 8; cc = cc + 1) {
            let j: int = rr * 8 + cc;
            let r: UI.Node* = gr.box();
            r.setStyle("width: 190px; height: 222px; padding: 10px;");
            r.setAttr("class", "gcard");
            let th: UI.Node* = r.box();
            th.setStyle("width: 190px; height: 140px; background-color: #23232f; border-radius: 10px; overflow: hidden;");
            let ph: UI.Node* = th.label("");
            ph.setStyle("color: #55556a; font-size: 28px; padding: 50px 60px;");
            let im: UI.Node* = th.newChild("img");
            let tb: UI.Node* = r.box();
            tb.setStyle("height: 26px; overflow: hidden; padding-top: 6px;");
            let tl: UI.Node* = tb.label("");
            tl.setStyle("font-size: 16px; font-weight: bold; color: #ffffff; white-space: nowrap;");
            let mb: UI.Node* = r.box();
            mb.setStyle("height: 22px; overflow: hidden;");
            let meta: UI.Node* = mb.label("");
            meta.setStyle("color: #9a9ab0; white-space: nowrap;");
            let br: UI.Node* = r.row();
            br.gap = 6.0;
            let chip: UI.Node* = br.label("");
            let spc: UI.Node* = br.box();
            spc.grow = 1.0;
            let fb: UI.Node* = mkBtn(br, "Fav");
            fb.width = 56.0;
            let xb: UI.Node* = mkBtn(br, "X");
            xb.width = 34.0;
            xb.setAttr("class", "mini");
            rowN[j] = r;
            favB[j] = fb;
            rmB[j] = xb;
            imN[j] = im;
            phN[j] = ph;
            ttlN[j] = tl;
            chipN[j] = chip;
            metaN[j] = meta;
            TEXI[j] = 0;
            TEXS[j] = -1;
        }
    }

    // ---------- profile screen ----------
    let profScr: UI.Node* = root.box();
    let prRow: UI.Node* = profScr.row();
    let prL: UI.Node* = prRow.box();
    prL.grow = 1.0;
    let prC: UI.Node* = prRow.box();
    prC.width = 440.0;
    let prR: UI.Node* = prRow.box();
    prR.grow = 1.0;
    let prTitle: UI.Node* = prC.label("Who is playing?");
    prTitle.setStyle("font-size: 28px; font-weight: bold; color: #ffffff; padding: 30px 0px 20px 0px;");
    let profBN: UI.Node*[6];
    for (let i: int = 0; i < 6; i = i + 1) {
        let pb: UI.Node* = mkBtn(prC, "");
        pb.width = 440.0;
        pb.height = 56.0;
        pb.setAttr("class", "pbtn");
        profBN[i] = pb;
    }
    let prAdd: UI.Node* = prC.row();
    prAdd.gap = 8.0;
    prAdd.padding = 4.0;
    let nameIn: UI.Node* = prAdd.input();
    nameIn.width = 300.0;
    let addPB: UI.Node* = mkBtn(prAdd, "Add profile");
    let prHint: UI.Node* = prC.label("A new profile starts with the same games, empty stats and its own saves.");
    prHint.setStyle("color: #9a9ab0; padding: 10px 4px;");

    // ---------- game screen ----------
    let gameScr: UI.Node* = root.box();
    let gBar: UI.Node* = gameScr.row();
    gBar.gap = 6.0;
    gBar.padding = 8.0;
    gBar.setAttr("class", "gbar");
    let backB: UI.Node* = mkBtn(gBar, "< Library");
    let gTitle: UI.Node* = gBar.label("");
    gTitle.grow = 1.0;
    gTitle.setStyle("font-size: 18px; font-weight: bold; color: #ffffff; padding: 6px 10px; min-width: 0px; overflow: hidden; white-space: nowrap;");
    let pauseB: UI.Node* = mkBtn(gBar, "Pause");
    let resetB: UI.Node* = mkBtn(gBar, "Reset");
    let muteB: UI.Node* = mkBtn(gBar, "Mute");
    let fastB: UI.Node* = mkBtn(gBar, "Fast");
    let palB: UI.Node* = mkBtn(gBar, "Colour");
    let padB: UI.Node* = mkBtn(gBar, "Pad");
    let gMid: UI.Node* = gameScr.box();
    gMid.height = 400.0;
    let padRow: UI.Node* = gameScr.row();
    padRow.gap = 8.0;
    padRow.padding = 8.0;
    padRow.height = 170.0;
    padRow.setAttr("class", "padpanel");
    // left: d-pad
    let dpad: UI.Node* = padRow.box();
    dpad.width = 200.0;
    let dr1: UI.Node* = dpad.row();
    dr1.padding = 2.0;
    dr1.gap = 6.0;
    spacer(dr1, 62.0, 50.0);
    let pU: UI.Node* = padBtn(dr1, "^", 62.0, 50.0, "padb");
    let dr2: UI.Node* = dpad.row();
    dr2.padding = 2.0;
    dr2.gap = 6.0;
    let pL: UI.Node* = padBtn(dr2, "<", 62.0, 50.0, "padb");
    spacer(dr2, 62.0, 50.0);
    let pR: UI.Node* = padBtn(dr2, ">", 62.0, 50.0, "padb");
    let dr3: UI.Node* = dpad.row();
    dr3.padding = 2.0;
    dr3.gap = 6.0;
    spacer(dr3, 62.0, 50.0);
    let pD: UI.Node* = padBtn(dr3, "v", 62.0, 50.0, "padb");
    let spA: UI.Node* = padRow.box();
    spA.grow = 1.0;
    // centre: shoulder buttons (GBA), then Select / Start
    let mid: UI.Node* = padRow.box();
    mid.width = 230.0;
    let mr1: UI.Node* = mid.row();
    mr1.padding = 2.0;
    mr1.gap = 10.0;
    let pLs: UI.Node* = padBtn(mr1, "L", 110.0, 40.0, "padb");
    let pRs: UI.Node* = padBtn(mr1, "R", 110.0, 40.0, "padb");
    spacer(mid, 10.0, 44.0);
    let mr2: UI.Node* = mid.row();
    mr2.padding = 2.0;
    mr2.gap = 10.0;
    let pSel: UI.Node* = padBtn(mr2, "Select", 110.0, 40.0, "padb");
    let pSta: UI.Node* = padBtn(mr2, "Start", 110.0, 40.0, "padb");
    let spB: UI.Node* = padRow.box();
    spB.grow = 1.0;
    // right: B (lower left) and A (upper right), round
    let rbox: UI.Node* = padRow.box();
    rbox.width = 190.0;
    let rr1: UI.Node* = rbox.row();
    rr1.padding = 2.0;
    rr1.gap = 10.0;
    spacer(rr1, 86.0, 76.0);
    let pA: UI.Node* = padBtn(rr1, "A", 76.0, 76.0, "abtn");
    let rr2: UI.Node* = rbox.row();
    rr2.padding = 2.0;
    rr2.gap = 10.0;
    let pB: UI.Node* = padBtn(rr2, "B", 76.0, 76.0, "abtn");
    gameScr.setAttr("hidden", "hidden");
    padRow.setAttr("hidden", "hidden");
    if (startScreen == 2) { libScr.setAttr("hidden", "hidden"); } else { profScr.setAttr("hidden", "hidden"); }

    let snd: SND.PcmOut;
    let sndOk: bool = snd.open(44100);
    let screen: int = startScreen;           // 0 library, 1 game, 2 profiles
    let kind: int = 0;             // 0 none, 1 GB/GBC, 2 GBA
    let curSlot: int = -1;
    let mute: bool = (G_MUTE != 0);
    let paused: bool = false;
    let fastOn: bool = false;
    let padOn: bool = (G_PAD != 0);
    let pal: int = G_PAL;
    let prevKeys: int = 0;
    let img: u32 = 0;
    let acc: double = 0.0;
    let rtcAcc: double = 0.0;
    let saveAcc: double = 0.0;
    let playAcc: double = 0.0;
    let thumbAcc: double = 0.0;
    let toastTxt: char* = "";
    let toastT: double = 0.0;
    let top: int = 0;
    let sel: int = 0;
    let viewDirty: bool = true;
    let profDirty: bool = true;
    let rebind: bool = true;
    let lastNvis: int = -1;
    let lastCols: int = -1;
    let lastSel: int = -1;
    let lastMid: int = -1;
    let last: u64 = Time.monotonicNs();
    let frameS: double = 0.0167427;          // same frame time on both machines
    if (mute) { muteB.setText("Unmute"); }
    if (padOn) { padB.setText("Pad: on"); }

    while (app.frame()) {
        if (win.isOpen) {
            ui.frame();
            let pen: C.Pen2D* = win.context2d();
            let now: u64 = Time.monotonicNs();
            let dt: double = ((now - last) as double) / 1000000000.0;
            last = now;
            if (dt > 0.1) { dt = 0.1; }
            let nowS: int = Time.unixSeconds() as int;
            let wW: int = win.width();
            let wH: int = win.height();
            let goLib: bool = false;

            if (startPending && screen == 0) {
                startPending = false;
                launchSlot = libAdd(startPath);
                libSave();
            }

            // ---- start a game ----
            if (launchSlot >= 0 && screen == 0) {
                kind = loadGame(&gb, &adv, pathAt(launchSlot), &savePath);
                if (kind != 0) {
                    curSlot = launchSlot;
                    LPLAYS[curSlot] = LPLAYS[curSlot] + 1;
                    LLAST[curSlot] = nowS;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    prevKeys = 0;
                    paused = false;
                    pauseB.setText("Pause");
                    acc = 0.0;
                    playAcc = 0.0;
                    thumbAcc = 0.0;
                    saveAcc = 0.0;
                    if (img != 0) { pen.freeImage(img); img = 0; }
                    gTitle.setText(nameAt(curSlot));
                    win.setTitle(nameAt(curSlot));
                    libScr.setAttr("hidden", "hidden");
                    gameScr.removeAttr("hidden");
                    if (padOn) { padRow.removeAttr("hidden"); } else { padRow.setAttr("hidden", "hidden"); }
                    if (kind == 2) {
                        pLs.removeAttr("hidden");
                        pRs.removeAttr("hidden");
                    } else {
                        pLs.setAttr("hidden", "hidden");
                        pRs.setAttr("hidden", "hidden");
                    }
                    screen = 1;
                } else {
                    toastTxt = "Could not load that ROM";
                    toastT = 3.0;
                }
                launchSlot = -1;
            }

            if (screen == 2) {
                // ================= PROFILES =================
                if (win.keyPressed(256)) { win.close(); }
                if (profDirty) {
                    for (let i: int = 0; i < 6; i = i + 1) {
                        let pb: UI.Node* = profBN[i];
                        if (i < PCOUNT) {
                            pb.setText(profName(i));
                            pb.removeAttr("hidden");
                        } else {
                            pb.setAttr("hidden", "hidden");
                        }
                    }
                    profDirty = false;
                }
                let chosen: int = -1;
                for (let i: int = 0; i < PCOUNT; i = i + 1) {
                    let pb: UI.Node* = profBN[i];
                    if (pb.clicked) { chosen = i; }
                }
                if (addPB.clicked || nameIn.submitted) {
                    if (PCOUNT < 6) {
                        let nv: char* = nameIn.getValue();
                        let nc: int = nv[0];
                        if (nc == 0) {
                            sub.clear();
                            sub.append("Player ");
                            sub.appendInt(PCOUNT + 1);
                            profSet(PCOUNT, sub.cstr());
                        } else {
                            profSet(PCOUNT, nv);
                        }
                        PCOUNT = PCOUNT + 1;
                        profilesSave();
                        nameIn.setValue("");
                        profDirty = true;
                    } else {
                        toastTxt = "Up to 6 profiles";
                        toastT = 2.5;
                    }
                }
                if (chosen >= 0) {
                    openProfile(chosen);
                    mute = (G_MUTE != 0);
                    pal = G_PAL;
                    padOn = (G_PAD != 0);
                    if (mute) { muteB.setText("Unmute"); } else { muteB.setText("Mute"); }
                    if (padOn) { padB.setText("Pad: on"); } else { padB.setText("Pad"); }
                    clearTex(pen);
                    searchIn.setValue("");
                    profScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    screen = 0;
                    top = 0;
                    sel = 0;
                    lastSel = -1;
                    viewDirty = true;
                    rebind = true;
                }
            } else if (screen == 0) {
                // ================= LIBRARY =================
                let typing: bool = searchIn.focus;
                if (win.keyPressed(256)) { win.close(); }

                if (profBtn.clicked) {
                    libSave();
                    screen = 2;
                    profDirty = true;
                    libScr.setAttr("hidden", "hidden");
                    profScr.removeAttr("hidden");
                }
                if (cAll.clicked) { G_FILT = -1; viewDirty = true; }
                if (cGb.clicked) { G_FILT = 0; viewDirty = true; }
                if (cGbc.clicked) { G_FILT = 1; viewDirty = true; }
                if (cGba.clicked) { G_FILT = 2; viewDirty = true; }
                if (cFav.clicked) { G_FILT = 3; viewDirty = true; }
                if (sortB.clicked) { G_SORT = (G_SORT + 1) % 3; viewDirty = true; }
                if (searchIn.changed) { viewDirty = true; }

                if (addB.clicked) {
                    let pick: char* = D.openFile("Open ROM", "Game Boy ROMs", "*.gb;*.gbc;*.gba");
                    let pc: int = pick[0];
                    if (pc != 0) {
                        launchSlot = libAdd(pick);
                        libSave();
                        if (launchSlot < 0) { toastTxt = "Library is full (120 games)"; toastT = 3.0; }
                    }
                }
                if (scanB.clicked) {
                    let fold: char* = D.pickFolder("Choose your ROM folder");
                    let fc: int = fold[0];
                    if (fc != 0) {
                        let cnt: int = scanFolder(fold, 0);
                        libSave();
                        viewDirty = true;
                        toastTxt = `Added ${cnt} games`;
                        toastT = 3.0;
                    }
                }
                if (viewDirty) {
                    rebuildView(searchIn.getValue());
                    chipOn(cAll, G_FILT == -1);
                    chipOn(cGb, G_FILT == 0);
                    chipOn(cGbc, G_FILT == 1);
                    chipOn(cGba, G_FILT == 2);
                    chipOn(cFav, G_FILT == 3);
                    let t5: char* = "Sort: Recent";
                    if (G_SORT == 1) { t5 = "Sort: A-Z"; }
                    if (G_SORT == 2) { t5 = "Sort: Most played"; }
                    sortB.setText(t5);
                    if (VCOUNT == 0) { emptyL.removeAttr("hidden"); } else { emptyL.setAttr("hidden", "hidden"); }
                    cntL.setText(`${VCOUNT} / ${LCOUNT} games   |   Enter = play`);
                    sub.clear();
                    sub.append("Profile: ");
                    sub.append(profName(PROF));
                    profBtn.setText(sub.cstr());
                    top = 0;
                    sel = 0;
                    rebind = true;
                    viewDirty = false;
                    libSave();
                }

                let cols: int = (wW - 12) / 226;
                if (cols > 8) { cols = 8; }
                if (cols < 1) { cols = 1; }
                let rowsVis: int = (wH - LIST_Y) / 258;
                if (rowsVis > 6) { rowsVis = 6; }
                if (rowsVis < 1) { rowsVis = 1; }
                if (cols != lastCols || rowsVis != lastNvis) { lastCols = cols; lastNvis = rowsVis; rebind = true; }
                let nvis: int = cols * rowsVis;
                let totRows: int = (VCOUNT + cols - 1) / cols;
                let maxTop: int = totRows - rowsVis;
                if (maxTop < 0) { maxTop = 0; }

                if (!typing && VCOUNT > 0) {
                    if (win.keyPressed(262)) { sel = sel + 1; }
                    if (win.keyPressed(263)) { sel = sel - 1; }
                    if (win.keyPressed(264)) { sel = sel + cols; }
                    if (win.keyPressed(265)) { sel = sel - cols; }
                    if (win.keyPressed(267)) { sel = sel + nvis; }
                    if (win.keyPressed(266)) { sel = sel - nvis; }
                    if (sel < 0) { sel = 0; }
                    if (sel > VCOUNT - 1) { sel = VCOUNT - 1; }
                    if (win.keyPressed(257)) { launchSlot = VIEW[sel]; }
                }
                let selRow: int = sel / cols;
                if (selRow < top) { top = selRow; rebind = true; }
                if (selRow > top + rowsVis - 1) { top = selRow - rowsVis + 1; rebind = true; }
                let wy: float = win.wheelY();
                if (wy > 0.0 && top > 0) { top = top - 1; rebind = true; }
                if (wy < 0.0 && top < maxTop) { top = top + 1; rebind = true; }
                if (top > maxTop) { top = maxTop; rebind = true; }
                if (top < 0) { top = 0; }
                if (sel < top * cols) { sel = top * cols; }
                if (sel > (top + rowsVis) * cols - 1) { sel = (top + rowsVis) * cols - 1; }
                if (sel > VCOUNT - 1) { sel = VCOUNT - 1; }
                if (sel < 0) { sel = 0; }

                // clicks on cards
                let acted: bool = false;
                for (let rr: int = 0; rr < rowsVis; rr = rr + 1) {
                    for (let cc: int = 0; cc < cols; cc = cc + 1) {
                        let pj: int = rr * 8 + cc;
                        let idx: int = (top + rr) * cols + cc;
                        if (idx < VCOUNT && !acted) {
                            let r: UI.Node* = rowN[pj];
                            let fb: UI.Node* = favB[pj];
                            let xb: UI.Node* = rmB[pj];
                            let slot: int = VIEW[idx];
                            if (fb.clicked) {
                                LFAV[slot] = 1 - LFAV[slot];
                                libSave();
                                acted = true;
                                if (G_FILT == 3) { viewDirty = true; } else { rebind = true; }
                            } else if (xb.clicked) {
                                libRemove(slot);
                                libSave();
                                acted = true;
                                viewDirty = true;
                                toastTxt = "Removed from library (file kept)";
                                toastT = 2.5;
                            } else if (r.clicked) {
                                sel = idx;
                                launchSlot = slot;
                                acted = true;
                            }
                        }
                    }
                }

                if (rebind || sel != lastSel) {
                    for (let rr: int = 0; rr < 6; rr = rr + 1) {
                        let gr: UI.Node* = gridRows[rr];
                        let anyv: bool = false;
                        for (let cc: int = 0; cc < 8; cc = cc + 1) {
                            let j: int = rr * 8 + cc;
                            let r: UI.Node* = rowN[j];
                            let idx: int = (top + rr) * cols + cc;
                            if (rr < rowsVis && cc < cols && idx < VCOUNT) {
                                anyv = true;
                                let slot: int = VIEW[idx];
                                let plat: int = LPLAT[slot];
                                r.removeAttr("hidden");
                                let cls: char* = "gcard pgb";
                                if (plat == 1) { cls = "gcard pgbc"; }
                                if (plat == 2) { cls = "gcard pgba"; }
                                if (idx == sel) {
                                    if (plat == 0) { cls = "gcard pgb sel"; }
                                    if (plat == 1) { cls = "gcard pgbc sel"; }
                                    if (plat == 2) { cls = "gcard pgba sel"; }
                                }
                                r.setAttr("class", cls);
                                let fb: UI.Node* = favB[j];
                                if (LFAV[slot] != 0) { fb.setText("Fav*"); fb.setAttr("class", "mini on"); } else { fb.setText("Fav"); fb.setAttr("class", "mini"); }
                                let tl: UI.Node* = ttlN[j];
                                tl.setText(nameAt(slot));
                                let chip: UI.Node* = chipN[j];
                                let pn: char* = "GB";
                                let cs: char* = "background-color: #7A9A3A; color: #ffffff; padding: 4px 10px; border-radius: 8px;";
                                if (plat == 1) { pn = "GBC"; cs = "background-color: #8E5BD8; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                if (plat == 2) { pn = "GBA"; cs = "background-color: #2F7BD9; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                chip.setText(pn);
                                chip.setStyle(cs);
                                sub.clear();
                                fmtAgo(LLAST[slot], nowS, &sub);
                                sub.append(" | ");
                                fmtDur(LSECS[slot], &sub);
                                let mt: UI.Node* = metaN[j];
                                mt.setText(sub.cstr());
                                if (TEXS[j] != slot) {
                                    if (TEXI[j] != 0) { pen.freeImage(TEXI[j]); }
                                    TEXI[j] = loadThumb(slot, pen);
                                    TEXS[j] = slot;
                                }
                                let im: UI.Node* = imN[j];
                                let ph: UI.Node* = phN[j];
                                if (TEXI[j] != 0) {
                                    let ist: char* = "width: 154px; height: 140px; margin-left: 18px;";
                                    let iw: int = 154;
                                    let ih: int = 140;
                                    if (plat == 2) { iw = 190; ih = 127; ist = "width: 190px; height: 127px; margin-top: 7px;"; }
                                    im.imgId = TEXI[j];
                                    im.imgW = iw;
                                    im.imgH = ih;
                                    im.setStyle(ist);
                                    im.markStyle();
                                    im.removeAttr("hidden");
                                    ph.setAttr("hidden", "hidden");
                                } else {
                                    ph.setText(pn);
                                    ph.removeAttr("hidden");
                                    im.setAttr("hidden", "hidden");
                                }
                            } else {
                                r.setAttr("hidden", "hidden");
                            }
                        }
                        if (anyv) { gr.removeAttr("hidden"); } else { gr.setAttr("hidden", "hidden"); }
                    }
                    lastSel = sel;
                    rebind = false;
                }
            } else {
                // ================= GAME =================
                if (win.keyPressed(256) || backB.clicked) { goLib = true; }

                if (pauseB.clicked || win.keyPressed(80)) {
                    paused = !paused;
                    if (paused) { pauseB.setText("Resume"); } else { pauseB.setText("Pause"); }
                    if (paused) {
                        flushSave(&gb, &adv, kind, savePath.cstr(), false);
                    }
                }
                if (resetB.clicked || win.keyPressed(82)) {
                    if (kind == 2) {
                        adv.reset();
                    } else {
                        syncSave(&gb, savePath.cstr(), false);
                        gb.reset();
                        if (gb.battery && gb.ramBytes > 0) {
                            let rp: u8* = gb.ramPtr();
                            for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp[i] = SAVEBUF[i]; }
                        }
                    }
                    prevKeys = 0;
                }
                if (muteB.clicked || win.keyPressed(77)) {
                    mute = !mute;
                    if (mute) { muteB.setText("Unmute"); G_MUTE = 1; } else { muteB.setText("Mute"); G_MUTE = 0; }
                }
                if (fastB.clicked) {
                    fastOn = !fastOn;
                    if (fastOn) { fastB.setText("Normal"); } else { fastB.setText("Fast"); }
                }
                if (palB.clicked || win.keyPressed(67)) {
                    pal = (pal + 1) % 4;
                    G_PAL = pal;
                }
                if (padB.clicked) {
                    padOn = !padOn;
                    if (padOn) {
                        padB.setText("Pad: on");
                        padRow.removeAttr("hidden");
                        G_PAD = 1;
                    } else {
                        padB.setText("Pad");
                        padRow.setAttr("hidden", "hidden");
                        G_PAD = 0;
                    }
                }

                // picture size: largest fit between the toolbar and the pad
                let padH: int = 0;
                if (padOn) { padH = PAD_H; }
                let midH: int = wH - BAR_H - padH;
                if (midH < 40) { midH = 40; }
                if (midH != lastMid) {
                    lastMid = midH;
                    gMid.height = midH as float;
                    gMid.dirty();
                }
                let scrW: int = 160;
                let scrH: int = 144;
                if (kind == 2) { scrW = 240; scrH = 160; }
                let areaW: float = wW as float;
                let areaH: float = midH as float;
                let sc: float = areaW / (scrW as float);
                let scY: float = areaH / (scrH as float);
                if (scY < sc) { sc = scY; }
                let w: float = (scrW as float) * sc;
                let h: float = (scrH as float) * sc;
                let ox: float = (areaW - w) / 2.0;
                let oy: float = (BAR_H as float) + (areaH - h) / 2.0;

                if (kind == 2 && win.keyPressed(68)) { adv.dumpOam(); }
                if (kind == 2 && win.keyPressed(75)) { adv.dumpState(); }
                if (kind == 2 && win.keyPressed(73)) { Console.print("last missing swi: "); Console.print(adv.lastSwi); Console.print("  missed calls: "); Console.println(adv.swiMiss); }
                let nkeys: int = 8;
                if (kind == 2) { nkeys = 10; }
                let cur: int = 0;
                for (let i: int = 0; i < nkeys; i = i + 1) {
                    let code: int = keyCode(i);
                    if (kind == 2) { code = gbaKeyCode(i); }
                    if (win.keyDown(code)) { cur = cur | (1 << i); }
                }
                G_MOUSE = win.mouseDown();
                if (padOn) {
                    cur = cur | padBit(kind, 0, pR) | padBit(kind, 1, pL) | padBit(kind, 2, pU) | padBit(kind, 3, pD);
                    cur = cur | padBit(kind, 4, pA) | padBit(kind, 5, pB) | padBit(kind, 6, pSel) | padBit(kind, 7, pSta);
                    cur = cur | padBit(kind, 8, pLs) | padBit(kind, 9, pRs);
                }
                for (let i: int = 0; i < nkeys; i = i + 1) {
                    let m: int = 1 << i;
                    if ((cur & m) != (prevKeys & m)) {
                        if (kind == 2) {
                            adv.setKey(i, (cur & m) != 0);
                        } else {
                            gb.setKey(i, (cur & m) != 0);
                        }
                    }
                }
                prevKeys = cur;

                let fast: bool = fastOn || win.keyDown(258);
                let todo: int = 0;
                if (paused) {
                    acc = 0.0;
                } else if (fast) {
                    todo = 6;
                    acc = 0.0;
                } else {
                    acc = acc + dt;
                    if (acc > 0.1) { acc = 0.1; }
                    while (acc >= frameS && todo < 4) {
                        acc = acc - frameS;
                        todo = todo + 1;
                    }
                }
                let ffN: int = 0;
                for (let k: int = 0; k < todo; k = k + 1) {
                    if (kind == 2) {
                        adv.runFrame(280896);          // 228 lines of 1232 clocks
                    } else {
                        gb.runFrame(70224);
                    }
                    if (fast) {
                        // fast-forward: keep every 6th sample so the sound plays sped up instead of being dropped
                        if (kind == 2) {
                            ffN = decimate(adv.audioPtr(), adv.audioCount(), 6, ffN);
                            adv.audioClear();
                        } else {
                            ffN = decimate(gb.audioPtr(), gb.audioCount(), 6, ffN);
                            gb.audioClear();
                        }
                    }
                }
                if (fast && ffN > 0 && sndOk && !mute) { snd.push(FFB, ffN); }

                let play: bool = sndOk && !mute && !paused && !fast;
                if (kind == 2) {
                    let ga: int = adv.audioCount();
                    if (ga > 0) {
                        if (play) { snd.push(adv.audioPtr(), ga); }
                        adv.audioClear();
                    }
                } else {
                    let na: int = gb.audioCount();
                    if (na > 0) {
                        if (play) { snd.push(gb.audioPtr(), na); }
                        gb.audioClear();
                    }
                    rtcAcc = rtcAcc + dt;
                    if (rtcAcc >= 1.0) {
                        let secs: int = rtcAcc as int;
                        gb.rtcAdvance(secs);
                        rtcAcc = rtcAcc - (secs as double);
                    }
                    if (!gb.cgb) {
                        let fb: u8* = gb.framebuffer();
                        let po: int = pal * 12;
                        for (let i: int = 0; i < 23040; i = i + 1) {
                            let s: int = fb[i];
                            let o: int = i * 4;
                            let q: int = po + s * 3;
                            PIX[o] = PAL[q];
                            PIX[o + 1] = PAL[q + 1];
                            PIX[o + 2] = PAL[q + 2];
                            PIX[o + 3] = 255 as u8;
                        }
                    }
                }

                // auto-save: cart RAM every 5 s when it changed; play time, library and thumbnail every 60 s
                saveAcc = saveAcc + dt;
                if (saveAcc >= 5.0) {
                    saveAcc = 0.0;
                    if (flushSave(&gb, &adv, kind, savePath.cstr(), false)) {
                        toastTxt = "Game saved";
                        toastT = 1.5;
                    }
                }
                if (!paused) { playAcc = playAcc + dt; }
                if (playAcc >= 1.0) {
                    let ps: int = playAcc as int;
                    LSECS[curSlot] = LSECS[curSlot] + ps;
                    playAcc = playAcc - (ps as double);
                }
                thumbAcc = thumbAcc + dt;
                if (thumbAcc >= 60.0) {
                    thumbAcc = 0.0;
                    saveThumb(curSlot, kind, &gb, &adv);
                    libSave();
                }

                // the previous frame's image was already presented: free it, then make this one
                if (img != 0) { pen.freeImage(img); }
                if (kind == 2) {
                    img = pen.createImage(adv.framebuffer(), 240, 160);   // already RGBA
                } else if (gb.cgb) {
                    img = pen.createImage(gb.framebufferRgba(), 160, 144);   // Game Boy Color: already RGBA
                } else {
                    img = pen.createImage(PIX, 160, 144);
                }
                pen.fillRect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 0x000000FF);
                pen.rect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 1.0, 0x34344CFF);
                pen.image(img, ox, oy, w, h);
                if (paused) { pen.textScaled(ox + 10.0, oy + 8.0, "PAUSED", 0xFFFFFFFF, 2.0); }

                if (goLib) {
                    flushSave(&gb, &adv, kind, savePath.cstr(), true);
                    saveThumb(curSlot, kind, &gb, &adv);
                    LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
                    playAcc = 0.0;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    kind = 0;
                    curSlot = -1;
                    screen = 0;
                    paused = false;
                    if (img != 0) { pen.freeImage(img); img = 0; }
                    clearTex(pen);
                    gameScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    win.setTitle("Omni Handheld");
                    viewDirty = true;
                }
            }

            if (toastT > 0.0) {
                toastT = toastT - dt;
                let tw2: float = pen.textWidth(toastTxt, 1.0);
                let tx: float = ((wW as float) - tw2) / 2.0;
                let ty: float = (wH - 40) as float;
                pen.fillRect(tx - 12.0, ty - 6.0, tw2 + 24.0, 28.0, 0x181824F0);
                pen.fillRect(tx - 12.0, ty - 6.0, 4.0, 28.0, 0x5B7CFAFF);
                pen.text(tx, ty, toastTxt, 0xFFFFFFFF);
            }
        }
        app.present();
    }

    if (kind != 0 && curSlot >= 0) {
        flushSave(&gb, &adv, kind, savePath.cstr(), true);
        saveThumb(curSlot, kind, &gb, &adv);
        LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
    }
    libSave();
    snd.close();
    ui.destroy();
    app.quit();
    return 0;
}
