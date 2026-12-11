// [emu] examples/programs/gb/emu/core_gb.os: Game Boy / Game Boy Color: ROM load, battery save. Included by emu.os (textual paste, order matters).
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
