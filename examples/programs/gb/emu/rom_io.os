// [emu] examples/programs/gb/emu/rom_io.os: GB / GBA ROM and battery-save file I/O, audio decimate. Included by emu.os (textual paste, order matters).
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
