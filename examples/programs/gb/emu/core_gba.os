// [emu] examples/programs/gb/emu/core_gba.os: Game Boy Advance: path test, ROM load, battery save. Included by emu.os (textual paste, order matters).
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
