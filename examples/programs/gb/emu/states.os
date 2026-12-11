// [emu] examples/programs/gb/emu/states.os: save states (per core, thumbs, Auto state). Included by emu.os (textual paste, order matters).
// ================= save states =================
// Per game and profile: slot 0 = Auto (the resume point: written when you leave the game and every 20 s),
// slots 1..7 = manual. Files: states/<id>.auto.state, <id>.state (slot 1), <id>.s2.state ... and, with the frame
// the state was taken at, thumbs/<id>.t<n>.sthumb (raw RGBA + 4 bytes of unix time).
let STBUF: u8[589824];         // big enough for a GBA state (about 529 KB); a GB / GBC state is 83 KB

function stateExt(n: int, thumb: bool, out: Str.String*) => void {
    if (thumb) {
        out.append(".t");
        out.appendInt(n);
        out.append(".sthumb");
    } else if (n == 0) {
        out.append(".auto.state");
    } else if (n == 1) {
        out.append(".state");
    } else {
        out.append(".s");
        out.appendInt(n);
        out.append(".state");
    }
}

function statePath(slot: int, n: int, thumb: bool, out: Str.String*) => void {
    let e: Str.String;
    stateExt(n, thumb, &e);
    let dir: char* = "states";
    if (thumb) { dir = "thumbs"; }
    gameFile(slot, dir, e.cstr(), out);
}

function stateExists(slot: int, n: int) => bool {
    let sp: Str.String;
    statePath(slot, n, false, &sp);
    return Fs.exists(sp.cstr());
}

function slotLabel(n: int, out: Str.String*) => void {
    if (n == 0) {
        out.append("Auto");
    } else {
        out.append("Slot ");
        out.appendInt(n);
    }
}

// The frame on screen right now, stored next to the state.
function saveStateThumb(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => void {
    let p: u8* = PIX;
    let sz: int = 92160;
    if (kind == 3 || kind == 4) {
        if (kind == 3) { psThumb(); } else { n64Thumb(); }
        p = &PTHB[0];
        sz = 76800;
    } else if (kind == 2) {
        p = adv.framebuffer();
        sz = 153600;
    } else if (gb.cgb) {
        p = gb.framebufferRgba();
    }
    let tp: Str.String;
    statePath(slot, n, true, &tp);
    let f: IO.File;
    if (f.open(tp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(p as void*, sz as u64);
        let tm: int = Time.unixSeconds() as int;
        TSTAMP[0] = (tm & 255) as u8;
        TSTAMP[1] = ((tm >> 8) & 255) as u8;
        TSTAMP[2] = ((tm >> 16) & 255) as u8;
        TSTAMP[3] = ((tm >> 24) & 255) as u8;
        f.writeBytes(TSTAMP as void*, 4 as u64);
        f.close();
    }
}

// Image of a state's thumbnail (0 = none). The time it was saved is left in ST_WHEN.
function loadStateThumb(slot: int, n: int, pen: C.Pen2D*) => u32 {
    let id: u32 = 0;
    ST_WHEN = 0;
    let tp: Str.String;
    statePath(slot, n, true, &tp);
    let w: int = 160;
    let h: int = 144;
    let need: int = 92160;
    if (LPLAT[slot] == 2) {
        w = 240;
        h = 160;
        need = 153600;
    } else if (LPLAT[slot] == 3 || LPLAT[slot] == 4) {
        w = 160;
        h = 120;
        need = 76800;
    }
    let f: IO.File;
    if (f.open(tp.cstr(), IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz == ((need + 4) as i64)) {
            let got: u64 = f.readBytes(TBUF as void*, need as u64);
            if (got == (need as u64)) {
                id = pen.createImage(TBUF, w, h);
                f.readBytes(TSTAMP as void*, 4 as u64);
                let b0: int = TSTAMP[0];
                let b1: int = TSTAMP[1];
                let b2: int = TSTAMP[2];
                let b3: int = TSTAMP[3];
                ST_WHEN = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
            }
        }
        f.close();
    }
    return id;
}

// PS1: the whole machine (about 3.9 MB) goes through the core's own buffer.
function savePs1State(slot: int, n: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    asWait();
    let ok: bool = false;
    let sn: int = PS1.ps1SaveState();
    if (sn > 0) {
        let sp: Str.String;
        statePath(slot, n, false, &sp);
        let f: IO.File;
        if (f.open(sp.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(PS1.ps1StatePtr() as void*, sn as u64);
            f.close();
            ok = true;
        }
        if (ok) { saveStateThumb(slot, n, 3, gb, adv); }
    }
    return ok;
}

function loadPs1State(slot: int, n: int) => int {
    asWait();
    let res: int = 0;
    let sp: Str.String;
    statePath(slot, n, false, &sp);
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_READ)) {
        res = -1;
        let sz: i64 = f.size();
        if (sz > 0 && sz <= (PS1.ps1StateCap() as i64)) {
            let got: u64 = f.readBytes(PS1.ps1StatePtr() as void*, sz as u64);
            if (got == (sz as u64)) {
                if (PS1.ps1LoadState(sz as int)) { res = 1; }
            }
        }
        f.close();
    }
    return res;
}

// N64: the whole machine (about 8.6 MB: RDRAM is saved in full) goes through the core's own buffer, like PS1. Auto state is written synchronously.
function saveN64State(slot: int, n: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    asWait();
    let ok: bool = false;
    let sn: int = N64.n64SaveState();
    if (sn > 0) {
        let sp: Str.String;
        statePath(slot, n, false, &sp);
        let f: IO.File;
        if (f.open(sp.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(N64.n64StatePtr() as void*, sn as u64);
            f.close();
            ok = true;
        }
        if (ok) { saveStateThumb(slot, n, 4, gb, adv); }
    }
    return ok;
}

function loadN64State(slot: int, n: int) => int {
    asWait();
    let res: int = 0;
    let sp: Str.String;
    statePath(slot, n, false, &sp);
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_READ)) {
        res = -1;
        let sz: i64 = f.size();
        if (sz > 0 && sz <= (N64.n64StateCap() as i64)) {
            let got: u64 = f.readBytes(N64.n64StatePtr() as void*, sz as u64);
            if (got == (sz as u64)) {
                if (N64.n64LoadState(sz as int)) { res = 1; n64Grab(); }
            }
        }
        f.close();
    }
    return res;
}

