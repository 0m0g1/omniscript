// ps1/ps1_spu.os  SPU register file + 512 KB sound RAM + basic synthesis (ADPCM voices, ADSR, volumes, 44.1 kHz stereo into SPU_OUT).
// Register index = (addr - 0x1F801C00) >> 1.  SPUCNT 0x1F801DAA, SPUSTAT 0x1F801DAE, transfer addr 0x1F801DA6, data FIFO 0x1F801DA8.

let SPU_REG: u16[256];
let SPU_RAM: u16[262144];
let SPU_TADDR: i64 = 0;          // halfword index into SPU_RAM

// ---- synthesis state (24 voices) ----
let V_PH: i64[24];       // 0 off, 1 attack, 2 decay, 3 sustain, 4 release
let V_LVL: i64[24];      // envelope level 0..0x7FFF
let V_CNT: i64[24];      // envelope step counter
let V_ADDR: i64[24];     // halfword index of the current ADPCM block
let V_REP: i64[24];      // halfword index of the loop (repeat) block
let V_IDX: i64[24];      // sample index inside the block, 0..27
let V_CNTR: i64[24];     // pitch counter, 0x1000 = one sample
let V_FLAGS: i64[24];    // flags of the current block
let V_OLD: i64[24];      // ADPCM history
let V_OLDER: i64[24];
let V_BUF: i16[672];     // 24 voices * 28 decoded samples
let SPU_ACC: i64 = 0;    // cpu cycles toward the next 44.1 kHz sample
let SPU_OUT: i16[8192];  // interleaved L,R; 4096 frames
let SPU_OUT_N: int = 0;  // frames waiting
let SPU_IRQ_FLAG: bool = false;   // SPUSTAT bit 6 (IRQ9 flag)

// ---- CD-XA ADPCM (movie / streamed audio): decoded sectors are resampled to 44.1 kHz and mixed in spuSample ----
let XA_SEC: u8[2352];             // raw sector handed over by ps1_cdrom.os (sync pattern at byte 0)
let XA_L: i16[32768];             // ring buffer of decoded frames at the XA source rate (37800 or 18900 Hz)
let XA_R: i16[32768];
let XA_W: i64 = 0;                // frames written (absolute)
let XA_RD: i64 = 0;               // frames consumed (absolute)
let XA_ACC: i64 = 0;              // 16.16 fraction between XA_RD and XA_RD + 1
let XA_STEP: i64 = 56174;         // source rate / 44100 in 16.16 (37800 Hz = 56174, 18900 Hz = 28087)
let XA_PL1: i64 = 0;              // ADPCM history, left (or mono)
let XA_PL2: i64 = 0;
let XA_PR1: i64 = 0;              // ADPCM history, right
let XA_PR2: i64 = 0;
let XA_TMP: i64[28];
let XA_TMP2: i64[28];
let XA_CURL: i64 = 0;
let XA_CURR: i64 = 0;
let XA_MUTE: bool = false;        // CD Mute / Demute commands
let XA_STRICT: bool = false;      // false: always mix XA at full volume (bring-up). true: honour SPUCNT bit 0 and the CD input volume (regs 0x1F801DB0/B2)
let XA_SECTORS: i64 = 0;          // debug: XA sectors decoded
let XA_DROPPED: i64 = 0;          // debug: frames dropped because the ring was full

function xaPush(l: i64, r: i64) => void {
    if (XA_W - XA_RD >= 32768) { XA_DROPPED = XA_DROPPED + 1; return; }
    let i: int = (XA_W & 32767) as int;
    XA_L[i] = l as i16;
    XA_R[i] = r as i16;
    XA_W = XA_W + 1;
}

