// docs/examples/gb/emu.os
// Omni Emu: emulator front end (library, profiles, on-screen pad, save states, themes). Cores today: Game Boy, Game Boy Color,
// Game Boy Advance and PlayStation (experimental). Picked by extension: ".gba" = gba.os; ".exe" / ".psexe" / ".psx" / ".bin"
// (a 512 KB BIOS) = ps1.os; anything else = gb.os.
// PS1: no disc games or save states yet; basic SPU sound (no reverb). A BIOS at PS1_BIOS is used if present. Keys: Z = cross, X = circle,
// W = triangle, D = square, A / S = L1 / R1, Q / E = L2 / R2. F10 saves a screenshot; debug mode logs speed and PC.
// Adding a core: import it, give it a platform id (setPlat / LPLAT), a ROM loader in loadGame(), a runFrame + video/audio
// branch in the game screen and a saveState/loadState pair (see saveStateFile / loadStateFile). Sound goes through audio_al.os.
//
// Run:    .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/emu.os
//         (set ROM_PATH below, pass a ROM as an argument, or type a path in the window and press Enter)
// Build:  .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/emu.os --make -o emu.exe
//         then drop a .gb / .gba file onto emu.exe, or run: emu.exe game.gba
//
// Library: opens first; recent games, search, platform filter, favourites, sort, last-frame thumbnails (per profile, see "Data" below).
// Keys:   Defaults below; every key can be rebound per profile on the Controls screen (library title bar > Controls).
//         Arrows = d-pad, Z = A, X = B, Enter = Start, Backspace = Select, A = L, S = R (GBA)
//         P pause, R reset, Tab (hold) fast-forward, C colour palette (GB), M mute, Esc = back to library / quit
//         F5 = save state, F8 = load state (also the Save / Load buttons in the title bar)
//         Library: Up/Down/PgUp/PgDn select, Enter play, wheel scrolls. On-screen Pad button for mouse/touch play.
// Data:   Everything lives in one data folder (nothing is written next to the ROMs any more):
//           <data>/profiles.txt                     profile names
//           <data>/profiles/<n>/library.txt         games, play counts, favourites (n = 1, 2, ...)
//           <data>/profiles/<n>/settings.txt        palette, mute, pad, sort, filter and the key bindings
//           <data>/profiles/<n>/saves/<id>.sav      battery save (GB RAM + MBC3 clock, GBA 128K flash)
//           <data>/profiles/<n>/states/<id>[.sN].state   save states: slot 1..7 plus <id>.auto.state (resume point), whole machine
//           <data>/profiles/<n>/thumbs/<id>.thumb   library thumbnail (and <id>.t<n>.sthumb: the frame of each state)
//         <id> is a 64-bit hash of the ROM's first 16 KB plus its size, so moving or renaming a ROM keeps its saves.
//         <data> is a "data" folder beside the exe (portable). If that cannot be written it falls back to
//         %APPDATA%/OmniEmu. DATA_DIR below overrides both. On first launch old files are copied in
//         (gb_profiles.txt, gb_library*.txt from the launch folder and the .sav/.state/.thumb files next to the ROMs).
// Sound:  44.1 kHz stereo through OpenAL (audio_al.os). GB: four-channel APU. GBA: Direct Sound only.
// Window: custom title bar (standard/1/TitleBar.os, TB_H = 36 px); the OS frame is removed. Drag the bar to move, double-click to maximize.
//         Debug mode: run with --debug (or press F9) for console logs and the D / K / I dump keys. Normal runs print nothing.
//         While a game runs the bar also carries the game controls; the sun / moon button at its right end switches light and dark theme.
// Carts:  GB / GBC: no mapper, MBC1, MBC2, MBC3 (+clock), MBC5, up to 2 MB (GBC mode when header 0x143 bit 7 is set). GBA: up to 32 MB.
module Console = import "standard/1/Console.os";
let LOG_EMU: bool = true;     // DEBUG log switch: timing lines ("average ms per frame", "frames + saves took", "starved", "waited"); needs the F9 debug toggle too
module IO = import "standard/1/IO.os";
module Str = import "standard/1/String.os";
module Time = import "standard/1/Time.os";
module C = import "standard/1/Canvas.os";
module GB = import "gb.os";
module GBA = import "gba.os";
module PS1 = import "ps1.os";
module UI = import "standard/1/Ui.os";
module Audio = import "audio_al.os";
module D = import "standard/1/Dialogs.os";
module Fs = import "standard/1/Fs.os";
module L = import "standard/1/List.os";
module TB = import "standard/1/TitleBar.os";
module Sys = import "standard/1/Sys.os";
module Path = import "standard/1/Path.os";
module Thr = import "standard/1/Thread.os";

// ---- settings ----
// Optional ROM to start straight into ("" = show the game library).
let ROM_PATH: char* = "";
// Data folder override ("" = portable "data" folder beside the exe, else %APPDATA%/OmniEmu).
let DATA_DIR: char* = "";
// PlayStation BIOS (512 KB), relative to the launch folder. If it is missing, PS1 programs use the small stand-in kernel.
let PS1_BIOS: char* = "docs/examples/gb/ps1/bios.bin";
let PAD_H: int = 190;         // height of the on-screen pad panel
let TB_H: int = 36;           // height of the custom title bar (TitleBar.os); pen.* coordinates are window-absolute, so add it to y
let ROW_H: int = 106;          // height of one library row
let LIST_Y: int = 52;         // y below the title bar where the library list starts (one chip row; the header lives in the title bar)

let RBUF: u8[2097152];
let SAVEBUF: u8[131072];
let RTCB: u8[16];
let PIX: u8[92160];
let PAL: u8[48];
let ICON: u8[2304];           // 24 x 24 RGBA theme-toggle icon (sun / moon), painted in code
let PSSHOW: u8[1228800];        // last finished PS1 frame (guarded by ctx.fm)
let PSW: int = 320;
let PSH: int = 240;
let BMPHDR: u8[54];
let BMPROW: u8[1920];          // 640 pixels x 3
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

// Profiles: profile N (0-based) keeps its files in <data>/profiles/<N+1>/ (see "Data" at the top).
let PROF: int = 0;
let PCOUNT: int = 0;
let PNAME: u8[144];            // 6 profiles x 24 bytes
let PBUF: u8[512];
let LIBNAME: u8[300];
let DROOT: u8[300];            // the data folder, set once by initDataDir()

// Copies a C string into a byte buffer (cap bytes including the NUL).
function setBuf(dst: u8*, cap: int, src: char*) => void {
    let n: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = src[n];
        if (c == 0 || n >= cap - 1) {
            go = false;
        } else {
            dst[n] = c as u8;
            n = n + 1;
        }
    }
    dst[n] = 0 as u8;
}

function dataRoot(out: Str.String*) => void {
    out.set((&DROOT[0]) as char*);
}

// <data>/profiles/<p+1>
function profDirStr(p: int, out: Str.String*) => void {
    dataRoot(out);
    out.append("/profiles/");
    out.appendInt(p + 1);
}

// Creates the folder if needed and checks that a file can be written there.
function probeDir(path: char*) => bool {
    let ok: bool = false;
    if (!Fs.isDirectory(path)) { Fs.createDirAll(path); }
    if (Fs.isDirectory(path)) {
        let pr: Str.String;
        pr.set(path);
        pr.append("/.probe");
        let f: IO.File;
        if (f.open(pr.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(pr.cstr() as void*, 1 as u64);
            f.close();
            Fs.removeFile(pr.cstr());
            ok = true;
        }
    }
    return ok;
}

// Picks the data folder: DATA_DIR, else "data" beside the exe (argv[0]), else %APPDATA%/OmniEmu, else ./data.
function initDataDir(argc: int, argv: char**) => void {
    let found: bool = false;
    let dc: int = DATA_DIR[0];
    if (dc != 0) {
        if (probeDir(DATA_DIR)) {
            setBuf(DROOT, 300, DATA_DIR);
            found = true;
        }
    }
    if (!found) {
        let dd: Str.String;
        if (argc > 0) {
            let a0: char* = argv[0];
            Path.dirName(a0, &dd);
        }
        if (dd.len == 0) { dd.set("."); }
        dd.append("/data");
        if (probeDir(dd.cstr())) {
            setBuf(DROOT, 300, dd.cstr());
            found = true;
        }
    }
    if (!found) {
        let ap: Str.String;
        if (Sys.env("APPDATA", &ap)) {
            if (ap.len > 0) {
                ap.append("/OmniEmu");
                if (probeDir(ap.cstr())) {
                    setBuf(DROOT, 300, ap.cstr());
                    found = true;
                }
            }
        }
    }
    if (!found) {
        setBuf(DROOT, 300, "data");
        Fs.createDirAll("data");
    }
}

// Creates saves / states / thumbs under the profile's folder.
function ensureProfileDirs(p: int) => void {
    let a: Str.String;
    profDirStr(p, &a);
    a.append("/saves");
    Fs.createDirAll(a.cstr());
    let b: Str.String;
    profDirStr(p, &b);
    b.append("/states");
    Fs.createDirAll(b.cstr());
    let c: Str.String;
    profDirStr(p, &c);
    c.append("/thumbs");
    Fs.createDirAll(c.cstr());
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

// ---------- PlayStation helpers ----------
// ".psexe" (five letters, any case)
function isPsexeName(path: char*) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 6) {
        let c0: int = path[n - 6];
        let c1: int = path[n - 5];
        let c2: int = path[n - 4];
        let c3: int = path[n - 3];
        let c4: int = path[n - 2];
        let c5: int = path[n - 1];
        r = (c0 == 46 && (c1 | 32) == 112 && (c2 | 32) == 115 && (c3 | 32) == 101 && (c4 | 32) == 120 && (c5 | 32) == 101);
    }
    return r;
}

// Copies the core's picture for the window thread. Call from the thread that holds ctx.em (and ctx.fm).
function psGrab() => void {
    PSW = PS1.ps1Width();
    PSH = PS1.ps1Height();
    let p: u8* = PS1.ps1Pixels();
    let n: int = PSW * PSH * 4;
    for (let i: int = 0; i < n; i = i + 1) { PSSHOW[i] = p[i]; }
}

function bmpPut32(off: int, v: int) => void {
    BMPHDR[off] = (v & 255) as u8;
    BMPHDR[off + 1] = ((v >> 8) & 255) as u8;
    BMPHDR[off + 2] = ((v >> 16) & 255) as u8;
    BMPHDR[off + 3] = ((v >> 24) & 255) as u8;
}

// Writes PSSHOW as a 24 bit BMP (rows bottom-up, BGR). Widths 256/320/368/512/640 need no row padding.
function psShot(path: char*) => bool {
    let ok: bool = false;
    let w: int = PSW;
    let h: int = PSH;
    for (let i: int = 0; i < 54; i = i + 1) { BMPHDR[i] = 0 as u8; }
    BMPHDR[0] = 66 as u8;
    BMPHDR[1] = 77 as u8;
    bmpPut32(2, 54 + w * h * 3);
    bmpPut32(10, 54);
    bmpPut32(14, 40);
    bmpPut32(18, w);
    bmpPut32(22, h);
    BMPHDR[26] = 1 as u8;
    BMPHDR[28] = 24 as u8;
    bmpPut32(34, w * h * 3);
    let f: IO.File;
    if (f.open(path, IO.MODE_WRITE)) {
        f.writeBytes(BMPHDR as void*, 54 as u64);
        for (let y: int = h - 1; y >= 0; y = y - 1) {
            for (let x: int = 0; x < w; x = x + 1) {
                let s: int = (y * w + x) * 4;
                BMPROW[x * 3] = PSSHOW[s + 2];
                BMPROW[x * 3 + 1] = PSSHOW[s + 1];
                BMPROW[x * 3 + 2] = PSSHOW[s];
            }
            f.writeBytes(BMPROW as void*, (w * 3) as u64);
        }
        f.close();
        ok = true;
    }
    return ok;
}

function fileSizeOf(path: char*) => i64 {
    let sz: i64 = 0;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) { sz = f.size(); f.close(); }
    return sz;
}

// A ".bin" of exactly BIOS size (512 KB) is a BIOS to boot; a bigger one is a CD image (needs the real BIOS at PS1_BIOS);
// anything else is a PS-X EXE.
function psStart(path: char*) => bool {
    let ok: bool = false;
    if (hasExt(path, 98, 105, 110)) {
        let sz: i64 = fileSizeOf(path);
        if (sz > 1048576) {
            ok = PS1.ps1Init(PS1_BIOS);
            if (!ok) {
                Console.println("ps1: a CD image needs a real BIOS at docs/examples/gb/ps1/bios.bin");
            } else {
                let dp: Str.String;                         // kept alive on purpose: the CD reader opens this path per sector
                dp.append(path);
                ok = PS1.cdromInsert(dp.cstr(), (sz % 2352) == 0);
                if (ok) { Console.println("ps1: CD image inserted, booting BIOS"); }
            }
        } else {
            ok = PS1.ps1Init(path);
        }
    } else {
        let bios: bool = PS1.ps1Init(PS1_BIOS);      // false = stand-in kernel, still usable
        ok = PS1.ps1LoadExe(path);
    }
    if (ok) { psGrab(); }
    return ok;
}

function isPs1Path(path: char*) => bool {
    return isPsexeName(path) || hasExt(path, 101, 120, 101) || hasExt(path, 112, 115, 120) || hasExt(path, 98, 105, 110);
}

// PS1 memory card 1: a raw 128 KB image (the standard .mcr layout) kept in the game's saves/<id>.sav file.
// A missing or wrong-sized file gives a freshly formatted card.
function loadPs1Card(path: char*) => void {
    let ok: bool = false;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz == 131072) {
            let got: u64 = f.readBytes(PS1.mcPtr() as void*, 131072 as u64);
            if (got == (131072 as u64)) { ok = true; }
        }
        f.close();
    }
    if (!ok) { PS1.mcFormat(); }
    PS1.mcClean();
}

// Writes the card to disk when the game wrote a sector since the last write. Returns true when a file was written.
function syncPs1Card(path: char*) => bool {
    let wrote: bool = false;
    if (PS1.mcDirty()) {
        let f: IO.File;
        if (f.open(path, IO.MODE_WRITE)) {
            f.writeBytes(PS1.mcPtr() as void*, 131072 as u64);
            f.close();
            PS1.mcClean();
            wrote = true;
        }
    }
    return wrote;
}