// PS1 Auto state, called by the emulation thread (holding ctx.em). Only the snapshot (PS1.ps1SaveState + thumbnail) happens here;
// the 4 MB file write and the thumbnail file go to the writer thread so the picture and the sound do not stall for the disk.
// If the previous write is still running this save is skipped (the next one comes 20 s later).
function ps1AutoState(slot: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    if (!AS_OK) { return savePs1State(slot, 0, gb, adv); }
    if (AS_BUSY != 0) { return false; }
    let t0: u64 = Time.monotonicNs();
    let sn: int = PS1.ps1SaveState();
    if (sn <= 0) { return false; }
    psThumb();
    let tm: int = Time.unixSeconds() as int;
    TSTAMP2[0] = (tm & 255) as u8;
    TSTAMP2[1] = ((tm >> 8) & 255) as u8;
    TSTAMP2[2] = ((tm >> 16) & 255) as u8;
    TSTAMP2[3] = ((tm >> 24) & 255) as u8;
    AS_SLOT = slot;
    AS_SN = sn;
    AS_SNAPMS = ((Time.monotonicNs() - t0) / 1000000) as int;
    AS_BUSY = 1;                     // hands PSBUF / PTHB to the writer thread
    return true;
}

// Writes the state of the running game into slot n. Returns true on success.
function saveStateFile(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => bool {
    let ok: bool = false;
    if (slot >= 0 && kind == 3) { return savePs1State(slot, n, gb, adv); }
    if (slot >= 0 && kind == 4) { return saveN64State(slot, n, gb, adv); }
    if (slot >= 0 && kind != 0 && kind != 3 && kind != 4) {
        let sn: int = 0;
        let stamp: i64 = Time.unixSeconds() as i64;
        if (kind == 2) { sn = adv.saveState(STBUF, stamp); } else { sn = gb.saveState(STBUF, stamp); }
        if (sn > 0) {
            let sp: Str.String;
            statePath(slot, n, false, &sp);
            let f: IO.File;
            if (f.open(sp.cstr(), IO.MODE_WRITE)) {
                f.writeBytes(STBUF as void*, sn as u64);
                f.close();
                ok = true;
            }
            if (ok) { saveStateThumb(slot, n, kind, gb, adv); }
        }
    }
    return ok;
}

// Returns 1 = loaded, 0 = nothing in that slot, -1 = the file is not a usable state for this game.
function loadStateFile(slot: int, n: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => int {
    let res: int = 0;
    if (slot >= 0 && kind == 3) { return loadPs1State(slot, n); }
    if (slot >= 0 && kind == 4) { return loadN64State(slot, n); }
    if (slot >= 0 && kind != 0 && kind != 3 && kind != 4) {
        let sp: Str.String;
        statePath(slot, n, false, &sp);
        let f: IO.File;
        if (f.open(sp.cstr(), IO.MODE_READ)) {
            res = -1;
            let sz: i64 = f.size();
            if (sz > 0 && sz <= 589824) {
                let got: u64 = f.readBytes(STBUF as void*, sz as u64);
                if (got == (sz as u64)) {
                    let okl: bool = false;
                    if (kind == 2) { okl = adv.loadState(STBUF, sz as int); } else { okl = gb.loadState(STBUF, sz as int); }
                    if (okl) { res = 1; }
                }
            }
            f.close();
        }
    }
    return res;
}