// Decodes ADPCM block b (0..7) of the 128 byte sound group at XA_SEC[gb] into out (28 samples). left selects the history.
function xaBlock(gb: int, b: int, left: bool, out: i64*) => void {
    let hdr: i64 = XA_SEC[gb + 4 + b] as i64;
    let sh: i64 = hdr & 15;
    if (sh > 12) { sh = 9; }
    let filt: i64 = (hdr >> 4) & 3;
    let f0: i64 = 0;
    let f1: i64 = 0;
    if (filt == 1) { f0 = 60; }
    else if (filt == 2) { f0 = 115; f1 = 0 - 52; }
    else if (filt == 3) { f0 = 98; f1 = 0 - 55; }
    let o1: i64 = XA_PR1;
    let o2: i64 = XA_PR2;
    if (left) { o1 = XA_PL1; o2 = XA_PL2; }
    for (let w: int = 0; w < 28; w = w + 1) {
        let q: int = gb + 16 + w * 4;
        let word: i64 = (XA_SEC[q] as i64) | ((XA_SEC[q + 1] as i64) << 8) | ((XA_SEC[q + 2] as i64) << 16) | ((XA_SEC[q + 3] as i64) << 24);
        let n: i64 = (word >> (b * 4)) & 15;
        if (n >= 8) { n = n - 16; }
        let sm: i64 = ((n * 4096) >> sh) + ((o1 * f0 + o2 * f1 + 32) >> 6);
        if (sm > 32767) { sm = 32767; }
        if (sm < 0 - 32768) { sm = 0 - 32768; }
        o2 = o1;
        o1 = sm;
        out[w] = sm;
    }
    if (left) { XA_PL1 = o1; XA_PL2 = o2; } else { XA_PR1 = o1; XA_PR2 = o2; }
}

// Decodes the XA audio sector in XA_SEC (4-bit ADPCM, mono or stereo, 37800 / 18900 Hz) into the ring buffer.
function spuXaDecode() => void {
    let coding: i64 = XA_SEC[19] as i64;
    if ((coding & 0x10) != 0) { return; }                    // 8-bit ADPCM: not supported
    let stereo: bool = (coding & 1) != 0;
    if ((coding & 4) != 0) { XA_STEP = 28087; } else { XA_STEP = 56174; }
    XA_SECTORS = XA_SECTORS + 1;
    for (let g: int = 0; g < 18; g = g + 1) {
        let gb: int = 24 + g * 128;
        if (stereo) {
            for (let pr: int = 0; pr < 4; pr = pr + 1) {
                xaBlock(gb, pr * 2, true, &XA_TMP[0]);
                xaBlock(gb, pr * 2 + 1, false, &XA_TMP2[0]);
                for (let k: int = 0; k < 28; k = k + 1) { xaPush(XA_TMP[k], XA_TMP2[k]); }
            }
        } else {
            for (let b: int = 0; b < 8; b = b + 1) {
                xaBlock(gb, b, true, &XA_TMP[0]);
                for (let k: int = 0; k < 28; k = k + 1) { xaPush(XA_TMP[k], XA_TMP[k]); }
            }
        }
    }
}

// One 44.1 kHz output frame of XA audio (linear interpolation) into XA_CURL / XA_CURR; silence when the ring is empty.
function spuXaPull() => void {
    XA_CURL = 0;
    XA_CURR = 0;
    if (XA_W - XA_RD < 2) { return; }
    let i0: int = (XA_RD & 32767) as int;
    let i1: int = ((XA_RD + 1) & 32767) as int;
    let fr: i64 = XA_ACC;
    XA_CURL = ((XA_L[i0] as i64) * (65536 - fr) + (XA_L[i1] as i64) * fr) >> 16;
    XA_CURR = ((XA_R[i0] as i64) * (65536 - fr) + (XA_R[i1] as i64) * fr) >> 16;
    XA_ACC = XA_ACC + XA_STEP;
    while (XA_ACC >= 65536) {
        XA_ACC = XA_ACC - 65536;
        XA_RD = XA_RD + 1;
    }
}

let SPU_MAXABS: i64 = 0;          // debug: loudest output sample since the last spuDbg()
let SPU_IRQ_HITS: i64 = 0;        // debug: how many times the SPU raised IRQ 9

