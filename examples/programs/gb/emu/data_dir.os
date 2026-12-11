// [emu] examples/programs/gb/emu/data_dir.os: profile globals, data folder, path helpers. Included by emu.os (textual paste, order matters).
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
