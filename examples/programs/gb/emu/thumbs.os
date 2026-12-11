// [emu] examples/programs/gb/emu/thumbs.os: thumbnails and PS1 Auto-state globals. Included by emu.os (textual paste, order matters).
// PS1 state thumbnails are always 160 x 120 RGBA (the PS1 picture size changes with the video mode).
let PTHB: u8[76800];

// ---- PS1 Auto state: the snapshot is taken on the emulation thread, the slow part (disk) runs on a writer thread ----
// While AS_BUSY is 1 the writer owns PSBUF (in the PS1 core), PTHB and the AS_ fields. Everybody else that touches them calls asWait() first.
let AS_OK: bool = false;         // true when the writer thread is running (otherwise the Auto state is written synchronously as before)
let AS_BUSY: int = 0;            // 1 = a snapshot is queued / being written
let AS_SLOT: int = 0;
let AS_SN: int = 0;              // bytes of the snapshot in PSBUF
let AS_SNAPMS: int = 0;          // debug: how long the snapshot took on the emulation thread
let AS_WRMS: int = 0;            // debug: how long the writer needed for the two files
let TSTAMP2: u8[4];

function asWait() => void {
    while (AS_BUSY != 0) { Thr.sleepMs(2); }
}

function psThumb() => void {
    asWait();
    let src: u8* = PS1.ps1Pixels();
    let w: int = PS1.ps1Width();
    let h: int = PS1.ps1Height();
    if (w < 1) { w = 1; }
    if (h < 1) { h = 1; }
    for (let y: int = 0; y < 120; y = y + 1) {
        let sy: int = (y * h) / 120;
        for (let x: int = 0; x < 160; x = x + 1) {
            let sx: int = (x * w) / 160;
            let si: int = (sy * w + sx) * 4;
            let di: int = (y * 160 + x) * 4;
            PTHB[di] = src[si];
            PTHB[di + 1] = src[si + 1];
            PTHB[di + 2] = src[si + 2];
            PTHB[di + 3] = 255 as u8;
        }
    }
}

function n64Thumb() => void {
    asWait();
    let src: u8* = N64.n64Pixels();
    let w: int = N64.n64Width();
    let h: int = N64.n64Height();
    if (w < 1) { w = 1; }
    if (h < 1) { h = 1; }
    for (let y: int = 0; y < 120; y = y + 1) {
        let sy: int = (y * h) / 120;
        for (let x: int = 0; x < 160; x = x + 1) {
            let sx: int = (x * w) / 160;
            let si: int = (sy * w + sx) * 4;
            let di: int = (y * 160 + x) * 4;
            PTHB[di] = src[si];
            PTHB[di + 1] = src[si + 1];
            PTHB[di + 2] = src[si + 2];
            PTHB[di + 3] = 255 as u8;
        }
    }
}

// Thumbnail = the last frame of the game, stored raw RGBA as <data>/profiles/<n>/thumbs/<id>.thumb.
function saveThumb(slot: int, kind: int, gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*) => void {
    if (slot >= 0 && kind != 0) {
        let p: u8* = PIX;
        let n: int = 92160;
        if (kind == 3 || kind == 4) {
            if (kind == 3) { psThumb(); } else { n64Thumb(); }
            p = &PTHB[0];
            n = 76800;
        } else if (kind == 2) {
            p = adv.framebuffer();
            n = 153600;
        } else if (gb.cgb) {
            p = gb.framebufferRgba();
        }
        let tp: Str.String;
        gameFile(slot, "thumbs", ".thumb", &tp);
        let f: IO.File;
        if (f.open(tp.cstr(), IO.MODE_WRITE)) {
            f.writeBytes(p as void*, n as u64);
            f.close();
        }
    }
}

function loadThumb(slot: int, pen: C.Pen2D*) => u32 {
    let id: u32 = 0;
    let tp: Str.String;
    gameFile(slot, "thumbs", ".thumb", &tp);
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
        if (sz == (need as i64)) {
            let got: u64 = f.readBytes(TBUF as void*, sz as u64);
            if (got == (need as u64)) { id = pen.createImage(TBUF, w, h); }
        }
        f.close();
    }
    return id;
}