// SPU IRQ: the game sets an IRQ address in 0x1F801DA4 (units of 8 bytes) and enables IRQ9 with SPUCNT bit 6.
// When the SPU reads or writes sound RAM at that address (CPU FIFO writes, DMA, voice ADPCM fetches) the flag is set
// and I_STAT bit 9 is raised. hw = halfword index of the first access, n = number of halfwords touched.
function spuIrqCheck(hw: i64, n: i64) => void {
    if (((SPU_REG[213] as i64) & 0x40) == 0) { return; }
    if (SPU_IRQ_FLAG) { return; }
    let ia: i64 = (SPU_REG[210] as i64) & 0xFFFF;      // 8-byte units = 4 halfwords
    let lo: i64 = (hw & 0x3FFFF) >> 2;
    let hi: i64 = ((hw + n - 1) & 0x3FFFF) >> 2;
    let hit: bool = false;
    if (lo <= hi) { hit = (ia >= lo && ia <= hi); }
    else { hit = (ia >= lo || ia <= hi); }
    if (hit) {
        SPU_IRQ_FLAG = true;
        SPU_IRQ_HITS = SPU_IRQ_HITS + 1;
        irqRaise(9);
    }
}

function spuReset() => void {
    for (let i: int = 0; i < 256; i = i + 1) { SPU_REG[i] = 0 as u16; }
    SPU_TADDR = 0;
    SPU_IRQ_FLAG = false;
    XA_W = 0; XA_RD = 0; XA_ACC = 0; XA_PL1 = 0; XA_PL2 = 0; XA_PR1 = 0; XA_PR2 = 0;
    SPU_ACC = 0;
    SPU_OUT_N = 0;
    for (let v: int = 0; v < 24; v = v + 1) {
        V_PH[v] = 0; V_LVL[v] = 0; V_CNT[v] = 1; V_ADDR[v] = 0; V_REP[v] = 0;
        V_IDX[v] = 0; V_CNTR[v] = 0; V_FLAGS[v] = 0; V_OLD[v] = 0; V_OLDER[v] = 0;
    }
}

// SPUSTAT: low 6 bits mirror SPUCNT, bit 10 (busy) stays 0 = ready, bits 7..9 = DMA request flags
function spuStat() => i64 {
    let c: i64 = SPU_REG[213] as i64;
    let s: i64 = c & 0x3F;
    if (SPU_IRQ_FLAG) { s = s | 0x40; }
    let tm: i64 = (c >> 4) & 3;
    if (tm >= 2) {
        s = s | 0x80;
        if (tm == 2) { s = s | 0x100; } else { s = s | 0x200; }
    }
    return s;
}

function spuRead(a: i64) => i64 {
    if (a == 0x1F801DAE) { return spuStat(); }
    let i: int = (((a - 0x1F801C00) >> 1) & 255) as int;
    return SPU_REG[i] as i64;
}


// ---------------------------------------------------------------- synthesis
// Not implemented: reverb, noise, pitch modulation, CD audio input, volume sweeps (treated as full volume),
// sample interpolation (nearest sample).

// 15-bit signed volume register (fixed mode). 0x3FFF = 1.0 (shift right 14 after multiply)
function spuVol(r: i64) => i64 {
    if ((r & 0x8000) != 0) { return 0x3FFF; }
    let x: i64 = r & 0x7FFF;
    if (x >= 0x4000) { x = x - 0x8000; }
    return x;
}

// Decode the 16-byte ADPCM block at V_ADDR[v] into V_BUF.
function spuDecode(v: int) => void {
    let base: i64 = V_ADDR[v] & 0x3FFFF;
    spuIrqCheck(base, 8);
    let hdr: i64 = SPU_RAM[base as int] as i64;
    let sh: i64 = hdr & 0xF;
    if (sh > 12) { sh = 9; }
    let filt: i64 = (hdr >> 4) & 7;
    let fl: i64 = (hdr >> 8) & 0xFF;
    V_FLAGS[v] = fl;
    if ((fl & 4) != 0) { V_REP[v] = V_ADDR[v]; }
    let f0: i64 = 0;
    let f1: i64 = 0;
    if (filt == 1) { f0 = 60; }
    else if (filt == 2) { f0 = 115; f1 = 0 - 52; }
    else if (filt == 3) { f0 = 98; f1 = 0 - 55; }
    else if (filt >= 4) { f0 = 122; f1 = 0 - 60; }
    let o1: i64 = V_OLD[v];
    let o2: i64 = V_OLDER[v];
    for (let h: int = 0; h < 7; h = h + 1) {
        let w: i64 = SPU_RAM[((base + 1 + h) & 0x3FFFF) as int] as i64;
        for (let q: int = 0; q < 4; q = q + 1) {
            let n: i64 = (w >> (q * 4)) & 0xF;
            if (n >= 8) { n = n - 16; }
            let sm: i64 = ((n * 4096) >> sh) + ((o1 * f0 + o2 * f1 + 32) >> 6);
            if (sm > 32767) { sm = 32767; }
            if (sm < 0 - 32768) { sm = 0 - 32768; }
            o2 = o1;
            o1 = sm;
            V_BUF[v * 28 + h * 4 + q] = sm as i16;
        }
    }
    V_OLD[v] = o1;
    V_OLDER[v] = o2;
}

