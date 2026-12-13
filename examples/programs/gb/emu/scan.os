// [emu] examples/programs/gb/emu/scan.os: folder scan. Included by emu.os (textual paste, order matters).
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
    if (ok && isZipPath(full)) { ok = zipPlat(full) >= 0; }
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