// Loads a ROM into the matching core. Returns 0 = failed, 1 = GB, 2 = GBA, 3 = PS1. The caller sets savePath first (gameFile()).
function loadGame(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, path: char*, savePath: Str.String*) => int {
    let kind: int = 0;
    if (isPs1Path(path)) {
        if (psStart(path)) {
            kind = 3;
            loadPs1Card(savePath.cstr());
        }
    } else if (isGbaPath(path)) {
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
    if (kind == 3) { w = syncPs1Card(path); }
    if (kind == 1) { w = syncSave(gb, path, force); }
    if (kind == 2) { w = syncGbaSave(adv, path); }
    return w;
}

// ================= game library (<data>/profiles/<n>/library.txt) =================
// one line per game:  plays|seconds|lastPlayedUnix|favourite|id|path      (settings are in settings.txt)
// Old format (gb_library.txt): first line "#pal|mute|pad|sort|filter+1", game lines without the id field; read only by the migration.
let LIB_FILE: char* = "";
let LPATH: u8[104000];         // 400 slots x 260 bytes
let LNAME: u8[19200];          // 400 slots x 48 bytes (display name)
let LID: u8[8000];             // 400 slots x 20 bytes: game id = 16 hex digits (hash of the ROM head + size)
let IDBUF: u8[16384];
let LPLAYS: int[400];
let LSECS: int[400];
let LLAST: int[400];
let LFAV: int[400];
let LPLAT: int[400];           // 0 GB, 1 GBC, 2 GBA, 3 PS1
let VIEW: int[400];            // library slots after filter + sort
let NUM: int[8];
let LIBBUF: u8[262144];
let TBUF: u8[153600];
let TEXI: u32[48];             // thumbnail images of the visible rows
let TEXS: int[48];             // which slot each of those images shows (-1 = none)
let LCOUNT: int = 0;
let SKIPPED: int = 0;          // games a folder scan could not add because the library was full
let VCOUNT: int = 0;
let G_PAL: int = 0;
let G_MUTE: int = 0;
let G_PAD: int = 1;
let G_SORT: int = 0;           // 0 recent, 1 A-Z, 2 most played
let G_MOUSE: bool = false;
let G_FILT: int = -1;          // -1 all, 0 GB, 1 GBC, 2 GBA, 3 favourites, 4 PS1
let G_RESUME: int = 1;         // 1 = reopening a game continues from its Auto state
let STSLOT: int = 1;           // state slot used by the quick save / load keys (0 = Auto, 1..7)
let ST_WHEN: int = 0;          // unix time read by loadStateThumb()
let TSTAMP: u8[4];

// ---- key bindings (GLFW key codes), one set per profile, saved in settings.txt ----
// Actions 0-9 are the buttons: 0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select 7 Start 8 L 9 R (L / R: GBA only).
// 10 fast-forward (hold) 11 save state 12 load state 13 pause 14 reset 15 mute 16 colour palette.
// 17 Triangle 18 Square 19 L2 20 R2 (PlayStation only; appended so old settings.txt files keep working).
let NACT: int = 21;
let BIND: int[24];
let SNUM: int[32];
let KN: u8[4];

function defaultBinds() => void {
    BIND[0] = 262; BIND[1] = 263; BIND[2] = 265; BIND[3] = 264;
    BIND[4] = 90;  BIND[5] = 88;  BIND[6] = 259; BIND[7] = 257;
    BIND[8] = 65;  BIND[9] = 83;
    BIND[10] = 258; BIND[11] = 294; BIND[12] = 297;
    BIND[13] = 80; BIND[14] = 82; BIND[15] = 77; BIND[16] = 67;
    BIND[17] = 87;  BIND[18] = 68;  BIND[19] = 81;  BIND[20] = 69;     // W triangle, D square, Q L2, E R2
}

function defaultSettings() => void {
    G_PAL = 0;
    G_MUTE = 0;
    G_PAD = 1;
    G_SORT = 0;
    G_FILT = -1;
    G_RESUME = 1;
    defaultBinds();
}

function actionName(i: int) => char* {
    let n: char* = "Right";
    if (i == 1) { n = "Left"; }
    if (i == 2) { n = "Up"; }
    if (i == 3) { n = "Down"; }
    if (i == 4) { n = "A / Cross"; }
    if (i == 5) { n = "B / Circle"; }
    if (i == 6) { n = "Select"; }
    if (i == 7) { n = "Start"; }
    if (i == 8) { n = "L / L1"; }
    if (i == 9) { n = "R / R1"; }
    if (i == 10) { n = "Fast-forward (hold)"; }
    if (i == 11) { n = "Save state"; }
    if (i == 12) { n = "Load state"; }
    if (i == 13) { n = "Pause"; }
    if (i == 14) { n = "Reset"; }
    if (i == 15) { n = "Mute"; }
    if (i == 16) { n = "Colour palette"; }
    if (i == 17) { n = "Triangle (PS1)"; }
    if (i == 18) { n = "Square (PS1)"; }
    if (i == 19) { n = "L2 (PS1)"; }
    if (i == 20) { n = "R2 (PS1)"; }
    return n;
}

// Appends a readable name for a GLFW key code.
function keyName(code: int, out: Str.String*) => void {
    if (code == 32) {
        out.append("Space");
    } else if (code >= 33 && code <= 96) {
        KN[0] = code as u8;
        KN[1] = 0 as u8;
        out.append((&KN[0]) as char*);
    } else if (code >= 290 && code <= 314) {
        out.append("F");
        out.appendInt(code - 289);
    } else if (code >= 320 && code <= 329) {
        out.append("Num ");
        out.appendInt(code - 320);
    } else if (code == 256) { out.append("Esc");
    } else if (code == 257) { out.append("Enter");
    } else if (code == 258) { out.append("Tab");
    } else if (code == 259) { out.append("Backspace");
    } else if (code == 260) { out.append("Insert");
    } else if (code == 261) { out.append("Delete");
    } else if (code == 262) { out.append("Right arrow");
    } else if (code == 263) { out.append("Left arrow");
    } else if (code == 264) { out.append("Down arrow");
    } else if (code == 265) { out.append("Up arrow");
    } else if (code == 266) { out.append("Page up");
    } else if (code == 267) { out.append("Page down");
    } else if (code == 268) { out.append("Home");
    } else if (code == 269) { out.append("End");
    } else if (code == 340) { out.append("Left Shift");
    } else if (code == 341) { out.append("Left Ctrl");
    } else if (code == 342) { out.append("Left Alt");
    } else if (code == 344) { out.append("Right Shift");
    } else if (code == 345) { out.append("Right Ctrl");
    } else if (code == 346) { out.append("Right Alt");
    } else {
        out.append("Key ");
        out.appendInt(code);
    }
}

// <data>/profiles/<n>/settings.txt, one line: pal|mute|pad|sort|filter+1|bind0|bind1|...
function settingsSave() => void {
    let out: Str.String;
    out.appendInt(G_PAL);
    out.append("|");
    out.appendInt(G_MUTE);
    out.append("|");
    out.appendInt(G_PAD);
    out.append("|");
    out.appendInt(G_SORT);
    out.append("|");
    out.appendInt(G_FILT + 1);
    for (let k: int = 0; k < NACT; k = k + 1) {
        out.append("|");
        out.appendInt(BIND[k]);
    }
    out.append("|");
    out.appendInt(G_RESUME + 1);
    out.append("\n");
    let sp: Str.String;
    profDirStr(PROF, &sp);
    sp.append("/settings.txt");
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
}

// Reads settings.txt into the G_* settings and BIND. Missing fields keep their current (default) value.
function settingsLoad() => bool {
    let ok: bool = false;
    let n: int = 0;
    for (let k: int = 0; k < 32; k = k + 1) { SNUM[k] = 0; }
    let sp: Str.String;
    profDirStr(PROF, &sp);
    sp.append("/settings.txt");
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 262144) {
            let got: u64 = f.readBytes(LIBBUF as void*, sz as u64);
            n = got as int;
            ok = true;
        }
        f.close();
    }
    if (ok) {
        let pos: int = 0;
        let fld: int = 0;
        let go: bool = true;
        while (go && pos < n) {
            let b: int = LIBBUF[pos];
            pos = pos + 1;
            if (b == 10) {
                go = false;
            } else if (b == 124) {
                if (fld < 31) { fld = fld + 1; }
            } else if (b >= 48 && b <= 57) {
                SNUM[fld] = SNUM[fld] * 10 + (b - 48);
            }
        }
        G_PAL = SNUM[0] % 4;
        G_MUTE = SNUM[1] % 2;
        G_PAD = SNUM[2] % 2;
        G_SORT = SNUM[3] % 3;
        G_FILT = SNUM[4] - 1;
        if (G_FILT > 4) { G_FILT = -1; }
        for (let k: int = 0; k < NACT; k = k + 1) {
            let v: int = SNUM[5 + k];
            if (v >= 32 && v <= 348) { BIND[k] = v; }
        }
        if (SNUM[5 + NACT] == 1) { G_RESUME = 0; }
        if (SNUM[5 + NACT] == 2) { G_RESUME = 1; }
    }
    return ok;
}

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
    let f: IO.File;
    if (f.open(pathAt(slot), IO.MODE_READ)) {
        let sz: i64 = f.size();
        let want: i64 = 16384 as i64;
        if (sz < want) { want = sz; }
        let n: int = 0;
        if (want > 0) {
            let got: u64 = f.readBytes(IDBUF as void*, want as u64);
            n = got as int;
        }
        f.close();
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
        || isPsexeName(path) || hasExt(path, 112, 115, 120) || hasExt(path, 101, 120, 101);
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
    else if (hasExt(p, 103, 98, 97)) { v = 2; }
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

// PS1 state thumbnails are always 160 x 120 RGBA (the PS1 picture size changes with the video mode).
let PTHB: u8[76800];

// ---- PS1 Auto state: the snapshot is taken on the emulation thread, the slow part (disk) runs on a writer thread ----
// While AS_BUSY is 1 the writer owns PSBUF (in the PS1 core), PTHB and the AS_ fields. Everybody else that touches them calls asWait() first.
let AS_OK: bool = false;         // true when the writer thread is running (otherwise the Auto state is written synchronously as before)
let AS_BUSY: int = 0;            // 1 = a snapshot is queued / being written
let AS_SLOT: int = 0;
let AS_SN: int = 0;              // bytes of the snapshot in PSBUF
let AS_SNAPMS: int = 0;          // debug: how long the snapshot took on the emulation thread
let AS_WRMS: int = 0;            // debug: how long the writer needed for the two files
let TSTAMP2: u8[4];

function asWait() => void {
    while (AS_BUSY != 0) { Thr.sleepMs(2); }
}

function psThumb() => void {
    asWait();
    let src: u8* = PS1.ps1Pixels();
    let w: int = PS1.ps1Width();
    let h: int = PS1.ps1Height();
    if (w < 1) { w = 1; }
    if (h < 1) { h = 1; }
    for (let y: int = 0; y < 120; y = y + 1) {
        let sy: int = (y * h) / 120;
        for (let x: int = 0; x < 160; x = x + 1) {
            let sx: int = (x * w) / 160;
            let si: int = (sy * w + sx) * 4;
            let di: int = (y * 160 + x) * 4;
            PTHB[di] = src[si];
            PTHB[di + 1] = src[si + 1];
            PTHB[di + 2] = src[si + 2];
            PTHB[di + 3] = 255 as u8;
        }
    }
}

// Thumbnail = the last frame of the game, stored raw RGBA as <data>/profiles/<n>/thumbs/<id>.thumb.
function saveThumb(slot: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => void {
    if (slot >= 0 && kind != 0) {
        let p: u8* = PIX;
        let n: int = 92160;
        if (kind == 3) {
            psThumb();
            p = &PTHB[0];
            n = 76800;
        } else if (kind == 2) {
            p = adv.framebuffer();
            n = 153600;
        } else if (gb.cgb) {
            p = gb.framebufferRgba();
        }
        let tp: Str.String;
        gameFile(slot, "thumbs", ".thumb", &tp);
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
    gameFile(slot, "thumbs", ".thumb", &tp);
    let w: int = 160;
    let h: int = 144;
    let need: int = 92160;
    if (LPLAT[slot] == 2) {
        w = 240;
        h = 160;
        need = 153600;
    } else if (LPLAT[slot] == 3) {
        w = 160;
        h = 120;
        need = 76800;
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

// ================= save states =================
// Per game and profile: slot 0 = Auto (the resume point: written when you leave the game and every 20 s),
// slots 1..7 = manual. Files: states/<id>.auto.state, <id>.state (slot 1), <id>.s2.state ... and, with the frame
// the state was taken at, thumbs/<id>.t<n>.sthumb (raw RGBA + 4 bytes of unix time).
let STBUF: u8[589824];         // big enough for a GBA state (about 529 KB); a GB / GBC state is 83 KB

function stateExt(n: int, thumb: bool, out: Str.String*) => void {
    if (thumb) {
        out.append(".t");
        out.appendInt(n);
        out.append(".sthumb");
    } else if (n == 0) {
        out.append(".auto.state");
    } else if (n == 1) {
        out.append(".state");
    } else {
        out.append(".s");
        out.appendInt(n);
        out.append(".state");
    }
}

function statePath(slot: int, n: int, thumb: bool, out: Str.String*) => void {
    let e: Str.String;
    stateExt(n, thumb, &e);
    let dir: char* = "states";
    if (thumb) { dir = "thumbs"; }
    gameFile(slot, dir, e.cstr(), out);
}

function stateExists(slot: int, n: int) => bool {
    let sp: Str.String;
    statePath(slot, n, false, &sp);
    return Fs.exists(sp.cstr());
}

function slotLabel(n: int, out: Str.String*) => void {
    if (n == 0) {
        out.append("Auto");
    } else {
        out.append("Slot ");
        out.appendInt(n);
    }
}

// The frame on screen right now, stored next to the state.
function saveStateThumb(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => void {
    let p: u8* = PIX;
    let sz: int = 92160;
    if (kind == 3) {
        psThumb();
        p = &PTHB[0];
        sz = 76800;
    } else if (kind == 2) {
        p = adv.framebuffer();
        sz = 153600;
    } else if (gb.cgb) {
        p = gb.framebufferRgba();
    }
    let tp: Str.String;
    statePath(slot, n, true, &tp);
    let f: IO.File;
    if (f.open(tp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(p as void*, sz as u64);
        let tm: int = Time.unixSeconds() as int;
        TSTAMP[0] = (tm & 255) as u8;
        TSTAMP[1] = ((tm >> 8) & 255) as u8;
        TSTAMP[2] = ((tm >> 16) & 255) as u8;
        TSTAMP[3] = ((tm >> 24) & 255) as u8;
        f.writeBytes(TSTAMP as void*, 4 as u64);
        f.close();
    }
}

// Image of a state's thumbnail (0 = none). The time it was saved is left in ST_WHEN.
function loadStateThumb(slot: int, n: int, pen: C.Pen2D*) => u32 {
    let id: u32 = 0;
    ST_WHEN = 0;
    let tp: Str.String;
    statePath(slot, n, true, &tp);
    let w: int = 160;
    let h: int = 144;
    let need: int = 92160;
    if (LPLAT[slot] == 2) {
        w = 240;
        h = 160;
        need = 153600;
    } else if (LPLAT[slot] == 3) {
        w = 160;
        h = 120;
        need = 76800;
    }
    let f: IO.File;
    if (f.open(tp.cstr(), IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz == ((need + 4) as i64)) {
            let got: u64 = f.readBytes(TBUF as void*, need as u64);
            if (got == (need as u64)) {
                id = pen.createImage(TBUF, w, h);
                f.readBytes(TSTAMP as void*, 4 as u64);
                let b0: int = TSTAMP[0];
                let b1: int = TSTAMP[1];
                let b2: int = TSTAMP[2];
                let b3: int = TSTAMP[3];
                ST_WHEN = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
            }
        }
        f.close();
    }
    return id;
}

// PS1: the whole machine (about 3.9 MB) goes through the core's own buffer.
function savePs1State(slot: int, n: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    asWait();
    let ok: bool = false;
    let sn: int = PS1.ps1SaveState();
    if (sn > 0) {
        let sp: Str.String;
        statePath(slot, n, false, &sp);
        let f: IO.File;
        if (f.open(sp.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(PS1.ps1StatePtr() as void*, sn as u64);
            f.close();
            ok = true;
        }
        if (ok) { saveStateThumb(slot, n, 3, gb, adv); }
    }
    return ok;
}

function loadPs1State(slot: int, n: int) => int {
    asWait();
    let res: int = 0;
    let sp: Str.String;
    statePath(slot, n, false, &sp);
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_READ)) {
        res = -1;
        let sz: i64 = f.size();
        if (sz > 0 && sz <= (PS1.ps1StateCap() as i64)) {
            let got: u64 = f.readBytes(PS1.ps1StatePtr() as void*, sz as u64);
            if (got == (sz as u64)) {
                if (PS1.ps1LoadState(sz as int)) { res = 1; }
            }
        }
        f.close();
    }
    return res;
}

// PS1 Auto state, called by the emulation thread (holding ctx.em). Only the snapshot (PS1.ps1SaveState + thumbnail) happens here;
// the 4 MB file write and the thumbnail file go to the writer thread so the picture and the sound do not stall for the disk.
// If the previous write is still running this save is skipped (the next one comes 20 s later).
function ps1AutoState(slot: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    if (!AS_OK) { return savePs1State(slot, 0, gb, adv); }
    if (AS_BUSY != 0) { return false; }
    let t0: u64 = Time.monotonicNs();
    let sn: int = PS1.ps1SaveState();
    if (sn <= 0) { return false; }
    psThumb();
    let tm: int = Time.unixSeconds() as int;
    TSTAMP2[0] = (tm & 255) as u8;
    TSTAMP2[1] = ((tm >> 8) & 255) as u8;
    TSTAMP2[2] = ((tm >> 16) & 255) as u8;
    TSTAMP2[3] = ((tm >> 24) & 255) as u8;
    AS_SLOT = slot;
    AS_SN = sn;
    AS_SNAPMS = ((Time.monotonicNs() - t0) / 1000000) as int;
    AS_BUSY = 1;                     // hands PSBUF / PTHB to the writer thread
    return true;
}

// Writes the state of the running game into slot n. Returns true on success.
function saveStateFile(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    let ok: bool = false;
    if (slot >= 0 && kind == 3) { return savePs1State(slot, n, gb, adv); }
    if (slot >= 0 && kind != 0 && kind != 3) {
        let sn: int = 0;
        let stamp: i64 = Time.unixSeconds() as i64;
        if (kind == 2) { sn = adv.saveState(STBUF, stamp); } else { sn = gb.saveState(STBUF, stamp); }
        if (sn > 0) {
            let sp: Str.String;
            statePath(slot, n, false, &sp);
            let f: IO.File;
            if (f.open(sp.cstr(), IO.MODE_WRITE)) {
                f.writeBytes(STBUF as void*, sn as u64);
                f.close();
                ok = true;
            }
            if (ok) { saveStateThumb(slot, n, kind, gb, adv); }
        }
    }
    return ok;
}

// Returns 1 = loaded, 0 = nothing in that slot, -1 = the file is not a usable state for this game.
function loadStateFile(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => int {
    let res: int = 0;
    if (slot >= 0 && kind == 3) { return loadPs1State(slot, n); }
    if (slot >= 0 && kind != 0 && kind != 3) {
        let sp: Str.String;
        statePath(slot, n, false, &sp);
        let f: IO.File;
        if (f.open(sp.cstr(), IO.MODE_READ)) {
            res = -1;
            let sz: i64 = f.size();
            if (sz > 0 && sz <= 589824) {
                let got: u64 = f.readBytes(STBUF as void*, sz as u64);
                if (got == (sz as u64)) {
                    let okl: bool = false;
                    if (kind == 2) { okl = adv.loadState(STBUF, sz as int); } else { okl = gb.loadState(STBUF, sz as int); }
                    if (okl) { res = 1; }
                }
            }
            f.close();
        }
    }
    return res;
}

function clearTex(pen: C.Pen2D*) => void {
    for (let j: int = 0; j < 48; j = j + 1) {
        if (TEXI[j] != 0) { pen.freeImage(TEXI[j]); }
        TEXI[j] = 0;
        TEXS[j] = -1;
    }
}

// Universal button ids: 0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select 7 Start 8 L 9 R, PS1 only: 17 Triangle 18 Square 19 L2 20 R2. Returns the core's joypad index, -1 if none.
function nativeBit(kind: int, u: int) => int {
    let b: int = -1;
    if (kind == 3) {
        if (u == 0) { b = 5; }
        if (u == 1) { b = 7; }
        if (u == 2) { b = 4; }
        if (u == 3) { b = 6; }
        if (u == 4) { b = 14; }              // A = cross
        if (u == 5) { b = 13; }              // B = circle
        if (u == 6) { b = 0; }
        if (u == 7) { b = 3; }
        if (u == 8) { b = 10; }              // L1
        if (u == 9) { b = 11; }              // R1
        if (u == 17) { b = 12; }             // Triangle
        if (u == 18) { b = 15; }             // Square
        if (u == 19) { b = 8; }              // L2
        if (u == 20) { b = 9; }              // R2
    } else if (kind == 2) {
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

// True when the file starts with the PlayStation program header "PS-X EXE".
function hasPsxHeader(path: char*) => bool {
    let ok: bool = false;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz >= 2048 && sz <= 33554432) {
            let got: u64 = f.readBytes(IDBUF as void*, 8 as u64);
            if (got == (8 as u64)) {
                ok = IDBUF[0] == 80 && IDBUF[1] == 83 && IDBUF[2] == 45 && IDBUF[3] == 88
                    && IDBUF[4] == 32 && IDBUF[5] == 69 && IDBUF[6] == 88 && IDBUF[7] == 69;
            }
        }
        f.close();
    }
    return ok;
}

// What a folder scan accepts: a ROM extension, and for PlayStation names also the right header.
function scanAccepts(full: char*) => bool {
    let ok: bool = isRomName(full);
    if (ok && isPs1Path(full)) { ok = hasPsxHeader(full); }
    return ok;
}

// Adds every .gba/.gbc/.gb and PlayStation program under a folder (up to 8 levels deep). Returns how many were new.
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
                    if (depth < 16) { added = added + scanFolder(full.cstr(), depth + 1); }
                } else if (scanAccepts(full.cstr())) {
                    let was: int = LCOUNT;
                    let sl: int = libAdd(full.cstr());
                    if (LCOUNT > was) { added = added + 1; }
                    if (sl < 0) { SKIPPED = SKIPPED + 1; }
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
    let pp: Str.String;
    dataRoot(&pp);
    pp.append("/profiles.txt");
    let f: IO.File;
    if (f.open(pp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
}

function profilesLoad() => void {
    PCOUNT = 0;
    let n: int = 0;
    let pp: Str.String;
    dataRoot(&pp);
    pp.append("/profiles.txt");
    let f: IO.File;
    if (f.open(pp.cstr(), IO.MODE_READ)) {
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
    profDirStr(p, &t);
    t.append("/library.txt");
    setBuf(LIBNAME, 300, t.cstr());
    LIB_FILE = (&LIBNAME[0]) as char*;
}

// Old library file name in the launch folder: gb_library.txt, gb_library_2.txt, ...
function legacyLibName(p: int, out: Str.String*) => void {
    out.set("gb_library");
    if (p > 0) {
        out.append("_");
        out.appendInt(p + 1);
    }
    out.append(".txt");
}

// Copies one old per-ROM file (<rom>.sav, <rom>.p2.sav, ...) into the profile's data folder. Never overwrites.
function migrateFile(slot: int, p: int, sub: char*, ext: char*) => void {
    let src: Str.String;
    src.set(pathAt(slot));
    if (p > 0) {
        src.append(".p");
        src.appendInt(p + 1);
    }
    src.append(ext);
    if (Fs.exists(src.cstr())) {
        let dst: Str.String;
        gameFile(slot, sub, ext, &dst);
        if (!Fs.exists(dst.cstr())) { Fs.copy(src.cstr(), dst.cstr(), false); }
    }
}

// One-time move of the old files (profiles list and libraries from the launch folder, saves / states / thumbnails next to
// the ROMs) into the data folder. The old files are left where they are. Does nothing once data/migrated.txt exists,
// and writes that marker only when there was something to migrate (so a launch from the wrong folder does not block it).
function migrateLegacy() => void {
    let mk: Str.String;
    dataRoot(&mk);
    mk.append("/migrated.txt");
    if (!Fs.exists(mk.cstr())) {
        let hasProf: bool = Fs.exists("gb_profiles.txt");
        let hasLib: bool = Fs.exists("gb_library.txt");
        if (hasProf || hasLib) {
            let np: Str.String;
            dataRoot(&np);
            np.append("/profiles.txt");
            if (hasProf && !Fs.exists(np.cstr())) { Fs.copy("gb_profiles.txt", np.cstr(), false); }
            profilesLoad();
            for (let p: int = 0; p < PCOUNT; p = p + 1) {
                let ln: Str.String;
                legacyLibName(p, &ln);
                if (Fs.exists(ln.cstr())) {
                    let lf: Str.String;
                    profDirStr(p, &lf);
                    lf.append("/library.txt");
                    if (!Fs.exists(lf.cstr())) {
                        PROF = p;
                        ensureProfileDirs(p);
                        defaultSettings();
                        libLoadFrom(ln.cstr(), true);
                        for (let i: int = 0; i < LCOUNT; i = i + 1) {
                            migrateFile(i, p, "saves", ".sav");
                            migrateFile(i, p, "states", ".state");
                            migrateFile(i, p, "thumbs", ".thumb");
                        }
                        libFileFor(p);
                        libSave();
                    }
                }
            }
            PROF = 0;
            let f: IO.File;
            if (f.open(mk.cstr(), IO.MODE_WRITE)) {
                let mm: Str.String;
                mm.set("migrated\n");
                f.writeBytes(mm.cstr() as void*, mm.len as u64);
                f.close();
            }
        }
    }
}

// Makes profile p the active one and loads its settings and library. A profile without a library file yet
// starts with the same games as profile 1, with empty play counts and favourites.
function openProfile(p: int) => void {
    PROF = p;
    ensureProfileDirs(p);
    defaultSettings();
    settingsLoad();
    libFileFor(p);
    if (!libLoadFrom(LIB_FILE, false)) {
        if (p != 0) {
            libFileFor(0);
            libLoadFrom(LIB_FILE, false);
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

function tbBtn(par: UI.Node*, t: char*) => UI.Node* {
    let b: UI.Node* = par.button(t);
    b.setAttr("class", "tbb");
    b.setAttr("data-nodrag", "1");
    return b;
}

function chipOn(n: UI.Node*, on: bool) => void {
    if (on) { n.setAttr("class", "chip on"); } else { n.setAttr("class", "chip"); }
}

function absf(v: float) => float {
    if (v < 0.0) { return 0.0 - v; }
    return v;
}

function cl01(v: float) => float {
    if (v < 0.0) { return 0.0; }
    if (v > 1.0) { return 1.0; }
    return v;
}

// Paints the 24x24 theme icon into ICON: a sun while the theme is dark (click = go light), a moon while it is light.
function paintIcon(light: bool) => void {
    let cr: int = 0xFF;
    let cg: int = 0xC8;
    let cb: int = 0x57;
    if (light) { cr = 0x3B; cg = 0x3F; cb = 0x63; }
    for (let y: int = 0; y < 24; y = y + 1) {
        for (let x: int = 0; x < 24; x = x + 1) {
            let dx: float = (x as float) + 0.5 - 12.0;
            let dy: float = (y as float) + 0.5 - 12.0;
            let d2: float = dx * dx + dy * dy;
            let al: float = 0.0;
            if (light) {
                let cdx: float = dx - 4.0;
                let cdy: float = dy + 3.5;
                let disc: float = cl01((64.0 - d2) / 16.0 + 0.5);
                let cut: float = cl01((49.0 - (cdx * cdx + cdy * cdy)) / 14.0 + 0.5);
                al = disc * (1.0 - cut);
            } else {
                let core: float = cl01((27.0 - d2) / 10.4 + 0.5);
                let ax: float = absf(dx);
                let ay: float = absf(dy);
                let m: float = ax;
                if (ay < m) { m = ay; }
                let axisA: float = cl01(1.3 - m);
                let diagA: float = cl01(1.3 - absf(ax - ay) * 0.7071);
                let rayA: float = axisA;
                if (diagA > rayA) { rayA = diagA; }
                let radial: float = cl01((d2 - 48.0) / 6.0) * cl01((120.0 - d2) / 6.0);
                al = core;
                if (rayA * radial > al) { al = rayA * radial; }
            }
            let i: int = (y * 24 + x) * 4;
            let av: int = (al * 255.0) as int;
            ICON[i] = cr as u8;
            ICON[i + 1] = cg as u8;
            ICON[i + 2] = cb as u8;
            ICON[i + 3] = av as u8;
        }
    }
}

// One rule for the dark theme (d) and one for the light theme (l): adds whichever matches.
function css2(ui: UI.Ui*, light: bool, d: char*, l: char*) => void {
    if (light) { ui.addCss(l); } else { ui.addCss(d); }
}

// Whole stylesheet, in cascade order (later wins at equal specificity). Call again with the other value to switch theme.
function applyTheme(ui: UI.Ui*, root: UI.Node*, light: bool) => void {
    // no clearCss(): that would also drop the TitleBar.os defaults. Later rules win at equal specificity, so re-adding the whole sheet switches theme.
    if (light) { root.style("background-color: #eceef5;"); } else { root.style("background-color: #111118;"); }
    css2(ui, light, ".btn { background-color: #2a2a3d; color: #e8e8f0; border-radius: 10px; border: 1px solid #3d3d57; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }", ".btn { background-color: #ffffff; color: #23233a; border-radius: 10px; border: 1px solid #c3c8de; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }");
    css2(ui, light, ".btn:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".btn:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    ui.addCss(".primary { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
    ui.addCss(".primary:hover { background-color: #6f8cff; }");
    css2(ui, light, ".mini { background-color: #2a2a3d; color: #e8e8f0; border-radius: 8px; border: 1px solid #3d3d57; padding: 6px 0px; text-align: center; cursor: pointer; }", ".mini { background-color: #ffffff; color: #23233a; border-radius: 8px; border: 1px solid #c3c8de; padding: 6px 0px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".mini:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".mini:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    css2(ui, light, "input { background-color: #1b1b27; color: #ffffff; border-radius: 8px; border: 1px solid #3d3d57; }", "input { background-color: #ffffff; color: #1b1b27; border-radius: 8px; border: 1px solid #c3c8de; }");
    css2(ui, light, "button:hover { background-color: #3f3f58; }", "button:hover { background-color: #e3e6f4; }");
    css2(ui, light, ".gcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 14px; box-shadow: 0px 4px 12px rgba(0,0,0,0.45); cursor: pointer; }", ".gcard { background-color: #ffffff; border: 2px solid #d6d9e8; border-radius: 14px; box-shadow: 0px 4px 12px rgba(30,40,90,0.14); cursor: pointer; }");
    css2(ui, light, ".gcard:hover { background-color: #26263a; }", ".gcard:hover { background-color: #f3f5ff; }");
    ui.addCss(".pgb { border-color: #4a6a2a; }");
    ui.addCss(".pgbc { border-color: #5a3d8a; }");
    ui.addCss(".pgba { border-color: #2a5a9a; }");
    css2(ui, light, ".sel { border-color: #8FA8FF; background-color: #22223a; }", ".sel { border-color: #5B7CFA; background-color: #e6ecff; }");
    css2(ui, light, ".sel:hover { background-color: #22223a; }", ".sel:hover { background-color: #e6ecff; }");
    css2(ui, light, ".chip { background-color: #1f1f2e; color: #b8b8cc; border-radius: 16px; border: 1px solid #34344c; padding: 6px 16px; text-align: center; cursor: pointer; }", ".chip { background-color: #e4e7f2; color: #4a4d68; border-radius: 16px; border: 1px solid #cfd3e6; padding: 6px 16px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".chip:hover { background-color: #2c2c42; }", ".chip:hover { background-color: #d8dcee; }");
    ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; border-color: #5B7CFA; }");
    ui.addCss(".on:hover { background-color: #5B7CFA; }");
    css2(ui, light, ".bar { background-color: #181824; background-image: linear-gradient(180deg, #23233a, #151522); }", ".bar { background-color: #f4f5fa; background-image: linear-gradient(180deg, #ffffff, #e9ebf4); }");
    css2(ui, light, ".bar2 { background-color: #14141e; background-image: linear-gradient(180deg, #181826, #12121c); }", ".bar2 { background-color: #eceef5; background-image: linear-gradient(180deg, #f1f2f8, #e6e8f1); }");
    css2(ui, light, ".padb { background-color: #2b2b44; color: #ffffff; border-radius: 12px; border: 1px solid #4a4a72; padding: 0px; white-space: nowrap; }", ".padb { background-color: #ffffff; color: #23233a; border-radius: 12px; border: 1px solid #b9bfd8; padding: 0px; white-space: nowrap; }");
    css2(ui, light, ".padb:hover { background-color: #36365a; }", ".padb:hover { background-color: #eef1ff; }");
    ui.addCss(".padb:active { background-color: #5B7CFA; }");
    ui.addCss(".abtn { background-color: #8E3B6B; color: #ffffff; border-radius: 38px; border: 2px solid #b05a8c; font-size: 22px; font-weight: bold; padding: 0px; }");
    ui.addCss(".abtn:hover { background-color: #a64a80; }");
    ui.addCss(".abtn:active { background-color: #d9689f; }");
    ui.addCss(".hot { background-color: #5B7CFA; border-color: #8FA8FF; color: #ffffff; }");
    ui.addCss(".hot:hover { background-color: #5B7CFA; }");
    css2(ui, light, ".padpanel { background-color: #14141e; background-image: linear-gradient(180deg, #1a1a2a, #0e0e16); }", ".padpanel { background-color: #e3e6f0; background-image: linear-gradient(180deg, #eef0f7, #dcdfeb); }");
    css2(ui, light, ".pbtn { display: block; background-color: #1b1b27; color: #ffffff; border-radius: 14px; border: 2px solid #34344c; font-size: 20px; margin-bottom: 10px; padding: 14px 0px; text-align: center; cursor: pointer; }", ".pbtn { display: block; background-color: #ffffff; color: #23233a; border-radius: 14px; border: 2px solid #cfd3e6; font-size: 20px; margin-bottom: 10px; padding: 14px 0px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".pbtn:hover { background-color: #2c2c42; border-color: #5B7CFA; }", ".pbtn:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    // profile cards
    css2(ui, light, ".pcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 18px; box-shadow: 0px 6px 16px rgba(0,0,0,0.45); cursor: pointer; }", ".pcard { background-color: #ffffff; border: 2px solid #d6d9e8; border-radius: 18px; box-shadow: 0px 6px 16px rgba(30,40,90,0.14); cursor: pointer; }");
    css2(ui, light, ".pcard:hover { background-color: #26263a; border-color: #5B7CFA; }", ".pcard:hover { background-color: #f3f5ff; border-color: #5B7CFA; }");
    css2(ui, light, ".padd { background-color: #14141e; border: 1px solid #2a2a3d; border-radius: 14px; }", ".padd { background-color: #f4f5fa; border: 1px solid #d6d9e8; border-radius: 14px; }");
    // text roles
    css2(ui, light, ".tx { color: #ffffff; }", ".tx { color: #1b1b27; }");
    css2(ui, light, ".dim { color: #9a9ab0; }", ".dim { color: #6b6e88; }");
    css2(ui, light, ".hl { color: #8FA8FF; }", ".hl { color: #3b52c4; }");
    css2(ui, light, ".thumb { background-color: #23232f; }", ".thumb { background-color: #dfe2ee; }");
    css2(ui, light, ".ph { color: #55556a; }", ".ph { color: #a0a4bf; }");
    // title bar (TitleBar.os classes + our compact buttons)
    css2(ui, light, ".tb { background-color: #12121c; background-image: linear-gradient(180deg, #1c1c2c, #12121c); border-bottom: 1px solid #2a2a3d; }", ".tb { background-color: #f6f7fb; background-image: linear-gradient(180deg, #ffffff, #eceef6); border-bottom: 1px solid #d6d9e8; }");
    css2(ui, light, ".tb-title { color: #8FA8FF; font-weight: bold; font-size: 16px; }", ".tb-title { color: #3b52c4; font-weight: bold; font-size: 16px; }");
    css2(ui, light, ".tb-btn { color: #e8e8f0; background-color: #12121c; }", ".tb-btn { color: #23233a; background-color: #f6f7fb; }");
    css2(ui, light, ".tb-btn:hover { background-color: #2c2c42; }", ".tb-btn:hover { background-color: #dfe3f1; }");
    ui.addCss(".tb-close:hover { background-color: #c0392b; color: #ffffff; }");
    css2(ui, light, ".tbb { background-color: #23233a; color: #e8e8f0; border-radius: 7px; border: 1px solid #3d3d57; padding: 3px 9px; font-size: 13px; text-align: center; cursor: pointer; white-space: nowrap; }", ".tbb { background-color: #ffffff; color: #23233a; border-radius: 7px; border: 1px solid #c3c8de; padding: 3px 9px; font-size: 13px; text-align: center; cursor: pointer; white-space: nowrap; }");
    css2(ui, light, ".tbb:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".tbb:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    ui.addCss(".tbp { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
    ui.addCss(".tbp:hover { background-color: #6f8cff; }");
    ui.addCss(".tbicon { padding: 0px; }");
}

// ---------- profile cards ----------
let INITB: u8[4];

// Avatar background per profile index.
function avStyle(i: int) => char* {
    if (i == 0) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #5B7CFA;"; }
    if (i == 1) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #e0568c;"; }
    if (i == 2) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #2fa86b;"; }
    if (i == 3) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #e08a2f;"; }
    if (i == 4) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #8a5be0;"; }
    return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #2fa0b8;";
}

// First letter of a profile name, upper case, as a C string in INITB ("?" for non-ASCII).
function initialOf(name: char*) => char* {
    let c: int = name[0];
    if (c >= 97 && c <= 122) { c = c - 32; }
    if (c < 33 || c > 126) { c = 63; }
    INITB[0] = c as u8;
    INITB[1] = 0 as u8;
    return INITB as char*;
}

// ---------- emulation thread ----------
// The window thread (main) does UI, input and drawing. This thread runs the core, feeds the sound, flushes the battery
// save every second and writes the Auto state every 20 s. Whoever touches gb / adv / SAVEBUF holds ctx.em.
// ctx.am serialises every call into the PcmOut (push from this thread, flush/close from the window thread).
struct EmuCtx {
    gb: GB.GameBoy* = nullptr;
    adv: GBA.GameBoyAdvance* = nullptr;
    snd: Audio.PcmOut* = nullptr;
    sp: char* = nullptr;           // battery save path of the running game
    sndOk: bool = false;
    em: Thr.Mutex;                 // guards the cores, SAVEBUF
    am: Thr.Mutex;                 // guards the PcmOut
    fm: Thr.Mutex;                 // guards PSSHOW, so drawing never waits for a slow PS1 frame
    run: Thr.Atomic;               // 1 while the game screen is showing a running game
    quit: Thr.Atomic;
    kind: Thr.Atomic;              // 0 none, 1 GB/GBC, 2 GBA, 3 PS1
    paused: Thr.Atomic;
    fast: Thr.Atomic;
    mute: Thr.Atomic;
    keys: Thr.Atomic;              // held buttons (core bit layout), written by the window thread
    applied: Thr.Atomic;           // buttons already sent to the core; the window thread sets 0 after a reset / new game
    toast: Thr.Atomic;             // set to 1 when the battery save was written
    slot: Thr.Atomic;              // library slot of the running game
    log: Thr.Atomic;               // 1 = print audio / timing problems to the console (--debug or F9)
}

function b2i(b: bool) => i64 {
    if (b) { return 1; }
    return 0;
}

let SND_PUSHES: int = 0;      // debug: sndPush calls / frames offered / frames accepted / pushes that found an empty queue / flushes
let SND_OFFERED: int = 0;
let SND_ACCEPTED: int = 0;
let SND_EMPTY: int = 0;
let SND_FLUSHES: int = 0;
let SND_STATE: int = 0;
let SND_ERRN: int = 0;        // debug: OpenAL error count / last code / open-time errors (direct channels, spatialize)
let SND_ERR: int = 0;
let SND_ESITE: int = 0;       // debug: call site of the last OpenAL error and the error counts of unqueue / bufferData / queue / play
let SND_EUQ: int = 0;
let SND_EBUF: int = 0;
let SND_EQ: int = 0;
let SND_EPL: int = 0;
let SND_ERRD: int = 0;
let SND_ERRS: int = 0;
let SND_PLAYS: int = 0;       // debug: alSourcePlay calls
let SND_LEVEL: int = 0;       // frames queued in the PcmOut after the last push (audio-driven pacing for the PS1)

function sndFlush(c: EmuCtx*) => void {
    if (!c.sndOk) { return; }
    SND_FLUSHES = SND_FLUSHES + 1;
    c.am.lock();
    c.snd.flush();
    c.am.unlock();
    SND_LEVEL = 0;
}

function sndPush(c: EmuCtx*, p: i16*, n: int) => void {
    c.am.lock();
    let q: int = c.snd.queued();
    let got: int = c.snd.push(p, n);
    SND_STATE = c.snd.srcState();
    SND_LEVEL = c.snd.queued();
    SND_PLAYS = c.snd.playCount();
    SND_ERRN = c.snd.errCount();
    SND_ERR = c.snd.lastError();
    SND_ERRD = c.snd.directErr();
    SND_ESITE = c.snd.lastSite();
    SND_EUQ = c.snd.siteErr(2);
    SND_EBUF = c.snd.siteErr(3);
    SND_EQ = c.snd.siteErr(4);
    SND_EPL = c.snd.siteErr(5);
    SND_ERRS = c.snd.spatErr();
    c.am.unlock();
    SND_PUSHES = SND_PUSHES + 1;
    SND_OFFERED = SND_OFFERED + n;
    SND_ACCEPTED = SND_ACCEPTED + got;
    if (q == 0) { SND_EMPTY = SND_EMPTY + 1; }
    if (c.log.load() != 0) {
        if (q == 0) { Console.println("emu: audio underrun (nothing was queued)"); }
        if (got < n) { Console.print("emu: audio overflow, dropped "); Console.print(n - got); Console.println(" frames"); }
    }
}

// ---- debug: records the raw PS1 SPU output (before OpenAL) to ps1_spu_capture.wav so it can be judged by ear ----
// If the WAV sounds clean, the fault is in playback (audio_al.os / pacing); if it is muffled or robotic too, it is in the SPU emulation.
let WAV_CAP: bool = false;        // set to false once the test is done
let WAV_SKIP: int = 0;           // PS1 frames to skip before recording (60 = 1 s), e.g. to start at a game's music
let WAV_MAX: int = 882000;       // i16 values = 10 s of 44.1 kHz stereo
let WAVBUF: i16[882000];
let WAVHDR: u8[44];
let WAV_N: int = 0;
let WAV_DONE: bool = false;

function wavPut32(off: int, v: int) => void {
    WAVHDR[off] = (v & 255) as u8;
    WAVHDR[off + 1] = ((v >> 8) & 255) as u8;
    WAVHDR[off + 2] = ((v >> 16) & 255) as u8;
    WAVHDR[off + 3] = ((v >> 24) & 255) as u8;
}

function wavCapture(p: i16*, frames: int) => void {
    if (WAV_DONE) { return; }
    if (WAV_SKIP > 0) { WAV_SKIP = WAV_SKIP - 1; return; }
    let n: int = frames * 2;
    if (WAV_N + n > WAV_MAX) { n = WAV_MAX - WAV_N; }
    for (let i: int = 0; i < n; i = i + 1) { WAVBUF[WAV_N + i] = p[i]; }
    WAV_N = WAV_N + n;
    if (WAV_N >= WAV_MAX) {
        WAV_DONE = true;
        for (let i: int = 0; i < 44; i = i + 1) { WAVHDR[i] = 0 as u8; }
        WAVHDR[0] = 82 as u8; WAVHDR[1] = 73 as u8; WAVHDR[2] = 70 as u8; WAVHDR[3] = 70 as u8;     // RIFF
        wavPut32(4, 36 + WAV_N * 2);
        WAVHDR[8] = 87 as u8; WAVHDR[9] = 65 as u8; WAVHDR[10] = 86 as u8; WAVHDR[11] = 69 as u8;   // WAVE
        WAVHDR[12] = 102 as u8; WAVHDR[13] = 109 as u8; WAVHDR[14] = 116 as u8; WAVHDR[15] = 32 as u8; // "fmt "
        wavPut32(16, 16);
        WAVHDR[20] = 1 as u8;                // PCM
        WAVHDR[22] = 2 as u8;                // stereo
        wavPut32(24, 44100);
        wavPut32(28, 176400);
        WAVHDR[32] = 4 as u8;                // block align
        WAVHDR[34] = 16 as u8;               // bits
        WAVHDR[36] = 100 as u8; WAVHDR[37] = 97 as u8; WAVHDR[38] = 116 as u8; WAVHDR[39] = 97 as u8; // "data"
        wavPut32(40, WAV_N * 2);
        let f: IO.File;
        if (f.open("ps1_spu_capture.wav", IO.MODE_WRITE)) {
            f.writeBytes(WAVHDR as void*, 44 as u64);
            f.writeBytes(WAVBUF as void*, (WAV_N * 2) as u64);
            f.close();
            Console.println("emu: wrote ps1_spu_capture.wav (10 s of raw SPU output)");
        } else {
            Console.println("emu: could not write ps1_spu_capture.wav");
        }
    }
}

// ---- debug: replaces the PS1 sound with a plain 441 Hz triangle wave on its way to OpenAL ----
// The SPU capture is clean, so this separates the data path (staging, queueing) and the OpenAL device from the SPU:
// a clean tone = data path fine; clicks / warble / dull tone = the fault is in audio_al.os or the OpenAL device / driver.
let TONE_TEST: bool = false;      // set to false once the test is done
let TONEBUF: i16[4096];
let TONE_PH: int = 0;

function toneFill(frames: int) => int {
    let n: int = frames;
    if (n > 2048) { n = 2048; }
    for (let i: int = 0; i < n; i = i + 1) {
        let pos: int = TONE_PH % 100;
        let v: int = 0;
        if (pos < 50) { v = pos * 320 - 8000; } else { v = (100 - pos) * 320 - 8000; }
        TONEBUF[i * 2] = v as i16;
        TONEBUF[i * 2 + 1] = v as i16;
        TONE_PH = TONE_PH + 1;
    }
    return n;
}

// Writer thread for the PS1 Auto state (see ps1AutoState). Keeps running until the program quits and the last job is written.
function asWriteJob() => void {
    let t0: u64 = Time.monotonicNs();
    let sp: Str.String;
    statePath(AS_SLOT, 0, false, &sp);
    let f: IO.File;
    let ok: bool = false;
    if (f.open(sp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(PS1.ps1StatePtr() as void*, AS_SN as u64);
        f.close();
        ok = true;
    }
    if (ok) {
        let tp: Str.String;
        statePath(AS_SLOT, 0, true, &tp);
        let g: IO.File;
        if (g.open(tp.cstr(), IO.MODE_WRITE)) {
            let pp: u8* = &PTHB[0];
            g.writeBytes(pp as void*, 76800 as u64);
            g.writeBytes(TSTAMP2 as void*, 4 as u64);
            g.close();
        }
    }
    AS_WRMS = ((Time.monotonicNs() - t0) / 1000000) as int;
}

function asWriter(arg: void*) => u32 {
    let c: EmuCtx* = arg as EmuCtx*;
    while (c.quit.load() == 0 || AS_BUSY != 0) {
        if (AS_BUSY == 1) {
            asWriteJob();
            if (LOG_EMU && c.log.load() != 0) {
                Console.print("emu: Auto state snapshot ");
                Console.print(AS_SNAPMS);
                Console.print(" ms on the emulation thread, files written in ");
                Console.print(AS_WRMS);
                Console.println(" ms on the writer thread");
            }
            AS_BUSY = 0;
        } else {
            Thr.sleepMs(10);
        }
    }
    return 0;
}

function emuThread(arg: void*) => u32 {
    let c: EmuCtx* = arg as EmuCtx*;
    let last: u64 = Time.monotonicNs();
    let acc: double = 0.0;
    let rtcAcc: double = 0.0;
    let saveAcc: double = 0.0;
    let autoAcc: double = 0.0;
    let frameS: double = 0.0167427;          // same frame time on both machines
    let psNs: u64 = 0;
    let psN: int = 0;
    let psMaxNs: u64 = 0;                    // debug: slowest PS1 frame / longest loop gap in the last second
    let dtMaxMs: int = 0;
    while (c.quit.load() == 0) {
        let now: u64 = Time.monotonicNs();
        let dt: double = ((now - last) as double) / 1000000000.0;
        last = now;
        let dms: int = (dt * 1000.0) as int;
        if (dms > dtMaxMs) { dtMaxMs = dms; }
        if (LOG_EMU && dt > 0.12 && c.log.load() != 0 && c.run.load() != 0) {
            Console.print("emu: thread starved by the OS for ");
            Console.print((dt * 1000.0) as int);
            Console.println(" ms");
        }
        if (dt > 0.25) {
            sndFlush(c);                     // this thread was starved: drop the queued sound and the frame backlog
            acc = 0.0;
        }
        if (dt > 0.1) { dt = 0.1; }
        let kind: int = (c.kind.load()) as int;
        if (c.run.load() == 0 || kind == 0) {
            acc = 0.0;
            saveAcc = 0.0;
            autoAcc = 0.0;
            rtcAcc = 0.0;
            Thr.sleepMs(5);
        } else {
            let paused: bool = c.paused.load() != 0;
            let fast: bool = c.fast.load() != 0;
            let mute: bool = c.mute.load() != 0;
            let todo: int = 0;
            if (paused) {
                acc = 0.0;
            } else if (fast) {
                todo = 6;
                if (kind == 3) { todo = 4; }       // PS1 frames are about 7 ms: 4 per tick is roughly 3x speed
                acc = 0.0;
            } else {
                acc = acc + dt;
                if (acc > 0.1) { acc = 0.1; }
                // PS1: the SPU makes 735 frames per emulated frame, so one frame must last 735 / 44100 s (the shared 0.0167427 s
                // delivered only 43897 of the 44100 frames/s). GB/GBA/GBC keep their own nominal frame time.
                // All cores: the clock follows the sound queue level (target 2560 frames), so the audio device clock, the OS timer
                // and thread jitter can never drain or overfill the queue. Speed changes by 3% at most; pitch is unchanged.
                let frameEff: double = frameS;
                if (kind == 3) { frameEff = 0.0166667; }
                if (c.sndOk && !mute && SND_STATE == 0x1012) {
                    let err: double = ((SND_LEVEL - 4096) as double) / 4096.0;
                    if (err > 1.0) { err = 1.0; }
                    if (err < -1.0) { err = -1.0; }
                    frameEff = frameEff * (1.0 + 0.03 * err);
                }
                while (acc >= frameEff && todo < 4) {
                    acc = acc - frameEff;
                    todo = todo + 1;
                }
            }
            // sound queue nearly dry: run a frame now instead of waiting for the clock (the core is faster than real time)
            if (kind == 3 && todo == 0 && !paused && !fast && c.sndOk && !mute && SND_LEVEL < 2048) { todo = 1; }
            if (kind == 3 && todo > 1 && !fast) { todo = 1; }     // never pile up slow PS1 frames while holding the lock
            let t0: u64 = Time.monotonicNs();
            c.em.lock();
            let t1: u64 = Time.monotonicNs();
            if (c.run.load() != 0 && ((c.kind.load()) as int) == kind) {
                // buttons
                let nkeys: int = 8;
                if (kind == 2) { nkeys = 10; }
                if (kind == 3) { nkeys = 16; }
                let keys: int = (c.keys.load()) as int;
                let ap: int = (c.applied.load()) as int;
                if (keys != ap) {
                    for (let i: int = 0; i < nkeys; i = i + 1) {
                        let m: int = 1 << i;
                        if ((keys & m) != (ap & m)) {
                            if (kind == 3) {
                                PS1.ps1SetButton(i, (keys & m) != 0);
                            } else if (kind == 2) {
                                c.adv.setKey(i, (keys & m) != 0);
                            } else {
                                c.gb.setKey(i, (keys & m) != 0);
                            }
                        }
                    }
                    c.applied.store(keys as i64);
                }
                // frames
                let ffN: int = 0;
                for (let k: int = 0; k < todo; k = k + 1) {
                    if (kind == 3) {
                        let p0: u64 = Time.monotonicNs();
                        PS1.ps1Frame();
                        let fns: u64 = Time.monotonicNs() - p0;
                        psNs = psNs + fns;
                        if (fns > psMaxNs) { psMaxNs = fns; }
                        psN = psN + 1;
                        c.fm.lock();
                        psGrab();
                        c.fm.unlock();
                        if (psN >= 60) {
                            if (LOG_EMU && c.log.load() != 0) {
                                Console.print("SNDDBG pushes="); Console.print(SND_PUSHES);
                                Console.print(" offered="); Console.print(SND_OFFERED);
                                Console.print(" accepted="); Console.print(SND_ACCEPTED);
                                Console.print(" emptyQueue="); Console.print(SND_EMPTY);
                                Console.print(" flushes="); Console.print(SND_FLUSHES);
                                Console.print(" alState="); Console.print(SND_STATE);
                                Console.print(" level="); Console.print(SND_LEVEL);
                                Console.print(" plays="); Console.print(SND_PLAYS);
                                Console.print(" alErrN="); Console.print(SND_ERRN);
                                Console.print(" alErr="); Console.print(SND_ERR);
                                Console.print(" errSite="); Console.print(SND_ESITE);
                                Console.print(" uqErr="); Console.print(SND_EUQ);
                                Console.print(" bufErr="); Console.print(SND_EBUF);
                                Console.print(" qErr="); Console.print(SND_EQ);
                                Console.print(" playErr="); Console.print(SND_EPL);
                                Console.print(" direct="); Console.print(SND_ERRD);
                                Console.print(" spat="); Console.print(SND_ERRS);
                                Console.print(" sndOk="); if (c.sndOk) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" mute="); if (mute) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" fast="); if (fast) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" paused="); if (paused) { Console.print("1"); } else { Console.print("0"); }
                                Console.print(" spuN="); Console.print(PS1.spuAudioCount());
                                Console.print("\n");
                                Console.print("TIMEDBG maxFrameMs="); Console.print((psMaxNs / 1000000) as int);
                                Console.print(" maxLoopMs="); Console.print(dtMaxMs);
                                Console.print("\n");
                                Console.print("ps1: average ms per frame ");
                                Console.print((psNs / 60000000) as int);
                                Console.print("   PC = ");
                                PS1.ps1PrintPC();
                            }
                            psNs = 0;
                            psN = 0;
                            psMaxNs = 0;
                            dtMaxMs = 0;
                        }
                    } else if (kind == 2) {
                        c.adv.runFrame(280896);          // 228 lines of 1232 clocks
                    } else {
                        c.gb.runFrame(70224);
                    }
                    if (fast && kind != 3) {
                        // fast-forward: keep every 6th sample so the sound plays sped up instead of being dropped
                        if (kind == 2) {
                            ffN = decimate(c.adv.audioPtr(), c.adv.audioCount(), 6, ffN);
                            c.adv.audioClear();
                        } else {
                            ffN = decimate(c.gb.audioPtr(), c.gb.audioCount(), 6, ffN);
                            c.gb.audioClear();
                        }
                    }
                }
                if (fast && ffN > 0 && c.sndOk && !mute) { sndPush(c, FFB, ffN); }
                let play: bool = c.sndOk && !mute && !paused && !fast;
                if (kind == 3) {
                    let np: int = PS1.spuAudioCount();
                    if (np > 0) {
                        if (WAV_CAP) { wavCapture(PS1.spuAudioPtr(), np); }
                        if (TONE_TEST) {
                            let tn: int = toneFill(np);
                            if (play) { sndPush(c, TONEBUF, tn); }
                        } else if (fast) {
                            // fast-forward: every 4th stereo frame of the (up to 4) frames run this tick, played sped up
                            if (c.sndOk && !mute && !paused) {
                                let fn: int = decimate(PS1.spuAudioPtr(), np, 4, 0);
                                if (fn > 0) { sndPush(c, FFB, fn); }
                            }
                        } else {
                            if (play) { sndPush(c, PS1.spuAudioPtr(), np); }
                        }
                        PS1.spuAudioClear();
                    }
                } else if (kind == 2) {
                    let ga: int = c.adv.audioCount();
                    if (ga > 0) {
                        if (play) { sndPush(c, c.adv.audioPtr(), ga); }
                        c.adv.audioClear();
                    }
                } else {
                    let na: int = c.gb.audioCount();
                    if (na > 0) {
                        if (play) { sndPush(c, c.gb.audioPtr(), na); }
                        c.gb.audioClear();
                    }
                    rtcAcc = rtcAcc + dt;
                    if (rtcAcc >= 1.0) {
                        let secs: int = rtcAcc as int;
                        c.gb.rtcAdvance(secs);
                        rtcAcc = rtcAcc - (secs as double);
                    }
                }
                // battery save every second when cart RAM changed; Auto state every 20 s
                saveAcc = saveAcc + dt;
                if (saveAcc >= 1.0) {
                    saveAcc = 0.0;
                    if (flushSave(c.gb, c.adv, kind, c.sp, false)) { c.toast.store(1); }
                }
                autoAcc = autoAcc + dt;
                if (autoAcc >= 20.0) {
                    autoAcc = 0.0;
                    if (G_RESUME != 0 && !paused) {
                        if (kind == 3) { ps1AutoState(((c.slot.load()) as int), c.gb, c.adv); }
                        else { saveStateFile(((c.slot.load()) as int), 0, kind, c.gb, c.adv); }
                    }
                }
            }
            c.em.unlock();
            let t2: u64 = Time.monotonicNs();
            if (LOG_EMU && c.log.load() != 0) {
                let waitMs: int = ((t1 - t0) / 1000000) as int;
                let workMs: int = ((t2 - t1) / 1000000) as int;
                if (waitMs > 20) { Console.print("emu: waited "); Console.print(waitMs); Console.println(" ms for the core lock (window thread held it)"); }
                if (workMs > 30) { Console.print("emu: frames + saves took "); Console.print(workMs); Console.print(" ms, frames run "); Console.println(todo); }
            }
            Thr.sleepMs(1);                  // lets the window thread take the lock; also paces the loop
        }
    }
    return 0;
}

function argIs(a: char*, b: char*) => bool {
    let i: int = 0;
    while (a[i] != 0 as char && a[i] == b[i]) { i = i + 1; }
    return a[i] == b[i];
}

function hexApp(s: Str.String*, v: i64) => void {
    let hx: char* = "0123456789ABCDEF";
    for (let i: int = 7; i >= 0; i = i - 1) { s.appendChar(hx[((v >> (i * 4)) & 15) as int]); }
}

function main(argc: int, argv: char**) => int {
    initPalettes();
    let gb: GB.GameBoy;
    let adv: GBA.GameBoyAdvance;
    let savePath: Str.String;
    let sub: Str.String;

    let toastS: Str.String;
    defaultBinds();
    initDataDir(argc, argv);
    migrateLegacy();
    profilesLoad();
    let startScreen: int = 0;
    startScreen = 2;
    let startPath: char* = ROM_PATH;
    let dbg: bool = false;                    // debug mode: --debug on the command line, F9 toggles while running
    for (let ai: int = 1; ai < argc; ai = ai + 1) {
        let av: char* = argv[ai];
        if (argIs(av, "--debug") || argIs(av, "-debug") || argIs(av, "debug")) { dbg = true; } else { startPath = av; }
    }
    let dbgFromCli: bool = dbg;               // --debug given: show the Debug button in the title bar
    adv.setDebug(dbg);
    if (dbg) { Console.println("emu.os debug mode: F9 toggle, D = OAM dump, K = state dump, I = missing SWI info"); }
    let launchSlot: int = -1;
    let startPending: bool = false;
    let sp0: int = startPath[0];
    if (sp0 != 0) { startPending = true; }

    let app: C.Canvas;
    if (!app.init()) { return 2; }
    let win: C.Win* = app.createWindow("Omni Emu", 800, 620 + TB_H);
    if (win == nullptr) {
        app.quit();
        return 3;
    }

    let ui: UI.Ui;
    ui.init(win);
    let root: UI.Node* = ui.root();
    root.style("background-color: #111118;");

    // ---------- custom title bar (must be the first child of root; removes the OS frame) ----------
    let bar: TB.TitleBar;
    bar.init(&ui, win, root, "Omni Emu");
    applyTheme(&ui, root, false);

    // ---------- title bar content: [library tools] [game tools] [spacer] [theme toggle] ----------
    let tools: UI.Node* = bar.content.row();
    tools.gap = 6.0;
    tools.grow = 1.0;
    let lTools: UI.Node* = tools.row();
    lTools.gap = 6.0;
    lTools.grow = 1.0;
    let searchIn: UI.Node* = lTools.input();
    searchIn.width = 170.0;
    searchIn.height = 26.0;
    searchIn.setAttr("data-nodrag", "1");
    let spH: UI.Node* = lTools.box();
    spH.grow = 1.0;
    let profBtn: UI.Node* = tbBtn(lTools, "Profile");
    let addB: UI.Node* = tbBtn(lTools, "Add game");
    let scanB: UI.Node* = tbBtn(lTools, "Scan folder");
    let ctrlB: UI.Node* = tbBtn(lTools, "Controls");
    addB.setAttr("class", "tbb tbp");

    // ---------- library screen ----------
    let libScr: UI.Node* = root.box();
    let libChips: UI.Node* = libScr.row();
    libChips.gap = 8.0;
    libChips.padding = 8.0;
    libChips.setAttr("class", "bar2");
    let cAll: UI.Node* = mkBtn(libChips, "All");
    let cGb: UI.Node* = mkBtn(libChips, "GB");
    let cGbc: UI.Node* = mkBtn(libChips, "GBC");
    let cGba: UI.Node* = mkBtn(libChips, "GBA");
    let cPs1: UI.Node* = mkBtn(libChips, "PS1");
    let cFav: UI.Node* = mkBtn(libChips, "Fav");
    let spC: UI.Node* = libChips.box();
    spC.grow = 1.0;
    let sortB: UI.Node* = mkBtn(libChips, "Sort: Recent");
    let cntL: UI.Node* = libChips.label("");
    cntL.setStyle("padding: 6px 10px;");
    cntL.setAttr("class", "dim");
    let emptyL: UI.Node* = libScr.label("No games here yet. Use Add game or Scan folder, or clear the filter and search.");
    emptyL.setStyle("font-size: 18px; padding: 40px;");
    emptyL.setAttr("class", "dim");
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
            th.setStyle("width: 190px; height: 140px; border-radius: 10px; overflow: hidden;");
            th.setAttr("class", "thumb");
            let ph: UI.Node* = th.label("");
            ph.setStyle("font-size: 28px; padding: 50px 60px;");
            ph.setAttr("class", "ph");
            let im: UI.Node* = th.newChild("img");
            let tb: UI.Node* = r.box();
            tb.setStyle("height: 26px; overflow: hidden; padding-top: 6px;");
            let tl: UI.Node* = tb.label("");
            tl.setStyle("font-size: 16px; font-weight: bold; white-space: nowrap;");
            tl.setAttr("class", "tx");
            let mb: UI.Node* = r.box();
            mb.setStyle("height: 22px; overflow: hidden;");
            let meta: UI.Node* = mb.label("");
            meta.setStyle("white-space: nowrap;");
            meta.setAttr("class", "dim");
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
    prC.width = 580.0;
    let prTitle: UI.Node* = prC.label("Who is playing?");
    prTitle.setStyle("display: block; width: 580px; text-align: center; font-size: 32px; font-weight: bold; padding: 40px 0px 6px 0px;");
    prTitle.setAttr("class", "tx");
    let prSub: UI.Node* = prC.label("Pick a profile to open its games, settings and saves.");
    prSub.setStyle("display: block; width: 580px; text-align: center; font-size: 15px; padding: 0px 0px 30px 0px;");
    prSub.setAttr("class", "dim");
    let profBN: UI.Node*[6];
    let profAvN: UI.Node*[6];
    let profInN: UI.Node*[6];
    let profNmN: UI.Node*[6];
    for (let pr: int = 0; pr < 2; pr = pr + 1) {
        let prr: UI.Node* = prC.row();
        prr.gap = 16.0;
        for (let pc: int = 0; pc < 3; pc = pc + 1) {
            let i: int = pr * 3 + pc;
            let card: UI.Node* = prr.box();
            card.setStyle("width: 180px; height: 134px; padding: 18px 0px 0px 0px; margin-bottom: 16px;");
            card.setAttr("class", "pcard");
            let av: UI.Node* = card.box();
            av.setStyle(avStyle(i));
            let ini: UI.Node* = av.label("");
            ini.setStyle("display: block; width: 64px; text-align: center; font-size: 30px; font-weight: bold; color: #ffffff; padding: 14px 0px 0px 0px;");
            let nm: UI.Node* = card.label("");
            nm.setStyle("display: block; width: 180px; height: 24px; text-align: center; font-size: 18px; font-weight: bold; white-space: nowrap; overflow: hidden; padding: 14px 0px 0px 0px;");
            nm.setAttr("class", "tx");
            profBN[i] = card;
            profAvN[i] = av;
            profInN[i] = ini;
            profNmN[i] = nm;
        }
    }
    let prAddBox: UI.Node* = prC.box();
    prAddBox.setStyle("width: 560px; padding: 14px 10px 14px 10px;");
    prAddBox.setAttr("class", "padd");
    let prAddL: UI.Node* = prAddBox.label("Add a profile");
    prAddL.setStyle("display: block; font-size: 14px; padding: 0px 0px 8px 2px;");
    prAddL.setAttr("class", "dim");
    let prAdd: UI.Node* = prAddBox.row();
    prAdd.gap = 10.0;
    let nameIn: UI.Node* = prAdd.input();
    nameIn.width = 380.0;
    let addPB: UI.Node* = mkBtn(prAdd, "Add profile");
    addPB.width = 150.0;
    addPB.setAttr("class", "btn primary");
    let prHint: UI.Node* = prC.label("A new profile starts with the same games, empty stats and its own saves. Up to 6 profiles.");
    prHint.setStyle("display: block; width: 580px; text-align: center; font-size: 13px; padding: 14px 0px;");
    prHint.setAttr("class", "dim");

    // ---------- controls screen (key bindings of the active profile) ----------
    let ctrlScr: UI.Node* = root.box();
    let ctrlHead: UI.Node* = ctrlScr.row();
    ctrlHead.gap = 10.0;
    ctrlHead.padding = 12.0;
    let ctrlBack: UI.Node* = mkBtn(ctrlHead, "< Library");
    let ctrlReset: UI.Node* = mkBtn(ctrlHead, "Reset to defaults");
    let ctrlTitle: UI.Node* = ctrlHead.label("Controls");
    ctrlTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    ctrlTitle.setAttr("class", "tx");
    let ctrlMsg: UI.Node* = ctrlScr.label("");
    ctrlMsg.setStyle("padding: 4px 16px 10px 16px;");
    ctrlMsg.setAttr("class", "dim");
    let ctrlBN: UI.Node*[22];
    for (let rr: int = 0; rr < 11; rr = rr + 1) {
        let crow: UI.Node* = ctrlScr.row();
        crow.gap = 12.0;
        crow.padding = 4.0;
        for (let cc: int = 0; cc < 2; cc = cc + 1) {
            let cbn: UI.Node* = mkBtn(crow, "");
            cbn.width = 330.0;
            cbn.height = 38.0;
            ctrlBN[rr * 2 + cc] = cbn;
        }
    }

    // ---------- save states screen ----------
    let stScr: UI.Node* = root.box();
    let stHead: UI.Node* = stScr.row();
    stHead.gap = 10.0;
    stHead.padding = 12.0;
    let stBack: UI.Node* = mkBtn(stHead, "< Game");
    let stResB: UI.Node* = mkBtn(stHead, "Auto-resume: on");
    let stTitle: UI.Node* = stHead.label("Save states");
    stTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    stTitle.setAttr("class", "tx");
    let stMsg: UI.Node* = stScr.label("");
    stMsg.setStyle("padding: 4px 16px 10px 16px;");
    stMsg.setAttr("class", "dim");
    let stImN: UI.Node*[8];
    let stPhN: UI.Node*[8];
    let stCardN: UI.Node*[8];
    let stTtlN: UI.Node*[8];
    let stMetaN: UI.Node*[8];
    let stSaveB: UI.Node*[8];
    let stLoadB: UI.Node*[8];
    let stTex: u32[8];
    for (let rr: int = 0; rr < 2; rr = rr + 1) {
        let sgr: UI.Node* = stScr.row();
        sgr.gap = 12.0;
        sgr.padding = 6.0;
        for (let cc: int = 0; cc < 4; cc = cc + 1) {
            let si: int = rr * 4 + cc;
            let sc: UI.Node* = sgr.box();
            sc.setStyle("width: 182px; height: 232px; padding: 8px;");
            sc.setAttr("class", "gcard");
            let sth: UI.Node* = sc.box();
            sth.setStyle("width: 166px; height: 124px; border-radius: 10px; overflow: hidden;");
            sth.setAttr("class", "thumb");
            let sph: UI.Node* = sth.label("");
            sph.setStyle("font-size: 18px; padding: 46px 40px;");
            sph.setAttr("class", "ph");
            let sim: UI.Node* = sth.newChild("img");
            let stb: UI.Node* = sc.box();
            stb.setStyle("height: 26px; overflow: hidden; padding-top: 6px;");
            let stl: UI.Node* = stb.label("");
            stl.setStyle("font-size: 16px; font-weight: bold; white-space: nowrap;");
            stl.setAttr("class", "tx");
            let smb: UI.Node* = sc.box();
            smb.setStyle("height: 22px; overflow: hidden;");
            let smeta: UI.Node* = smb.label("");
            smeta.setStyle("white-space: nowrap;");
            smeta.setAttr("class", "dim");
            let sbr: UI.Node* = sc.row();
            sbr.gap = 6.0;
            let ssv: UI.Node* = mkBtn(sbr, "Save");
            ssv.width = 76.0;
            let sld: UI.Node* = mkBtn(sbr, "Load");
            sld.width = 76.0;
            stCardN[si] = sc;
            stImN[si] = sim;
            stPhN[si] = sph;
            stTtlN[si] = stl;
            stMetaN[si] = smeta;
            stSaveB[si] = ssv;
            stLoadB[si] = sld;
            stTex[si] = 0;
        }
    }

    // ---------- game screen ----------
    let gameScr: UI.Node* = root.box();
    // Game controls live in the title bar too (no second toolbar row)
    let gTools: UI.Node* = tools.row();
    gTools.gap = 6.0;
    gTools.grow = 1.0;
    let backB: UI.Node* = tbBtn(gTools, "< Library");
    let gTitle: UI.Node* = gTools.label("");
    gTitle.grow = 1.0;
    gTitle.setStyle("font-size: 15px; font-weight: bold; padding: 3px 8px; min-width: 0px; overflow: hidden; white-space: nowrap;");
    gTitle.setAttr("class", "tx");
    let pauseB: UI.Node* = tbBtn(gTools, "Pause");
    let resetB: UI.Node* = tbBtn(gTools, "Reset");
    let muteB: UI.Node* = tbBtn(gTools, "Mute");
    let fastB: UI.Node* = tbBtn(gTools, "Fast");
    let palB: UI.Node* = tbBtn(gTools, "Colour");
    let saveB: UI.Node* = tbBtn(gTools, "States");      // opens the save-state slots; the Save / Load keys use the selected slot
    let loadB: UI.Node* = tbBtn(gTools, "Load");
    loadB.setAttr("hidden", "hidden");
    let padB: UI.Node* = tbBtn(gTools, "Pad");
    gTools.setAttr("hidden", "hidden");
    let gSpc: UI.Node* = tools.box();
    gSpc.grow = 1.0;
    let dbgB: UI.Node* = tbBtn(tools, "Debug: off");
    if (dbg) { dbgB.setText("Debug: ON"); }
    let sunB: UI.Node* = tools.box();
    sunB.width = 34.0;
    sunB.height = 26.0;
    sunB.setAttr("class", "tbb tbicon");
    sunB.setAttr("data-nodrag", "1");
    let sunIm: UI.Node* = sunB.newChild("img");
    sunIm.setStyle("width: 24px; height: 24px; margin-left: 4px; margin-top: 1px;");
    sunIm.markStyle();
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
    let spMid: UI.Node* = mid.box();
    spMid.width = 10.0;
    spMid.height = 44.0;
    let mr1b: UI.Node* = mid.row();
    mr1b.padding = 2.0;
    mr1b.gap = 10.0;
    let pL2: UI.Node* = padBtn(mr1b, "L2", 110.0, 40.0, "padb");
    let pR2: UI.Node* = padBtn(mr1b, "R2", 110.0, 40.0, "padb");
    mr1b.setAttr("hidden", "hidden");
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
    let spR1: UI.Node* = rr1.box();
    spR1.width = 86.0;
    spR1.height = 76.0;
    let pTri: UI.Node* = padBtn(rr1, "Tri", 76.0, 76.0, "abtn");
    pTri.setAttr("hidden", "hidden");
    let pA: UI.Node* = padBtn(rr1, "A", 76.0, 76.0, "abtn");
    let rr2: UI.Node* = rbox.row();
    rr2.padding = 2.0;
    rr2.gap = 10.0;
    let pB: UI.Node* = padBtn(rr2, "B", 76.0, 76.0, "abtn");
    let pSq: UI.Node* = padBtn(rr2, "Sq", 76.0, 76.0, "abtn");
    pSq.setAttr("hidden", "hidden");
    gameScr.setAttr("hidden", "hidden");
    padRow.setAttr("hidden", "hidden");
    ctrlScr.setAttr("hidden", "hidden");
    stScr.setAttr("hidden", "hidden");
    if (startScreen == 2) { libScr.setAttr("hidden", "hidden"); lTools.setAttr("hidden", "hidden"); } else { profScr.setAttr("hidden", "hidden"); gSpc.setAttr("hidden", "hidden"); }

    let snd: Audio.PcmOut;
    let sndOk: bool = snd.open(44100);
    let ctx: EmuCtx;
    ctx.gb = &gb;
    ctx.adv = &adv;
    ctx.snd = &snd;
    ctx.sndOk = sndOk;
    ctx.em.init();
    ctx.am.init();
    ctx.fm.init();
    let th: Thr.Thread;
    let thOk: bool = Thr.spawnThread(emuThread, (&ctx) as void*, &th);
    if (!thOk) { Console.println("Could not start the emulation thread"); }
    let wth: Thr.Thread;
    let wOk: bool = Thr.spawnThread(asWriter, (&ctx) as void*, &wth);
    AS_OK = wOk;
    let screen: int = startScreen;           // 0 library, 1 game, 2 profiles
    let kind: int = 0;             // 0 none, 1 GB/GBC, 2 GBA
    let curSlot: int = -1;
    let mute: bool = (G_MUTE != 0);
    let paused: bool = false;
    let fastOn: bool = false;
    let padOn: bool = (G_PAD != 0);
    let pal: int = G_PAL;
    let prevKeys: int = 0;
    let prevKb: int = 0;                    // keyboard-only bits of the last frame (for the pad highlight)
    let padN: UI.Node*[21];                // pad buttons by logical index: R L U D A B Select Start L R
    padN[0] = pR; padN[1] = pL; padN[2] = pU; padN[3] = pD; padN[4] = pA;
    padN[5] = pB; padN[6] = pSel; padN[7] = pSta; padN[8] = pLs; padN[9] = pRs;
    padN[17] = pTri; padN[18] = pSq; padN[19] = pL2; padN[20] = pR2;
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
    let ctrlWait: int = -1;                // action waiting for a key on the Controls screen, -1 = none
    let ctrlDirty: bool = true;
    let stDirty: bool = true;
    let autoAcc: double = 0.0;
    let rebind: bool = true;
    let lastNvis: int = -1;
    let lastCols: int = -1;
    let lastSel: int = -1;
    let lastMid: int = -1;
    let light: bool = false;
    let iconDirty: bool = true;
    let iconId: u32 = 0;
    let last: u64 = Time.monotonicNs();
    let frameS: double = 0.0167427;          // same frame time on both machines
    if (mute) { muteB.setText("Unmute"); }
    if (padOn) { padB.setText("Pad: on"); }

    while (app.frame()) {
        if (win.isOpen) {
            ui.frame();
            bar.update();
            let pen: C.Pen2D* = win.context2d();
            let now: u64 = Time.monotonicNs();
            let dt: double = ((now - last) as double) / 1000000000.0;
            last = now;
            if (dt > 0.1) { dt = 0.1; }
            let nowS: int = Time.unixSeconds() as int;
            let wW: int = win.width();
            let winH: int = win.height();       // full window height (pen.* coordinates)
            let wH: int = winH - TB_H;          // height below the title bar (all layout maths)
            let goLib: bool = false;

            if (win.keyPressed(298) || dbgB.clicked) {
                dbg = !dbg;
                if (dbg) { dbgB.setText("Debug: ON"); } else { dbgB.setText("Debug: off"); }
                adv.setDebug(dbg);
                ctx.em.lock();
                PS1.ps1SetDebug(dbg);
                ctx.em.unlock();
                if (dbg) { toastTxt = "Debug mode ON (logs go to the console)"; } else { toastTxt = "Debug mode off"; }
                toastT = 2.0;
            }
            if (sunB.clicked) {
                light = !light;
                applyTheme(&ui, root, light);
                iconDirty = true;
            }
            if (iconDirty) {
                paintIcon(light);
                if (iconId != 0) { pen.freeImage(iconId); }
                iconId = pen.createImage(ICON, 24, 24);
                sunIm.imgId = iconId;
                sunIm.imgW = 24;
                sunIm.imgH = 24;
                sunIm.markStyle();
                iconDirty = false;
            }

            if (startPending && screen == 0) {
                startPending = false;
                launchSlot = libAdd(startPath);
                libSave();
            }

            // ---- start a game ----
            if (launchSlot >= 0 && screen == 0) {
                gameFile(launchSlot, "saves", ".sav", &savePath);
                ctx.em.lock();
                kind = loadGame(&gb, &adv, pathAt(launchSlot), &savePath);
                if (kind == 3) { PS1.ps1SetDebug(dbg); }
                ctx.em.unlock();
                if (kind != 0) {
                    curSlot = launchSlot;
                    ctx.kind.store(kind as i64);
                    ctx.sp = savePath.cstr();
                    ctx.slot.store(curSlot as i64);
                    ctx.applied.store(0);
                    LPLAYS[curSlot] = LPLAYS[curSlot] + 1;
                    LLAST[curSlot] = nowS;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    sndFlush(&ctx);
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
                    lTools.setAttr("hidden", "hidden");
                    gameScr.removeAttr("hidden");
                    gTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    if (padOn) { padRow.removeAttr("hidden"); } else { padRow.setAttr("hidden", "hidden"); }
                    saveB.removeAttr("hidden");
                    if (kind >= 2) {
                        pLs.removeAttr("hidden");
                        pRs.removeAttr("hidden");
                    } else {
                        pLs.setAttr("hidden", "hidden");
                        pRs.setAttr("hidden", "hidden");
                    }
                    if (kind == 3) {
                        pLs.setText("L1"); pRs.setText("R1"); pA.setText("X"); pB.setText("O");
                        spMid.setAttr("hidden", "hidden"); mr1b.removeAttr("hidden");
                        spR1.setAttr("hidden", "hidden"); pTri.removeAttr("hidden"); pSq.removeAttr("hidden");
                    } else {
                        pLs.setText("L"); pRs.setText("R"); pA.setText("A"); pB.setText("B");
                        spMid.removeAttr("hidden"); mr1b.setAttr("hidden", "hidden");
                        spR1.removeAttr("hidden"); pTri.setAttr("hidden", "hidden"); pSq.setAttr("hidden", "hidden");
                    }
                    screen = 1;
                    STSLOT = 1;
                    autoAcc = 0.0;
                    if (G_RESUME != 0 && stateExists(curSlot, 0)) {
                        if (loadStateFile(curSlot, 0, kind, &gb, &adv) == 1) {
                            // the battery save file is the truth for cart RAM / flash: the Auto state can be up to 20 s older
                            if (kind == 2) {
                                loadGbaSave(&adv, savePath.cstr());
                            } else if (kind == 1 && gb.battery && gb.ramBytes > 0) {
                                let rp0: u8* = gb.ramPtr();
                                for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp0[i] = SAVEBUF[i]; }
                            }
                            gb.audioClear();
                            adv.audioClear();
                            sndFlush(&ctx);
                            acc = 0.0;
                            toastTxt = "Resumed where you left off";
                            toastT = 2.5;
                        }
                    }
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
                            let pnm: UI.Node* = profNmN[i];
                            let pin: UI.Node* = profInN[i];
                            pnm.setText(profName(i));
                            pin.setText(initialOf(profName(i)));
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
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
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
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    profScr.removeAttr("hidden");
                }
                if (ctrlB.clicked) {
                    libSave();
                    screen = 3;
                    ctrlWait = -1;
                    ctrlDirty = true;
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    ctrlScr.removeAttr("hidden");
                }
                if (cAll.clicked) { G_FILT = -1; viewDirty = true; }
                if (cGb.clicked) { G_FILT = 0; viewDirty = true; }
                if (cGbc.clicked) { G_FILT = 1; viewDirty = true; }
                if (cGba.clicked) { G_FILT = 2; viewDirty = true; }
                if (cPs1.clicked) { G_FILT = 4; viewDirty = true; }
                if (cFav.clicked) { G_FILT = 3; viewDirty = true; }
                if (sortB.clicked) { G_SORT = (G_SORT + 1) % 3; viewDirty = true; }
                if (searchIn.changed) { viewDirty = true; }

                if (addB.clicked) {
                    let pick: char* = D.openFile("Open ROM", "Games", "*.gb;*.gbc;*.gba;*.exe;*.psexe;*.psx;*.bin");
                    let pc: int = pick[0];
                    if (pc != 0) {
                        launchSlot = libAdd(pick);
                        libSave();
                        if (launchSlot < 0) { toastTxt = "Library is full (400 games)"; toastT = 3.0; }
                    }
                }
                if (scanB.clicked) {
                    let fold: char* = D.pickFolder("Choose your ROM folder");
                    let fc: int = fold[0];
                    if (fc != 0) {
                        SKIPPED = 0;
                        let cnt: int = scanFolder(fold, 0);
                        libSave();
                        viewDirty = true;
                        toastTxt = `Added ${cnt} games`;
                        if (SKIPPED > 0) { toastTxt = `Added ${cnt} games, skipped ${SKIPPED} (library full)`; }
                        toastT = 3.0;
                    }
                }
                if (viewDirty) {
                    rebuildView(searchIn.getValue());
                    chipOn(cAll, G_FILT == -1);
                    chipOn(cGb, G_FILT == 0);
                    chipOn(cGbc, G_FILT == 1);
                    chipOn(cGba, G_FILT == 2);
                    chipOn(cPs1, G_FILT == 4);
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
                                if (plat == 3) { pn = "PS1"; cs = "background-color: #5A5F6E; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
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
            } else if (screen == 3) {
                // ================= CONTROLS =================
                let leave: bool = false;
                if (ctrlWait >= 0) {
                    let capKey: int = -1;
                    if (win.keyPressed(256)) {
                        ctrlWait = -1;
                        ctrlDirty = true;
                    } else {
                        for (let kc: int = 32; kc <= 348; kc = kc + 1) {
                            if (capKey < 0 && win.keyPressed(kc)) { capKey = kc; }
                        }
                    }
                    if (capKey == 298) {
                        toastTxt = "F9 is reserved for debug mode, pick another key";
                        toastT = 2.5;
                    } else if (capKey >= 0) {
                        let oldKey: int = BIND[ctrlWait];
                        let swapped: int = -1;
                        for (let k: int = 0; k < NACT; k = k + 1) {
                            if (k != ctrlWait && BIND[k] == capKey) {
                                BIND[k] = oldKey;
                                swapped = k;
                            }
                        }
                        BIND[ctrlWait] = capKey;
                        settingsSave();
                        toastS.clear();
                        toastS.append(actionName(ctrlWait));
                        toastS.append(" = ");
                        keyName(capKey, &toastS);
                        if (swapped >= 0) {
                            toastS.append("   (swapped with ");
                            toastS.append(actionName(swapped));
                            toastS.append(")");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 3.0;
                        ctrlWait = -1;
                        ctrlDirty = true;
                    }
                } else if (win.keyPressed(256) || ctrlBack.clicked) {
                    leave = true;
                }
                for (let i: int = 0; i < NACT; i = i + 1) {
                    let cb: UI.Node* = ctrlBN[i];
                    if (cb.clicked) {
                        ctrlWait = i;
                        ctrlDirty = true;
                    }
                }
                if (ctrlReset.clicked) {
                    defaultBinds();
                    settingsSave();
                    ctrlWait = -1;
                    ctrlDirty = true;
                    toastTxt = "Controls reset to the defaults";
                    toastT = 2.5;
                }
                if (ctrlDirty) {
                    for (let i: int = 0; i < NACT + 1; i = i + 1) {
                        let cb: UI.Node* = ctrlBN[i];
                        if (i < NACT) {
                            cb.removeAttr("hidden");
                            sub.clear();
                            sub.append(actionName(i));
                            sub.append(":  ");
                            if (i == ctrlWait) {
                                sub.append("press a key...");
                                cb.setAttr("class", "btn primary");
                            } else {
                                keyName(BIND[i], &sub);
                                cb.setAttr("class", "btn");
                            }
                            cb.setText(sub.cstr());
                        } else {
                            cb.setAttr("hidden", "hidden");
                        }
                    }
                    if (ctrlWait >= 0) {
                        sub.clear();
                        sub.append("Press the new key for ");
                        sub.append(actionName(ctrlWait));
                        sub.append("   (Esc cancels)");
                        ctrlMsg.setText(sub.cstr());
                    } else {
                        sub.clear();
                        sub.append("Profile: ");
                        sub.append(profName(PROF));
                        sub.append("   |   Click an action, then press the key to use. A key that is already in use is swapped.");
                        ctrlMsg.setText(sub.cstr());
                    }
                    ctrlDirty = false;
                }
                if (leave) {
                    ctrlWait = -1;
                    ctrlScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 0;
                    rebind = true;
                    lastSel = -1;
                }
            } else if (screen == 4) {
                // ================= SAVE STATES =================
                let stLeave: bool = false;
                if (win.keyPressed(256) || stBack.clicked) { stLeave = true; }
                if (stResB.clicked) {
                    if (G_RESUME != 0) { G_RESUME = 0; } else { G_RESUME = 1; }
                    settingsSave();
                    stDirty = true;
                }
                for (let i: int = 0; i < 8; i = i + 1) {
                    let sb: UI.Node* = stSaveB[i];
                    let lb: UI.Node* = stLoadB[i];
                    if (sb.clicked) {
                        STSLOT = i;
                        toastS.clear();
                        ctx.em.lock();
                        let ss2: bool = saveStateFile(curSlot, i, kind, &gb, &adv);
                        ctx.em.unlock();
                        if (ss2) {
                            toastS.append("Saved to ");
                            slotLabel(i, &toastS);
                        } else {
                            toastS.append("Could not save the state");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 2.0;
                        stDirty = true;
                    }
                    if (lb.clicked) {
                        ctx.em.lock();
                        let lr2: int = loadStateFile(curSlot, i, kind, &gb, &adv);
                        if (lr2 == 1) {
                            gb.audioClear();
                            adv.audioClear();
                        }
                        ctx.em.unlock();
                        toastS.clear();
                        if (lr2 == 1) {
                            STSLOT = i;
                            sndFlush(&ctx);
                            acc = 0.0;
                            toastS.append("Loaded ");
                            slotLabel(i, &toastS);
                            stLeave = true;
                        } else if (lr2 == 0) {
                            slotLabel(i, &toastS);
                            toastS.append(" is empty");
                        } else {
                            toastS.append("That state file does not fit this game");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 2.5;
                    }
                }
                if (stDirty && !stLeave) {
                    for (let i: int = 0; i < 8; i = i + 1) {
                        if (stTex[i] != 0) { pen.freeImage(stTex[i]); }
                        stTex[i] = loadStateThumb(curSlot, i, pen);
                        let stWhen: int = ST_WHEN;
                        let has: bool = stateExists(curSlot, i);
                        let scard: UI.Node* = stCardN[i];
                        if (i == STSLOT) { scard.setAttr("class", "gcard pgb sel"); } else { scard.setAttr("class", "gcard"); }
                        sub.clear();
                        slotLabel(i, &sub);
                        if (i == STSLOT) { sub.append("  (quick)"); }
                        let stl2: UI.Node* = stTtlN[i];
                        stl2.setText(sub.cstr());
                        sub.clear();
                        if (!has) {
                            sub.append("Empty");
                        } else if (stWhen > 0) {
                            fmtAgo(stWhen, nowS, &sub);
                        } else {
                            sub.append("Saved");
                        }
                        let smt: UI.Node* = stMetaN[i];
                        smt.setText(sub.cstr());
                        let sim2: UI.Node* = stImN[i];
                        let sph2: UI.Node* = stPhN[i];
                        if (stTex[i] != 0) {
                            let ist: char* = "width: 138px; height: 124px; margin-left: 14px;";
                            let iw: int = 138;
                            let ih: int = 124;
                            if (kind == 2) { ist = "width: 166px; height: 111px; margin-top: 6px;"; iw = 166; ih = 111; }
                            sim2.imgId = stTex[i];
                            sim2.imgW = iw;
                            sim2.imgH = ih;
                            sim2.setStyle(ist);
                            sim2.markStyle();
                            sim2.removeAttr("hidden");
                            sph2.setAttr("hidden", "hidden");
                        } else {
                            if (has) { sph2.setText("No preview"); } else { sph2.setText("Empty"); }
                            sph2.removeAttr("hidden");
                            sim2.setAttr("hidden", "hidden");
                        }
                    }
                    if (G_RESUME != 0) { stResB.setText("Auto-resume: on"); } else { stResB.setText("Auto-resume: off"); }
                    stMsg.setText("Save writes the current game into a slot, Load restores it. The quick keys use the slot marked (quick). Auto is the resume point.");
                    stDirty = false;
                }
                if (stLeave) {
                    for (let i: int = 0; i < 8; i = i + 1) {
                        if (stTex[i] != 0) { pen.freeImage(stTex[i]); }
                        stTex[i] = 0;
                    }
                    stScr.setAttr("hidden", "hidden");
                    gameScr.removeAttr("hidden");
                    gTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 1;
                    acc = 0.0;
                    prevKeys = 0;
                }
            } else {
                // ================= GAME =================
                if (win.keyPressed(256) || backB.clicked) { goLib = true; }

                if (pauseB.clicked || win.keyPressed(BIND[13])) {
                    paused = !paused;
                    if (paused) { pauseB.setText("Resume"); } else { pauseB.setText("Pause"); }
                    if (paused) {
                        ctx.em.lock();
                        flushSave(&gb, &adv, kind, savePath.cstr(), false);
                        ctx.em.unlock();
                    }
                }
                if (resetB.clicked || win.keyPressed(BIND[14])) {
                    ctx.em.lock();
                    if (kind == 3) {
                        if (!psStart(pathAt(curSlot))) { toastTxt = "Could not restart"; toastT = 2.0; }
                        PS1.ps1SetDebug(dbg);
                    } else if (kind == 2) {
                        adv.reset();
                    } else {
                        syncSave(&gb, savePath.cstr(), false);
                        gb.reset();
                        if (gb.battery && gb.ramBytes > 0) {
                            let rp: u8* = gb.ramPtr();
                            for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp[i] = SAVEBUF[i]; }
                        }
                    }
                    ctx.applied.store(0);
                    ctx.em.unlock();
                    sndFlush(&ctx);
                    prevKeys = 0;
                }
                if (muteB.clicked || win.keyPressed(BIND[15])) {
                    mute = !mute;
                    if (mute) { muteB.setText("Unmute"); G_MUTE = 1; } else { muteB.setText("Mute"); G_MUTE = 0; }
                }
                if (fastB.clicked) {
                    fastOn = !fastOn;
                    if (fastOn) { fastB.setText("Normal"); } else { fastB.setText("Fast"); }
                }
                if (palB.clicked || win.keyPressed(BIND[16])) {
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

                if (kind == 3 && win.keyPressed(299)) {
                    let shp: Str.String;
                    dataRoot(&shp);
                    shp.append("/ps1_shot.bmp");
                    ctx.fm.lock();
                    let shotOk: bool = psShot(shp.cstr());
                    ctx.fm.unlock();
                    if (shotOk) {
                        toastTxt = "Screenshot: ps1_shot.bmp in the data folder";
                        Console.println(shp.cstr());
                    } else {
                        toastTxt = "Could not save the screenshot";
                    }
                    toastT = 3.0;
                }
                if (saveB.clicked) {
                    screen = 4;
                    stDirty = true;
                    gameScr.setAttr("hidden", "hidden");
                    gTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    stScr.removeAttr("hidden");
                }
                if (win.keyPressed(BIND[11])) {
                    ctx.em.lock();
                    let qs: bool = saveStateFile(curSlot, STSLOT, kind, &gb, &adv);
                    ctx.em.unlock();
                    if (qs) {
                        toastS.clear();
                        toastS.append("State saved to ");
                        slotLabel(STSLOT, &toastS);
                        toastS.append(" (");
                        keyName(BIND[12], &toastS);
                        toastS.append(" loads it)");
                        toastTxt = toastS.cstr();
                    } else {
                        toastTxt = "Could not save the state";
                    }
                    toastT = 2.0;
                }
                if (win.keyPressed(BIND[12])) {
                    ctx.em.lock();
                    let lr: int = loadStateFile(curSlot, STSLOT, kind, &gb, &adv);
                    if (lr == 1) {
                        gb.audioClear();
                        adv.audioClear();
                    }
                    ctx.em.unlock();
                    if (lr == 1) {
                        sndFlush(&ctx);
                        acc = 0.0;
                        toastS.clear();
                        toastS.append("State loaded from ");
                        slotLabel(STSLOT, &toastS);
                        toastTxt = toastS.cstr();
                    } else if (lr == 0) {
                        toastS.clear();
                        slotLabel(STSLOT, &toastS);
                        toastS.append(" is empty (");
                        keyName(BIND[11], &toastS);
                        toastS.append(" saves to it)");
                        toastTxt = toastS.cstr();
                    } else {
                        toastTxt = "That state file does not fit this game";
                    }
                    toastT = 2.5;
                }

                // picture size: largest fit between the toolbar and the pad
                let padH: int = 0;
                if (padOn) { padH = PAD_H; }
                let midH: int = wH - padH;
                if (midH < 40) { midH = 40; }
                if (midH != lastMid) {
                    lastMid = midH;
                    gMid.height = midH as float;
                    gMid.dirty();
                }
                let scrW: int = 160;
                let scrH: int = 144;
                if (kind == 2) { scrW = 240; scrH = 160; }
                if (kind == 3) { scrW = 320; scrH = 240; }    // 4:3 whatever the PS1 resolution is
                let areaW: float = wW as float;
                let areaH: float = midH as float;
                let sc: float = (areaW - 16.0) / (scrW as float);      // 8px margin each side: the 6px bezel is drawn outside the picture
                let scY: float = (areaH - 16.0) / (scrH as float);
                if (scY < sc) { sc = scY; }
                let w: float = (scrW as float) * sc;
                let h: float = (scrH as float) * sc;
                let ox: float = (areaW - w) / 2.0;
                let oy: float = (TB_H as float) + (areaH - h) / 2.0;

                if (kind == 2 && dbg && win.keyPressed(68)) { adv.dumpOam(); }
                if (kind == 2 && dbg && win.keyPressed(75)) { adv.dumpState(); }
                if (kind == 2 && dbg && win.keyPressed(73)) { Console.print("last missing swi: "); Console.print(adv.lastSwi); Console.print("  missed calls: "); Console.println(adv.swiMiss); }
                let nkeys: int = 8;
                if (kind >= 2) { nkeys = 10; }
                let cur: int = 0;
                for (let u: int = 0; u < NACT; u = u + 1) {
                    let nb0: int = nativeBit(kind, u);          // -1 for the non-button actions 10..16
                    if (nb0 >= 0 && win.keyDown(BIND[u])) { cur = cur | (1 << nb0); }
                }
                G_MOUSE = win.mouseDown();
                let kb: int = cur;
                if (padOn && kb != prevKb) {
                    // light up the on-screen button while its keyboard key is held
                    let kchg: int = kb ^ prevKb;
                    for (let u: int = 0; u < NACT; u = u + 1) {
                        let nb: int = nativeBit(kind, u);
                        if (nb >= 0 && (kchg & (1 << nb)) != 0) {
                            let hn: UI.Node* = padN[u];
                            let b0: char* = "padb";
                            let h0: char* = "padb hot";
                            if (u == 4 || u == 5) { b0 = "abtn"; h0 = "abtn hot"; }
                            if ((kb & (1 << nb)) != 0) { hn.setAttr("class", h0); } else { hn.setAttr("class", b0); }
                        }
                    }
                }
                prevKb = kb;
                if (padOn) {
                    cur = cur | padBit(kind, 0, pR) | padBit(kind, 1, pL) | padBit(kind, 2, pU) | padBit(kind, 3, pD);
                    cur = cur | padBit(kind, 4, pA) | padBit(kind, 5, pB) | padBit(kind, 6, pSel) | padBit(kind, 7, pSta);
                    cur = cur | padBit(kind, 8, pLs) | padBit(kind, 9, pRs);
                    cur = cur | padBit(kind, 17, pTri) | padBit(kind, 18, pSq) | padBit(kind, 19, pL2) | padBit(kind, 20, pR2);
                }
                ctx.keys.store(cur as i64);
                prevKeys = cur;

                let fast: bool = fastOn || win.keyDown(BIND[10]);
                ctx.fast.store(b2i(fast));
                ctx.paused.store(b2i(paused));
                ctx.mute.store(b2i(mute));
                ctx.log.store(b2i(dbg));
                if (ctx.toast.load() != 0) {
                    ctx.toast.store(0);
                    toastTxt = "Game saved";
                    toastT = 1.5;
                }

                // play time (the emulation thread does the battery save and the Auto state)
                if (!paused) { playAcc = playAcc + dt; }
                if (playAcc >= 1.0) {
                    let ps: int = playAcc as int;
                    LSECS[curSlot] = LSECS[curSlot] + ps;
                    playAcc = playAcc - (ps as double);
                }
                thumbAcc = thumbAcc + dt;
                if (thumbAcc >= 60.0) {
                    thumbAcc = 0.0;
                    ctx.em.lock();
                    saveThumb(curSlot, kind, &gb, &adv);
                    ctx.em.unlock();
                    libSave();
                }

                // the previous frame's image was already presented: free it, then make this one
                if (img != 0) { pen.freeImage(img); }
                if (kind == 3) { ctx.fm.lock(); } else { ctx.em.lock(); }
                if (kind == 3) {
                    img = pen.createImage(PSSHOW, PSW, PSH);
                } else if (kind == 2) {
                    img = pen.createImage(adv.framebuffer(), 240, 160);   // already RGBA
                } else if (gb.cgb) {
                    img = pen.createImage(gb.framebufferRgba(), 160, 144);   // Game Boy Color: already RGBA
                } else {
                    let fb: u8* = gb.framebuffer();
                    let po: int = pal * 12;
                    for (let i: int = 0; i < 23040; i = i + 1) {
                        let sv: int = fb[i];
                        let o: int = i * 4;
                        let q: int = po + sv * 3;
                        PIX[o] = PAL[q];
                        PIX[o + 1] = PAL[q + 1];
                        PIX[o + 2] = PAL[q + 2];
                        PIX[o + 3] = 255 as u8;
                    }
                    img = pen.createImage(PIX, 160, 144);
                }
                if (kind == 3) { ctx.fm.unlock(); } else { ctx.em.unlock(); }
                pen.fillRect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 0x000000FF);
                if (light) { pen.rect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 1.0, 0xB9BFD8FF); } else { pen.rect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 1.0, 0x34344CFF); }
                pen.image(img, ox, oy, w, h);
                if (paused) { pen.textScaled(ox + 10.0, oy + 8.0, "PAUSED", 0xFFFFFFFF, 2.0); }
                if (dbg && kind == 3) {
                    let ds: Str.String;
                    ds.append("PS1 frame ");
                    ds.appendInt(PS1.ps1Frames());
                    ds.append("  PC ");
                    ds.append(PS1.ps1PcStr());
                    ds.append("  ");
                    ds.appendInt(PSW);
                    ds.append("x");
                    ds.appendInt(PSH);
                    pen.fillRect(ox, oy + h - 22.0, w, 22.0, 0x000000C0);
                    pen.text(ox + 6.0, oy + h - 18.0, ds.cstr(), 0x00FF00FF);
                }

                if (goLib) {
                    ctx.em.lock();
                    ctx.run.store(0);
                    ctx.kind.store(0);
                    flushSave(&gb, &adv, kind, savePath.cstr(), true);
                    if (G_RESUME != 0) { saveStateFile(curSlot, 0, kind, &gb, &adv); }
                    saveThumb(curSlot, kind, &gb, &adv);
                    ctx.em.unlock();
                    LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
                    playAcc = 0.0;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    sndFlush(&ctx);
                    kind = 0;
                    curSlot = -1;
                    screen = 0;
                    paused = false;
                    if (img != 0) { pen.freeImage(img); img = 0; }
                    clearTex(pen);
                    gameScr.setAttr("hidden", "hidden");
                    gTools.setAttr("hidden", "hidden");
                    gSpc.setAttr("hidden", "hidden");
                    lTools.removeAttr("hidden");
                    libScr.removeAttr("hidden");
                    win.setTitle("Omni Emu");
                    viewDirty = true;
                }
            }

            if (screen == 1 && kind != 0) { ctx.run.store(1); } else { ctx.run.store(0); }

            if (toastT > 0.0) {
                toastT = toastT - dt;
                let tw2: float = pen.textWidth(toastTxt, 1.0);
                let tx: float = ((wW as float) - tw2) / 2.0;
                let ty: float = (winH - 40) as float;
                if (light) { pen.fillRect(tx - 12.0, ty - 6.0, tw2 + 24.0, 28.0, 0x2B2F4AF0); } else { pen.fillRect(tx - 12.0, ty - 6.0, tw2 + 24.0, 28.0, 0x181824F0); }
                pen.fillRect(tx - 12.0, ty - 6.0, 4.0, 28.0, 0x5B7CFAFF);
                pen.text(tx, ty, toastTxt, 0xFFFFFFFF);
            }
        }
        app.present();
    }

    ctx.run.store(0);
    ctx.quit.store(1);
    if (thOk) { th.join(); }
    if (wOk) { wth.join(); }        // finishes a queued Auto state first
    if (kind != 0 && curSlot >= 0) {
        flushSave(&gb, &adv, kind, savePath.cstr(), true);
        if (G_RESUME != 0) { saveStateFile(curSlot, 0, kind, &gb, &adv); }
        saveThumb(curSlot, kind, &gb, &adv);
        LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
    }
    libSave();
    snd.close();
    ui.destroy();
    app.quit();
    return 0;
}