function spuKeyOn(mask: i64, base: int) => void {
    for (let b: int = 0; b < 16; b = b + 1) {
        let v: int = base + b;
        if (v < 24 && ((mask >> b) & 1) != 0) {
            V_ADDR[v] = ((SPU_REG[v * 8 + 3] as i64) * 4) & 0x3FFFF;
            V_REP[v] = V_ADDR[v];
            V_IDX[v] = 0;
            V_CNTR[v] = 0;
            V_OLD[v] = 0;
            V_OLDER[v] = 0;
            V_LVL[v] = 0;
            V_CNT[v] = 1;
            V_PH[v] = 1;
            spuDecode(v);
            // clear this voice's ENDX bit (regs 0x1D9C / 0x1D9E)
            let ei: int = 206 + (v >> 4);
            SPU_REG[ei] = ((SPU_REG[ei] as i64) & (0xFFFF - (1 << (v & 15)))) as u16;
        }
    }
}

function spuKeyOff(mask: i64, base: int) => void {
    for (let b: int = 0; b < 16; b = b + 1) {
        let v: int = base + b;
        if (v < 24 && ((mask >> b) & 1) != 0 && V_PH[v] != 0) {
            V_PH[v] = 4;
            V_CNT[v] = 1;
        }
    }
}

// One envelope tick for voice v.
function spuEnv(v: int) => void {
    let ph: i64 = V_PH[v];
    let lo: i64 = SPU_REG[v * 8 + 4] as i64;
    let hi: i64 = SPU_REG[v * 8 + 5] as i64;
    let shift: i64 = 0;
    let step: i64 = 0;
    let dec: bool = false;
    let expo: bool = false;
    if (ph == 1) {
        shift = (lo >> 10) & 31;
        step = 7 - ((lo >> 8) & 3);
        expo = (lo & 0x8000) != 0;
    } else if (ph == 2) {
        shift = (lo >> 4) & 15;
        step = 0 - 8;
        dec = true;
        expo = true;
    } else if (ph == 3) {
        shift = (hi >> 8) & 31;
        let sb: i64 = (hi >> 6) & 3;
        dec = (hi & 0x4000) != 0;
        if (dec) { step = 0 - 8 + sb; } else { step = 7 - sb; }
        expo = (hi & 0x8000) != 0;
    } else {
        shift = hi & 31;
        step = 0 - 8;
        dec = true;
        expo = (hi & 0x20) != 0;
    }
    let lvl: i64 = V_LVL[v];
    let cycles: i64 = 1;
    if (shift > 11) { cycles = 1 << (shift - 11); }
    let adj: i64 = step;
    if (shift < 11) { adj = step << (11 - shift); }
    if (expo && !dec && lvl > 0x6000) { cycles = cycles * 4; }
    if (expo && dec) { adj = (adj * lvl) >> 15; }
    V_CNT[v] = V_CNT[v] - 1;
    if (V_CNT[v] > 0) { return; }
    V_CNT[v] = cycles;
    lvl = lvl + adj;
    if (lvl < 0) { lvl = 0; }
    if (lvl > 0x7FFF) { lvl = 0x7FFF; }
    V_LVL[v] = lvl;
    if (ph == 1 && lvl >= 0x7FFF) { V_PH[v] = 2; V_CNT[v] = 1; }
    else if (ph == 2) {
        let sl: i64 = ((lo & 0xF) + 1) * 0x800;
        if (lvl <= sl) { V_PH[v] = 3; V_CNT[v] = 1; }
    }
    else if (ph == 4 && lvl == 0) { V_PH[v] = 0; }
    SPU_REG[v * 8 + 6] = lvl as u16;
}

