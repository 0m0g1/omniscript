// [emu] examples/programs/gb/emu/archive.os: ROMs inside .zip files (GB, GBC, GBA, N64). Included by emu.os.
// The first such file in the archive is the game.
function isZipPath(path: char*) => bool { return hasExt(path, 122, 105, 112); }

// Platform of a name inside a zip (same numbers as setPlat: 0 GB, 1 GBC, 2 GBA, 4 N64), or -1 when no core takes it
// from a zip. The file types come from each core's own list (cores.os). PlayStation is left out: discs are too big to unpack.
function zipRomPlat(name: char*) => int {
    let core: int = coreOf(name);
    let v: int = -1;
    if (core == 1) { v = 0; if (hasExt(name, 103, 98, 99)) { v = 1; } }
    else if (core == 2 || core == 4) { v = core; }
    return v;
}

// Unpacks the ROM of a zip. Returns a malloc'd buffer (CMem.free) with its size and platform, or nullptr when the
// file is unreadable, over 128 MB, damaged, or holds no ROM.
function zipRom(path: char*, outLen: u64*, plat: int*) => u8* {
    let rom: u8* = nullptr;
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz >= (22 as i64) && sz <= (134217728 as i64)) {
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
                            rom = Zip.extract(data, n, &e, 67108864 as u64, outLen);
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
        if (sz >= (22 as i64) && sz <= (134217728 as i64)) {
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
