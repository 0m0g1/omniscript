// [emu] examples/programs/gb/emu/core_n64.os: Nintendo 64: start, battery save. Included by emu.os (textual paste, order matters).
// ---------- Nintendo 64 helpers (core: n64.os) ----------
// ROMs: .z64 / .n64 / .v64. The core reports its picture like the PS1 one, so it is copied into PSSHOW and drawn the same way.
let N64SAVE: u8[165892];       // battery save blob: type + EEPROM + SRAM + FlashRAM, one file per game (saves/<id>.sav)

function isN64Path(path: char*) => bool {
    return hasExt(path, 122, 54, 52) || hasExt(path, 110, 54, 52) || hasExt(path, 118, 54, 52);
}

// Copies the core's picture for the window thread. Call from the thread that holds ctx.em (and ctx.fm).
// Unrolled 16 bytes per loop turn (the copy runs every frame, 307200 bytes at 320x240).
function n64Grab() => void {
    PSW = N64.n64Width();
    PSH = N64.n64Height();
    let p: u8* = N64.n64Pixels();
    let n: int = PSW * PSH * 4;
    let i: int = 0;
    let n16: int = n - 15;
    while (i < n16) {
        PSSHOW[i] = p[i]; PSSHOW[i + 1] = p[i + 1]; PSSHOW[i + 2] = p[i + 2]; PSSHOW[i + 3] = p[i + 3];
        PSSHOW[i + 4] = p[i + 4]; PSSHOW[i + 5] = p[i + 5]; PSSHOW[i + 6] = p[i + 6]; PSSHOW[i + 7] = p[i + 7];
        PSSHOW[i + 8] = p[i + 8]; PSSHOW[i + 9] = p[i + 9]; PSSHOW[i + 10] = p[i + 10]; PSSHOW[i + 11] = p[i + 11];
        PSSHOW[i + 12] = p[i + 12]; PSSHOW[i + 13] = p[i + 13]; PSSHOW[i + 14] = p[i + 14]; PSSHOW[i + 15] = p[i + 15];
        i = i + 16;
    }
    while (i < n) { PSSHOW[i] = p[i]; i = i + 1; }
}

function n64Start(path: char*) => bool {
    let ok: bool = N64.n64Boot(path);
    if (ok) { n64Grab(); }
    return ok;
}

// Call after n64Start: the boot resets the core's save memory. A missing / wrong-sized file keeps it empty.
function loadN64Save(path: char*) => void {
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz == (N64.n64SaveBlobSize() as i64)) {
            let got: u64 = f.readBytes(N64SAVE as void*, sz as u64);
            if (got == (sz as u64)) { N64.n64SaveImport(N64SAVE, sz as int); }
        }
        f.close();
    }
    N64.n64SaveClean();
}

// Writes the save blob when the game changed EEPROM / SRAM since the last write. Returns true when a file was written.
function syncN64Save(path: char*) => bool {
    let wrote: bool = false;
    if (N64.n64SaveDirty()) {
        let n: int = N64.n64SaveExport(N64SAVE);
        let f: IO.File;
        if (f.open(path, IO.MODE_WRITE)) {
            f.writeBytes(N64SAVE as void*, n as u64);
            f.close();
            N64.n64SaveClean();
            wrote = true;
        }
    }
    return wrote;
}

// PS1 memory card 1: a raw 128 KB image (the standard .mcr layout) kept in the game's saves/<id>.sav file.
