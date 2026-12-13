// [emu] examples/programs/gb/emu/archive.os: ROMs inside .zip files (.gb / .gbc / .gba). Included by emu.os.
// The first such file in the archive is the game.
function isZipPath(path: char*) => bool { return hasExt(path, 122, 105, 112); }

// Ends in ".gb" (any letter case). library.os's hasExt2 is declared too late to use here.
function endsGb(path: char*) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 3) {
        let c0: int = path[n - 3];
        let c1: int = path[n - 2];
        let c2: int = path[n - 1];
        r = (c0 == 46 && (c1 | 32) == 103 && (c2 | 32) == 98);
    }
    return r;
}

// Platform of a name inside a zip: 0 = .gb, 1 = .gbc, 2 = .gba, -1 = not a ROM (same numbers as setPlat).
function zipRomPlat(name: char*) => int {
    let v: int = -1;
    if (endsGb(name)) { v = 0; }
    else if (hasExt(name, 103, 98, 99)) { v = 1; }
    else if (hasExt(name, 103, 98, 97)) { v = 2; }
    return v;
}

// Unpacks the ROM of a zip. Returns a malloc'd buffer (CMem.free) with its size and platform, or nullptr when the
// file is unreadable, over 64 MB, damaged, or holds no ROM.
function zipRom(path: char*, outLen: u64*, plat: int*) => u8* {
    let rom: u8* = nullptr;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz >= (22 as i64) && sz <= (67108864 as i64)) {
            let data: u8* = CMem.malloc(sz as u64) as u8*;
            if (data != nullptr) {
                let n: u64 = f.readBytes(data as void*, sz as u64);
                let total: int = Zip.count(data, n);
                let e: Zip.Entry;
                let found: bool = false;
                for (let i: int = 0; i < total; i = i + 1) {
                    if (!found && Zip.entry(data, n, i, &e)) {
                        let v: int = zipRomPlat(&e.name[0] as char*);
                        if (v >= 0) {
                            found = true;
                            plat[0] = v;
                            rom = Zip.extract(data, n, &e, 33554432 as u64, outLen);
                        }
                    }
                }
                CMem.free(data as void*);
            }
        }
        f.close();
    }
    return rom;
}

// Platform of the ROM in a zip from the directory alone (no unpacking), or -1.
function zipPlat(path: char*) => int {
    let v: int = -1;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz >= (22 as i64) && sz <= (67108864 as i64)) {
            let data: u8* = CMem.malloc(sz as u64) as u8*;
            if (data != nullptr) {
                let n: u64 = f.readBytes(data as void*, sz as u64);
                let total: int = Zip.count(data, n);
                let e: Zip.Entry;
                for (let i: int = 0; i < total; i = i + 1) {
                    if (v < 0 && Zip.entry(data, n, i, &e)) { v = zipRomPlat(&e.name[0] as char*); }
                }
                CMem.free(data as void*);
            }
        }
        f.close();
    }
    return v;
}