// Move to the next ADPCM block (or loop / stop).
function spuNextBlock(v: int) => void {
    V_IDX[v] = 0;
    let fl: i64 = V_FLAGS[v];
    if ((fl & 1) != 0) {
        let ei: int = 206 + (v >> 4);
        SPU_REG[ei] = ((SPU_REG[ei] as i64) | (1 << (v & 15))) as u16;
        V_ADDR[v] = V_REP[v];
        if ((fl & 2) == 0) { V_LVL[v] = 0; V_PH[v] = 0; return; }
    } else {
        V_ADDR[v] = V_ADDR[v] + 8;
    }
    spuDecode(v);
}

// Produce one 44.1 kHz stereo frame.
function spuSample() => void {
    let l: i64 = 0;
    let r: i64 = 0;
    for (let v: int = 0; v < 24; v = v + 1) {
        if (V_PH[v] != 0) {
            spuEnv(v);
            if (V_PH[v] != 0) {
                let sm: i64 = V_BUF[v * 28 + (V_IDX[v] as int)] as i64;
                sm = (sm * V_LVL[v]) >> 15;
                l = l + ((sm * spuVol(SPU_REG[v * 8] as i64)) >> 14);
                r = r + ((sm * spuVol(SPU_REG[v * 8 + 1] as i64)) >> 14);
                let pitch: i64 = (SPU_REG[v * 8 + 2] as i64) & 0x3FFF;
                V_CNTR[v] = V_CNTR[v] + pitch;
                while (V_CNTR[v] >= 0x1000 && V_PH[v] != 0) {
                    V_CNTR[v] = V_CNTR[v] - 0x1000;
                    V_IDX[v] = V_IDX[v] + 1;
                    if (V_IDX[v] >= 28) { spuNextBlock(v); }
                }
            }
        }
    }
    spuXaPull();
    if (!XA_MUTE && (XA_CURL != 0 || XA_CURR != 0)) {
        if (!XA_STRICT) {
            l = l + XA_CURL;
            r = r + XA_CURR;
        } else if ((SPU_REG[213] as i64 & 1) != 0) {
            l = l + ((XA_CURL * spuVol(SPU_REG[216] as i64)) >> 14);
            r = r + ((XA_CURR * spuVol(SPU_REG[217] as i64)) >> 14);
        }
    }
    let cnt: i64 = SPU_REG[213] as i64;
    if ((cnt & 0x8000) == 0 || (cnt & 0x4000) == 0) { l = 0; r = 0; }    // disabled or muted
    l = (l * spuVol(SPU_REG[192] as i64)) >> 14;
    r = (r * spuVol(SPU_REG[193] as i64)) >> 14;
    if (l > 32767) { l = 32767; }
    if (l < 0 - 32768) { l = 0 - 32768; }
    if (r > 32767) { r = 32767; }
    if (r < 0 - 32768) { r = 0 - 32768; }
    if (l > SPU_MAXABS) { SPU_MAXABS = l; }
    if (0 - l > SPU_MAXABS) { SPU_MAXABS = 0 - l; }
    if (r > SPU_MAXABS) { SPU_MAXABS = r; }
    if (0 - r > SPU_MAXABS) { SPU_MAXABS = 0 - r; }
    if (SPU_OUT_N < 4096) {
        SPU_OUT[SPU_OUT_N * 2] = l as i16;
        SPU_OUT[SPU_OUT_N * 2 + 1] = r as i16;
        SPU_OUT_N = SPU_OUT_N + 1;
    }
}

function spuAudioPtr() => i16* { return &SPU_OUT[0]; }
function spuAudioCount() => int { return SPU_OUT_N; }
function spuAudioClear() => void { SPU_OUT_N = 0; }

