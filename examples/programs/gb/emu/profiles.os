// [emu] examples/programs/gb/emu/profiles.os: profiles, legacy migration, openProfile. Included by emu.os (textual paste, order matters).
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
    // Android has no file dialog, so pick up ROMs from <app files>/roms here. This has to run after the profile's
    // library is loaded: loading replaces the whole list, and LIB_FILE is only set from this point on.
    let plat0: int = Sys.platform()[0];
    if (plat0 == 97) {                          // 'a' = "android"
        SKIPPED = 0;
        let found: int = scanFolder("roms", 0);
        if (found > 0) { libSave(); }
        let lm: Str.String;
        lm.set("library after scan: ");
        lm.appendInt(LCOUNT);
        lm.append(" games");
        Console.println(lm.cstr());
    }
}
