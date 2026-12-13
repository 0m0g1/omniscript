// [emu] examples/programs/gb/emu/core_ps1.os: PlayStation: program start, screenshot, memory cards. Included by emu.os (textual paste, order matters).
// ---------- PlayStation helpers ----------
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
    if (hasExt(path, 98, 105, 110) || hasExt(path, 105, 115, 111)) {   // .bin / .iso
        let sz: i64 = fileSizeOf(path);
        if (sz > 1048576) {
            ok = PS1.ps1Init(PS1_BIOS);
            if (!ok) {
                Console.println("ps1: a CD image needs a real BIOS at examples/programs/gb/ps1/bios.bin");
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
    return coreOf(path) == 3;
}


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