function spuWrite(a: i64, v: i64) => void {
    let vv: i64 = v & 0xFFFF;
    let i: int = (((a - 0x1F801C00) >> 1) & 255) as int;
    SPU_REG[i] = vv as u16;
    if (a == 0x1F801DA6) { SPU_TADDR = vv * 4; }
    else if (a == 0x1F801DAA) {
        if ((vv & 0x40) == 0) { SPU_IRQ_FLAG = false; }     // clearing the IRQ9 enable acknowledges the flag
    }
    else if (a == 0x1F801DA8) {
        spuIrqCheck(SPU_TADDR, 1);
        SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] = vv as u16;
        SPU_TADDR = SPU_TADDR + 1;
    }
    else if (a == 0x1F801D88) { spuKeyOn(vv, 0); }
    else if (a == 0x1F801D8A) { spuKeyOn(vv, 16); }
    else if (a == 0x1F801D8C) { spuKeyOff(vv, 0); }
    else if (a == 0x1F801D8E) { spuKeyOff(vv, 16); }
    else if (a >= 0x1F801C00 && a < 0x1F801D80 && (a & 0xF) == 0xE) {
        V_REP[((a - 0x1F801C00) >> 4) as int] = vv * 4;     // manual repeat address
    }
}

// 8-bit write: merge into the existing halfword so the other byte is preserved,
// then go through spuWrite on the aligned address so DA6/DA8 side effects still fire.
function spuWrite8(a: i64, v: i64) => void {
    let al: i64 = a - (a & 1);
    let i: int = (((al - 0x1F801C00) >> 1) & 255) as int;
    let cur: i64 = SPU_REG[i] as i64;
    let b: i64 = v & 0xFF;
    let merged: i64 = 0;
    if ((a & 1) == 0) { merged = (cur & 0xFF00) | b; }
    else { merged = (cur & 0x00FF) | (b << 8); }
    spuWrite(al, merged);
}

// 32-bit write: two halfword writes, low half first
function spuWrite32(a: i64, v: i64) => void {
    let al: i64 = a - (a & 3);
    spuWrite(al, v & 0xFFFF);
    spuWrite(al + 2, (v >> 16) & 0xFFFF);
}

// DMA channel 4: one 32-bit word = two halfwords
function spuDmaWrite(w: i64) => void {
    spuIrqCheck(SPU_TADDR, 2);
    SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] = (w & 0xFFFF) as u16;
    SPU_RAM[((SPU_TADDR + 1) & 0x3FFFF) as int] = ((w >> 16) & 0xFFFF) as u16;
    SPU_TADDR = SPU_TADDR + 2;
}

function spuDmaRead() => i64 {
    spuIrqCheck(SPU_TADDR, 2);
    let lo: i64 = SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] as i64;
    let hi: i64 = SPU_RAM[((SPU_TADDR + 1) & 0x3FFFF) as int] as i64;
    SPU_TADDR = SPU_TADDR + 2;
    return lo | (hi << 16);
}

// Called with the CPU cycles just executed. 33868800 Hz / 44100 Hz = 768 cycles per sample.
function spuStep(cyc: i64) => void {
    SPU_ACC = SPU_ACC + cyc;
    while (SPU_ACC >= 768) {
        SPU_ACC = SPU_ACC - 768;
        spuSample();
    }
}

// debug: one line about the SPU state (call about once a second, e.g. from ps1Frame)
function spuDbg() => void {
    let act: int = 0;
    for (let v: int = 0; v < 24; v = v + 1) { if (V_PH[v] != 0) { act = act + 1; } }
    Console.print("SPUDBG cnt="); printHex(SPU_REG[213] as i64);
    Console.print(" mvolL="); printHex(SPU_REG[192] as i64);
    Console.print(" mvolR="); printHex(SPU_REG[193] as i64);
    Console.print(" voices="); Console.print(act);
    Console.print(" maxabs="); Console.print(SPU_MAXABS);
    Console.print(" outN="); Console.print(SPU_OUT_N);
    Console.print(" irqHits="); Console.print(SPU_IRQ_HITS);
    Console.print(" xaSec="); Console.print(XA_SECTORS);
    Console.print(" xaBuf="); Console.print(XA_W - XA_RD);
    Console.print(" xaDrop="); Console.print(XA_DROPPED);
    Console.print("\n");
    SPU_MAXABS = 0;
}
