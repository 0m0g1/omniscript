// examples/programs/gb/gba.os
/// Game Boy Advance core, stage 1: ARM7TDMI (ARM + THUMB), memory bus, interrupts, scanline timing,
/// a high-level BIOS subset (no BIOS file needed) and the LCD for BG modes 0, 1 (text layers), 3, 4 and 5.
/// Also DMA 0-3 (immediate, VBlank and HBlank start; transfers take no emulated time), timers 0-3, 128K flash save memory, Direct Sound A/B.
/// Also sprites (normal and affine).
/// Save states: saveState / loadState (whole machine, same idea as gb.os; needs a 589824 byte buffer).
/// Also rotation/scaling BGs (modes 1 and 2), windows (WIN0, WIN1, OBJ window), alpha blending and brightness fades,
/// semi-transparent sprites, and the four PSG sound channels (two squares with sweep/envelope, wave, noise).
/// Not done yet: mosaic, SRAM/EEPROM saves, save-type detection.
/// Same style as gb.os: fixed global storage, scalar fields in `GameBoyAdvance`, nothing heap-allocated.

module Console = import "standard/1/Console.os";

const M32: i64 = 4294967295;
const B31: i64 = 2147483648;
const B32: i64 = 4294967296;
const PK1: int = 1558265;          // PSG phase step per 44.1 kHz sample, 16.16 fixed point: squares (8 steps per cycle)
const PK3: int = 3116530;          // wave channel (32 samples per cycle)
const PK4: int = 779132;          // noise LFSR clock

let GBIOS: u8[16384];
let GEWRAM: u8[262144];
let GIWRAM: u8[32768];
let GIO: u8[1024];
let GPAL: u8[1024];
let GVRAM: u8[98304];
let GOAM: u8[1024];
let GROM: u8[33554432];
let GSAVE: u8[131072];
let GTMP: u8[262144];            // scratch for BIOS decompression
let GFB: u8[153600];             // 240 x 160 RGBA
let LB: int[240];                // one scanline, BGR555
let OBJC: int[240];              // sprite colour per pixel of the line
let OBJP: int[240];              // sprite priority per pixel, 4 = no sprite
let OBJT: int[240];              // 1 = the sprite pixel is semi-transparent
let OBJWIN: int[240];            // 1 = pixel covered by an OBJ-window sprite
let LAYN: int[8];                // debug: non-transparent pixels per layer on line 80 (BG0-3, OBJ)
let BGL: int[960];               // BG layers 0-3 of the current line: BGR555, or -1 = transparent
let WINM: int[240];              // window control per pixel: bits 0-3 BG0-3, 4 OBJ, 5 effects
let BORD: int[4];                // active BGs sorted by priority (then by number)
let BPRI: int[4];                // their priorities
let SMPPC: i64[16];              // debug: program counter samples
let SMPOP: i64[16];              // opcode at each sample
let SMPRD: i64[16];              // last data read address at each sample
let SMPTH: int[16];
let IEWPC: i64[16];              // debug: last writes to IE (and IntrWait's own IE changes)
let IEWV: int[16];
let IEWO: int[16];
let IEWF: int[16];
let TRPC: i64[16];               // debug: last executed PCs (frozen at the first undefined opcode)
let BADR: i64[16];               // debug: registers at the first undefined opcode
let JFROM: i64[32];              // debug: last 32 non-sequential PC changes: from, to, lr, thumb
let JTO: i64[32];
let JLR: i64[32];
let JTH: int[32];
let IWWP: i64[256];            // debug: pc of last writer of each IWRAM word at 0x03000000..0x030003FF (1 = BIOS clear)
let EV: i64[1280];              // debug event log: 160 records x 8 (kind, frame, a..f)
let EVC: int[8];
let W7: i64[160];              // debug: ring of the last 20 writes to the struct fields (8 values each)
let EV5L: i64[16];
let SWIH: int[256];            // debug: swi call histogram
let QDBG: int = 0;             // debug mode: 1 = print the chatty logs (set with GameBoyAdvance.setDebug)
let IWWF: int[256];            // debug: frame of that write
let EBITS: int[96];              // EEPROM serial bit buffer for the request being received
let REFX: int[2];                // affine BG2 / BG3 reference points for the current line
let REFY: int[2];
let RDIRTY: int[2];              // reference point register written since the last latch
let PON: int[4];                 // PSG channel running
let PVOL: int[4];                // envelope volume 0-15
let PENVT: int[4];               // envelope timer
let PLEN: int[4];                // length counter
let PPH: int[4];                 // phase, 16.16
let WAVE: u8[32];                // wave RAM, two banks of 16 bytes
let DUTYP: int[4];               // square duty patterns

let R: i64[16];                  // visible registers
let BR13: i64[6];                // banked r13 / r14 / SPSR per bank: 0 usr+sys, 1 fiq, 2 irq, 3 svc, 4 abt, 5 und
let BR14: i64[6];
let BSPSR: i64[6];
let USRHI: i64[5];               // user r8..r12 while FIQ is active
let FIQHI: i64[5];
let W16: int[16];                // access cost by address region (16-bit)
let W32: int[16];                // access cost by address region (32-bit)
let DSRC: i64[4];                // DMA internal source address, latched on enable
let DDST: i64[4];                // DMA internal destination address
let TCNT: int[4];                // timer counters (GIO holds the reload values)
let TSUB: int[4];                // timer prescaler remainders
let FIFO: u8[64];                // Direct Sound FIFOs, 32 bytes each (A, then B)
let FHEAD: int[2];
let FLEN: int[2];
let FCUR: int[2];                // sample currently being played, signed
let GAUD: i16[16384];            // output: 44.1 kHz interleaved stereo, 8192 frames

function s32(x: i64) => i64 {
    let r: i64 = x;
    if (x >= B31) { r = x - B32; }
    return r;
}

function ror32(x: i64, n: int) => i64 {
    let k: int = n & 31;
    let r: i64 = x;
    if (k != 0) { r = ((x >> k) | (x << (32 - k))) & M32; }
    return r;
}

function bankOf(mode: int) => int {
    let b: int = 0;
    if (mode == 0x11) { b = 1; }
    if (mode == 0x12) { b = 2; }
    if (mode == 0x13) { b = 3; }
    if (mode == 0x17) { b = 4; }
    if (mode == 0x1B) { b = 5; }
    return b;
}

function mk32(b0: int, b1: int, b2: int, b3: int) => i64 {
    let v: i64 = b0 as i64;
    v = v | ((b1 as i64) << 8);
    v = v | ((b2 as i64) << 16);
    v = v | ((b3 as i64) << 24);
    return v;
}

// 32 x 32 -> low 32 bits, without overflowing a signed 64-bit intermediate.
function mul32(a: i64, b: i64) => i64 {
    let lo: i64 = (a * (b & 65535)) & M32;
    let hi: i64 = (((a * (b >> 16)) & 65535) << 16) & M32;
    return (lo + hi) & M32;
}

// Unsigned 32 x 32 -> 64: returns the low word, the high word goes to MULHI.
let MULHI: i64 = 0;
function umul64(a: i64, b: i64) => i64 {
    let p0: i64 = a * (b & 65535);
    let p1: i64 = a * (b >> 16);
    let low: i64 = p0 + ((p1 & 65535) << 16);
    MULHI = ((p1 >> 16) + (low >> 32)) & M32;
    return low & M32;
}

// ---------------------------------------------------------------- save states (helpers: little-endian cursor writer / reader)
const GSMAGIC: int = 1396785735;   // "GBAS"
let GSP: int = 0;

function gsPut(b: u8*, v: i64, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        b[GSP + i] = ((v >> (i * 8)) & 255) as u8;
    }
    GSP = GSP + n;
}

function gsGet(b: u8*, n: int) => i64 {
    let v: i64 = 0;
    for (let i: int = 0; i < n; i = i + 1) {
        v = v | ((b[GSP + i] as i64) << (i * 8));
    }
    GSP = GSP + n;
    return v;
}

function gsInt(b: u8*, v: int) => void { gsPut(b, v as i64, 4); }
function gsI64(b: u8*, v: i64) => void { gsPut(b, v, 8); }
function gsBool(b: u8*, v: bool) => void {
    let t: i64 = 0;
    if (v) { t = 1; }
    gsPut(b, t, 1);
}
function gsGetInt(b: u8*) => int {
    let v: i64 = gsGet(b, 4);
    if (v >= B31) { v = v - B32; }
    return v as int;
}
function gsGetI64(b: u8*) => i64 { return gsGet(b, 8); }
function gsGetBool(b: u8*) => bool { return gsGet(b, 1) != 0; }

function gsPutU8(b: u8*, a: u8*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { b[GSP + i] = a[i]; }
    GSP = GSP + n;
}
function gsGetU8(b: u8*, a: u8*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { a[i] = b[GSP + i]; }
    GSP = GSP + n;
}
function gsPutInts(b: u8*, a: int*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { gsInt(b, a[i]); }
}
function gsGetInts(b: u8*, a: int*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { a[i] = gsGetInt(b); }
}
function gsPutI64s(b: u8*, a: i64*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { gsI64(b, a[i]); }
}
function gsGetI64s(b: u8*, a: i64*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { a[i] = gsGetI64(b); }
}

struct GameBoyAdvance {
    flN: int = 0;
    flZ: int = 0;
    flC: int = 0;
    flV: int = 0;
    ctl: int = 0x1F;             // I (0x80), F (0x40), T (0x20), mode (0x1F)
    shc: int = 0;                // shifter carry out
    ac: int = 0;                 // carry / overflow of the last addc()
    av: int = 0;
    cyc: int = 0;                // cycles of the current step
    halted: bool = false;
    waiting: bool = false;       // inside IntrWait / VBlankIntrWait
    waitFlags: int = 0;
    iff: int = 0;                // IF register
    romLen: int = 0;
    lineCyc: int = 0;
    ly: int = 0;
    hbl: bool = false;
    frameDone: bool = false;
    keys: int = 0;               // 1 = down: 0 A, 1 B, 2 Select, 3 Start, 4 Right, 5 Left, 6 Up, 7 Down, 8 R, 9 L
    smpN: int = 0;
    iwL: int = 0;
    jN: int = 0;
    prevPc: i64 = 0;
    expectPc: i64 = 0;
    jFrozen: int = 0;
    firstPc: i64 = 0;
    firstOp: i64 = 0;
    firstCtl: int = 0;
    firstSwi: int = 0;
    firstHead: int = 0;
    irqEntLr: i64 = 0;
    irqEntSp: i64 = 0;
    irqEntPc: i64 = 0;
    irqChk: int = 0;
    clobN: int = 0;
    clobSwi: int = 0;
    clobR0: i64 = 0;
    clobR1: i64 = 0;
    clobR2: i64 = 0;
    clobLr: i64 = 0;
    clobSp: i64 = 0;
    ovlSwi: int = 0;
    evN: int = 0;
    w7N: int = 0;
    poolResets: int = 0;
    w7P: int = 0;
    cmpDepth: int = 0;
    stkL: int = 0;
    irqDepth: int = 0;           // IRQ handlers currently running (entered, BIOS return stub not yet reached)
    iewN: int = 0;
    lastSwiAny: int = 0;
    swiCnt: int = 0;
    smpI: int = 0;
    lastRd: i64 = 0;
    badOps: int = 0;             // undefined instructions seen (executed as NOP)
    lastBad: i64 = 0;
    swiMiss: int = 0;            // BIOS calls that are not implemented yet
    lastSwi: int = 0;
    lzN: int = 0;
    dmaL: int = 0;
    affL: int = 0;
    battery: bool = false;
    ramBytes: int = 0;
    flStep: int = 0;             // flash unlock sequence: 0, 1 (after AA), 2 (after 55)
    flId: bool = false;          // chip identification mode
    flErase: bool = false;       // 0x80 seen, waiting for the erase command
    flProg: bool = false;        // next write programs a byte
    flSel: bool = false;         // next write selects the 64K bank
    flBank: int = 0;
    saveDirty: bool = false;     // flash changed since the host last wrote it out
    saveType: int = 0;           // 0 flash 128K (default), 1 SRAM 32K, 2 EEPROM (512 B or 8 KB)
    eepN: int = 0;               // bits received so far for the current EEPROM request
    eepBits: int = 0;            // address width: 6 (512 B chip) or 14 (8 KB chip), 0 = not known yet
    eepPos: int = 68;            // read position in the 68-bit read reply, 68 = idle (reads give 1 = ready)
    eepAddr: int = 0;            // block number of the pending read
    audN: int = 0;               // stereo frames waiting in GAUD
    audAcc: int = 0;             // resampling accumulator
    lfsr: int = 0x7FFF;          // noise channel shift register
    sFreq: int = 0;              // channel 1 sweep shadow frequency
    sT: int = 0;                 // channel 1 sweep timer
    sEn: bool = false;
    fsAcc: int = 0;              // frame sequencer accumulator (512 Hz against 44.1 kHz)
    fsPos: int = 0;
    hpLi: int = 0;               // DC blocker state, left and right
    hpLo: int = 0;
    hpRi: int = 0;
    hpRo: int = 0;
    psgL: int = 0;               // PSG mix of the current sample
    psgR: int = 0;
    nf: int = 0;                 // compositor: layers found so far for this pixel
    rl: int = 0;                 // lines rendered since reset (debug)
    semi: bool = false;          // a semi-transparent sprite pixel exists on this line
    t1c: int = 0;                // top layer colour and layer bit
    t1l: int = 0;
    t2c: int = 0;                // layer below it
    t2l: int = 0;

    // ---------------------------------------------------------------- save states
    // Whole machine (CPU, RAM, video, I/O, timers, DMA, sound, flash/EEPROM save memory). The ROM is not part of it.
    // Header: magic, total length, kind (2 = GBA), stamp (i64), layout version, ROM length. The length of a state is
    // about 530 KB, so the caller's buffer must hold at least 589824 bytes. Debug counters are not saved.
    // When you add a field or array below, add it to both saveState and loadState, in the same order, and bump the layout version.
    saveState(b: u8*, stamp: i64) => int {
        GSP = 0;
        gsInt(b, GSMAGIC);
        gsInt(b, 0);
        gsInt(b, 2);
        gsI64(b, stamp);
        gsInt(b, 1);
        gsInt(b, this.romLen);
        gsInt(b, this.flN);
        gsInt(b, this.flZ);
        gsInt(b, this.flC);
        gsInt(b, this.flV);
        gsInt(b, this.ctl);
        gsInt(b, this.shc);
        gsInt(b, this.ac);
        gsInt(b, this.av);
        gsBool(b, this.halted);
        gsBool(b, this.waiting);
        gsInt(b, this.waitFlags);
        gsInt(b, this.iff);
        gsInt(b, this.lineCyc);
        gsInt(b, this.ly);
        gsBool(b, this.hbl);
        gsBool(b, this.frameDone);
        gsBool(b, this.battery);
        gsInt(b, this.flStep);
        gsBool(b, this.flId);
        gsBool(b, this.flErase);
        gsBool(b, this.flProg);
        gsBool(b, this.flSel);
        gsInt(b, this.flBank);
        gsInt(b, this.saveType);
        gsInt(b, this.eepN);
        gsInt(b, this.eepBits);
        gsInt(b, this.eepPos);
        gsInt(b, this.eepAddr);
        gsInt(b, this.audAcc);
        gsInt(b, this.lfsr);
        gsInt(b, this.sFreq);
        gsInt(b, this.sT);
        gsBool(b, this.sEn);
        gsInt(b, this.fsAcc);
        gsInt(b, this.fsPos);
        gsInt(b, this.hpLi);
        gsInt(b, this.hpLo);
        gsInt(b, this.hpRi);
        gsInt(b, this.hpRo);
        gsInt(b, this.psgL);
        gsInt(b, this.psgR);
        gsInt(b, this.irqDepth);
        gsPutU8(b, GEWRAM, 262144);
        gsPutU8(b, GIWRAM, 32768);
        gsPutU8(b, GIO, 1024);
        gsPutU8(b, GPAL, 1024);
        gsPutU8(b, GVRAM, 98304);
        gsPutU8(b, GOAM, 1024);
        gsPutU8(b, GSAVE, 131072);
        gsPutI64s(b, R, 16);
        gsPutI64s(b, BR13, 6);
        gsPutI64s(b, BR14, 6);
        gsPutI64s(b, BSPSR, 6);
        gsPutI64s(b, USRHI, 5);
        gsPutI64s(b, FIQHI, 5);
        gsPutI64s(b, DSRC, 4);
        gsPutI64s(b, DDST, 4);
        gsPutInts(b, TCNT, 4);
        gsPutInts(b, TSUB, 4);
        gsPutU8(b, FIFO, 64);
        gsPutInts(b, FHEAD, 2);
        gsPutInts(b, FLEN, 2);
        gsPutInts(b, FCUR, 2);
        gsPutInts(b, PON, 4);
        gsPutInts(b, PVOL, 4);
        gsPutInts(b, PENVT, 4);
        gsPutInts(b, PLEN, 4);
        gsPutInts(b, PPH, 4);
        gsPutU8(b, WAVE, 32);
        gsPutInts(b, REFX, 2);
        gsPutInts(b, REFY, 2);
        gsPutInts(b, RDIRTY, 2);
        gsPutInts(b, EBITS, 96);
        let total: int = GSP + 4;
        GSP = 4;
        gsInt(b, total);
        GSP = total - 4;
        gsInt(b, GSMAGIC);
        return GSP;
    }

    // Returns false (and leaves the machine alone) when the data is not a GBA state of this ROM and layout.
    loadState(b: u8*, n: int) => bool {
        if (n < 40) { return false; }
        GSP = 0;
        if (gsGetInt(b) != GSMAGIC) { return false; }
        if (gsGetInt(b) != n) { return false; }
        if (gsGetInt(b) != 2) { return false; }
        GSP = n - 4;
        if (gsGetInt(b) != GSMAGIC) { return false; }
        GSP = 20;
        if (gsGetInt(b) != 1) { return false; }
        if (gsGetInt(b) != this.romLen) { return false; }
        this.flN = gsGetInt(b);
        this.flZ = gsGetInt(b);
        this.flC = gsGetInt(b);
        this.flV = gsGetInt(b);
        this.ctl = gsGetInt(b);
        this.shc = gsGetInt(b);
        this.ac = gsGetInt(b);
        this.av = gsGetInt(b);
        this.halted = gsGetBool(b);
        this.waiting = gsGetBool(b);
        this.waitFlags = gsGetInt(b);
        this.iff = gsGetInt(b);
        this.lineCyc = gsGetInt(b);
        this.ly = gsGetInt(b);
        this.hbl = gsGetBool(b);
        this.frameDone = gsGetBool(b);
        this.battery = gsGetBool(b);
        this.flStep = gsGetInt(b);
        this.flId = gsGetBool(b);
        this.flErase = gsGetBool(b);
        this.flProg = gsGetBool(b);
        this.flSel = gsGetBool(b);
        this.flBank = gsGetInt(b);
        this.saveType = gsGetInt(b);
        this.eepN = gsGetInt(b);
        this.eepBits = gsGetInt(b);
        this.eepPos = gsGetInt(b);
        this.eepAddr = gsGetInt(b);
        this.audAcc = gsGetInt(b);
        this.lfsr = gsGetInt(b);
        this.sFreq = gsGetInt(b);
        this.sT = gsGetInt(b);
        this.sEn = gsGetBool(b);
        this.fsAcc = gsGetInt(b);
        this.fsPos = gsGetInt(b);
        this.hpLi = gsGetInt(b);
        this.hpLo = gsGetInt(b);
        this.hpRi = gsGetInt(b);
        this.hpRo = gsGetInt(b);
        this.psgL = gsGetInt(b);
        this.psgR = gsGetInt(b);
        this.irqDepth = gsGetInt(b);
        gsGetU8(b, GEWRAM, 262144);
        gsGetU8(b, GIWRAM, 32768);
        gsGetU8(b, GIO, 1024);
        gsGetU8(b, GPAL, 1024);
        gsGetU8(b, GVRAM, 98304);
        gsGetU8(b, GOAM, 1024);
        gsGetU8(b, GSAVE, 131072);
        gsGetI64s(b, R, 16);
        gsGetI64s(b, BR13, 6);
        gsGetI64s(b, BR14, 6);
        gsGetI64s(b, BSPSR, 6);
        gsGetI64s(b, USRHI, 5);
        gsGetI64s(b, FIQHI, 5);
        gsGetI64s(b, DSRC, 4);
        gsGetI64s(b, DDST, 4);
        gsGetInts(b, TCNT, 4);
        gsGetInts(b, TSUB, 4);
        gsGetU8(b, FIFO, 64);
        gsGetInts(b, FHEAD, 2);
        gsGetInts(b, FLEN, 2);
        gsGetInts(b, FCUR, 2);
        gsGetInts(b, PON, 4);
        gsGetInts(b, PVOL, 4);
        gsGetInts(b, PENVT, 4);
        gsGetInts(b, PLEN, 4);
        gsGetInts(b, PPH, 4);
        gsGetU8(b, WAVE, 32);
        gsGetInts(b, REFX, 2);
        gsGetInts(b, REFY, 2);
        gsGetInts(b, RDIRTY, 2);
        gsGetInts(b, EBITS, 96);
        if (GSP != n - 4) {
            // the layout did not match after all: start the game over instead of running on garbage
            this.reset();
            return false;
        }
        this.audN = 0;
        this.frameDone = false;
        this.cyc = 0;
        this.expectPc = R[15];
        this.prevPc = R[15];
        this.saveDirty = true;
        // the keys held right now belong to the player, not to the state
        let inv: int = (~this.keys) & 0x3FF;
        GIO[0x130] = (inv & 255) as u8;
        GIO[0x131] = ((inv >> 8) & 3) as u8;
        return true;
    }

    // ---------------------------------------------------------------- setup
    reset() => void {
        for (let i: int = 0; i < 16; i = i + 1) { R[i] = 0; }
        for (let i: int = 0; i < 6; i = i + 1) { BR13[i] = 0; BR14[i] = 0; BSPSR[i] = 0; }
        for (let i: int = 0; i < 5; i = i + 1) { USRHI[i] = 0; FIQHI[i] = 0; }
        for (let i: int = 0; i < 262144; i = i + 1) { GEWRAM[i] = 0 as u8; }
        for (let i: int = 0; i < 32768; i = i + 1) { GIWRAM[i] = 0 as u8; }
        for (let i: int = 0; i < 1024; i = i + 1) { GIO[i] = 0 as u8; GPAL[i] = 0 as u8; GOAM[i] = 0 as u8; }
        for (let i: int = 0; i < 98304; i = i + 1) { GVRAM[i] = 0 as u8; }
        for (let i: int = 0; i < 153600; i = i + 1) { GFB[i] = 0 as u8; }
        for (let i: int = 0; i < 4; i = i + 1) { DSRC[i] = 0; DDST[i] = 0; TCNT[i] = 0; TSUB[i] = 0; }
        this.flStep = 0;
        this.flId = false;
        this.flErase = false;
        this.flProg = false;
        this.flSel = false;
        this.flBank = 0;
        this.eepN = 0;
        this.eepPos = 68;
        this.fifoReset(0);
        this.fifoReset(1);
        this.audN = 0;
        this.audAcc = 0;
        this.psgReset();
        for (let i: int = 0; i < 2; i = i + 1) { REFX[i] = 0; REFY[i] = 0; RDIRTY[i] = 1; }
        for (let i: int = 0; i < 8; i = i + 1) { LAYN[i] = 0; }
        this.initTables();
        this.initBios();
        this.flN = 0; this.flZ = 0; this.flC = 0; this.flV = 0;
        this.ctl = 0x1F;
        // post-BIOS state: system mode, stacks as the real BIOS leaves them
        BR13[3] = 0x03007FE0;
        BR13[2] = 0x03007FA0;
        R[13] = 0x03007F00;
        R[15] = 0x08000000;
        this.halted = false;
        this.waiting = false;
        this.waitFlags = 0;
        this.irqDepth = 0;
        this.iff = 0;
        this.lineCyc = 0;
        this.ly = 0;
        this.hbl = false;
        this.frameDone = false;
        this.badOps = 0;
        this.swiMiss = 0;
        GIO[0x130] = 0xFF as u8;
        GIO[0x131] = 0x03 as u8;
        GIO[0x088] = 0x00 as u8;
        GIO[0x089] = 0x02 as u8;     // SOUNDBIAS
        this.affIdentity();
        this.keys = 0;
    }

    initTables() => void {
        for (let i: int = 0; i < 16; i = i + 1) { W16[i] = 1; W32[i] = 1; }
        W16[2] = 3; W32[2] = 6;
        W32[5] = 2; W32[6] = 2;
        for (let i: int = 8; i < 14; i = i + 1) { W16[i] = 2; W32[i] = 4; }
        W16[14] = 5; W32[14] = 5; W16[15] = 5; W32[15] = 5;
    }

    // Tiny BIOS: the IRQ vector and handler, so games get the usual "call the routine at 0x03007FFC" behaviour.
    initBios() => void {
        for (let i: int = 0; i < 16384; i = i + 1) { GBIOS[i] = 0 as u8; }
        this.biosW(0x18, 0xEA000042);     // b 0x128
        this.biosW(0x128, 0xE92D500F);    // stmfd sp!, {r0-r3, r12, lr}
        this.biosW(0x12C, 0xE3A00301);    // mov r0, #0x04000000
        this.biosW(0x130, 0xE28FE000);    // add lr, pc, #0
        this.biosW(0x134, 0xE510F004);    // ldr pc, [r0, #-4]
        this.biosW(0x138, 0xE8BD500F);    // ldmfd sp!, {r0-r3, r12, lr}
        this.biosW(0x13C, 0xE25EF004);    // subs pc, lr, #4
    }

    biosW(o: int, v: i64) => void {
        GBIOS[o] = (v & 255) as u8;
        GBIOS[o + 1] = ((v >> 8) & 255) as u8;
        GBIOS[o + 2] = ((v >> 16) & 255) as u8;
        GBIOS[o + 3] = ((v >> 24) & 255) as u8;
    }

    romPtr() => u8* { return GROM; }

    // Called after the ROM bytes were read straight into romPtr().
    romReady(len: int) => bool {
        let ok: bool = false;
        if (len >= 192 && len <= 33554432) {
            this.romLen = len;
            this.detectSave();
            this.eepBits = 0;
            for (let i: int = 0; i < 131072; i = i + 1) { GSAVE[i] = 255 as u8; }   // erased flash
            this.saveDirty = false;
            this.reset();
            ok = true;
        }
        return ok;
    }

    // Finds the save library tag the SDK links into the ROM ("FLASH1M_V", "EEPROM_V", "SRAM_V" ...).
    setDebug(on: bool) => void {
        if (on) { QDBG = 1; } else { QDBG = 0; }
    }

    detectSave() => void {
        let hasFlash: bool = false;
        let hasEep: bool = false;
        let hasSram: bool = false;
        let lim: int = this.romLen - 12;
        for (let i: int = 0; i < lim; i = i + 4) {
            let c0: int = GROM[i];
            if (c0 == 69 || c0 == 83 || c0 == 70) {
                let c1: int = GROM[i + 1];
                let c2: int = GROM[i + 2];
                let c3: int = GROM[i + 3];
                let c4: int = GROM[i + 4];
                let c5: int = GROM[i + 5];
                if (c0 == 69 && c1 == 69 && c2 == 80 && c3 == 82 && c4 == 79 && c5 == 77) { hasEep = true; }
                if (c0 == 83 && c1 == 82 && c2 == 65 && c3 == 77 && c4 == 95) { hasSram = true; }
                if (c0 == 70 && c1 == 76 && c2 == 65 && c3 == 83 && c4 == 72) { hasFlash = true; }
            }
        }
        this.saveType = 0;
        if (!hasFlash && hasEep) { this.saveType = 2; }
        if (!hasFlash && !hasEep && hasSram) { this.saveType = 1; }
        if (QDBG == 1) {
            Console.print("save type: ");
            if (this.saveType == 0) { Console.println("flash 128K (or none found)"); }
            if (this.saveType == 1) { Console.println("SRAM 32K"); }
            if (this.saveType == 2) { Console.println("EEPROM"); }
        }
    }

    // ---------------------------------------------------------------- EEPROM (serial, accessed with DMA3 at 0x0D000000)
    eepZone(a: i64) => bool {
        let ok: bool = (this.saveType == 2);
        if (ok && this.romLen > 16777216) {
            if ((a & 16777215) < 16776960) { ok = false; }
        }
        return ok;
    }

    eepRead() => int {
        let r: int = 1;
        if (this.eepPos < 68) {
            if (this.eepPos >= 4) {
                let k: int = this.eepPos - 4;
                let b: int = GSAVE[(this.eepAddr * 8 + (k >> 3)) & 131071];
                r = (b >> (7 - (k & 7))) & 1;
            } else {
                r = 0;
            }
            this.eepPos = this.eepPos + 1;
        }
        return r;
    }

    eepAddrOf(ab: int) => int {
        let ad: int = 0;
        for (let i: int = 0; i < ab; i = i + 1) { ad = ad * 2 + EBITS[2 + i]; }
        if (ab == 6) { ad = ad & 63; } else { ad = ad & 1023; }
        return ad;
    }

    eepWrite(b: int) => void {
        if (this.eepN < 90) { EBITS[this.eepN] = b & 1; }
        this.eepN = this.eepN + 1;
        let ab: int = this.eepBits;
        if (ab == 0) { ab = 14; }
        if (this.eepN >= 2) {
            let cmd: int = EBITS[0] * 2 + EBITS[1];
            if (cmd < 2) {
                this.eepN = 0;
            } else if (cmd == 3 && this.eepN == 3 + ab) {
                this.eepAddr = this.eepAddrOf(ab);
                this.eepPos = 0;
                this.eepN = 0;
            } else if (cmd == 2 && this.eepN == 3 + ab + 64) {
                let ad: int = this.eepAddrOf(ab);
                for (let j: int = 0; j < 8; j = j + 1) {
                    let v: int = 0;
                    for (let k: int = 0; k < 8; k = k + 1) { v = v * 2 + EBITS[2 + ab + j * 8 + k]; }
                    GSAVE[(ad * 8 + j) & 131071] = v as u8;
                }
                this.saveDirty = true;
                this.eepPos = 68;
                this.eepN = 0;
            } else if (this.eepN > 3 + ab + 64) {
                this.eepN = 0;
            }
        }
    }

    title() => char* {
        // title field of the header, 12 bytes, printed as far as it is printable; the C string lives in GTMP
        let n: int = 0;
        let done: bool = false;
        for (let i: int = 0; i < 12; i = i + 1) {
            let ch: int = GROM[0xA0 + i];
            if (ch < 32 || ch > 126) { done = true; }
            if (!done) { GTMP[n] = ch as u8; n = n + 1; }
        }
        GTMP[n] = 0 as u8;
        return GTMP as char*;
    }

    framebuffer() => u8* { return GFB; }
    savePtr() => u8* { return GSAVE; }       // 131072 bytes; load a save file here after romReady()
    width() => int { return 240; }
    height() => int { return 160; }
    getPc() => i64 { return R[15]; }
    getReg(i: int) => i64 { return R[i & 15]; }

    // idx: 0 A, 1 B, 2 Select, 3 Start, 4 Right, 5 Left, 6 Up, 7 Down, 8 R, 9 L
    setKey(idx: int, down: bool) => void {
        let m: int = 1 << idx;
        if (down) { this.keys = this.keys | m; } else { this.keys = this.keys & (~m); }
        let inv: int = (~this.keys) & 0x3FF;
        GIO[0x130] = (inv & 255) as u8;
        GIO[0x131] = ((inv >> 8) & 3) as u8;
    }

    // ---------------------------------------------------------------- flash (Macronix 128K)
    flashRead(o: int) => int {
        if (this.saveType == 1) { return GSAVE[o & 32767]; }
        let r: int = GSAVE[this.flBank * 65536 + o];
        if (this.flId) {
            if (o == 0) { r = 0xC2; }        // manufacturer
            if (o == 1) { r = 0x09; }        // device
        }
        return r;
    }

    flashWrite(o: int, v: int) => void {
        if (this.saveType == 1) {
            GSAVE[o & 32767] = v as u8;
            this.saveDirty = true;
            return;
        }
        if (this.flProg) {
            GSAVE[this.flBank * 65536 + o] = v as u8;
            this.flProg = false;
            this.saveDirty = true;
        } else if (this.flSel) {
            this.flBank = v & 1;
            this.flSel = false;
        } else if (this.flStep == 0) {
            if (o == 0x5555 && v == 0xAA) { this.flStep = 1; }
            else if (v == 0xF0) { this.flId = false; }
        } else if (this.flStep == 1) {
            this.flStep = 0;
            if (o == 0x2AAA && v == 0x55) { this.flStep = 2; }
        } else {
            this.flStep = 0;
            if (this.flErase && v == 0x30) {
                let first: int = this.flBank * 65536 + (o & 0xF000);
                for (let i: int = 0; i < 4096; i = i + 1) { GSAVE[first + i] = 255 as u8; }
                this.flErase = false;
                this.saveDirty = true;
            } else if (o == 0x5555) {
                if (v == 0x90) { this.flId = true; }
                if (v == 0xF0) { this.flId = false; }
                if (v == 0xA0) { this.flProg = true; }
                if (v == 0xB0) { this.flSel = true; }
                if (v == 0x10 && this.flErase) {
                    for (let i: int = 0; i < 131072; i = i + 1) { GSAVE[i] = 255 as u8; }
                    this.saveDirty = true;
                }
                this.flErase = (v == 0x80);
            }
        }
    }

    // ---------------------------------------------------------------- memory (no timing)
    vramOff(o: int) => int {
        let v: int = o & 131071;
        if (v >= 98304) { v = v - 32768; }
        return v;
    }

    get8(a: i64) => int {
        let reg: int = ((a >> 24) & 15) as int;
        let o: int = (a & 16777215) as int;
        let r: int = 0;
        if (reg == 0) {
            if (o < 16384) { r = GBIOS[o]; }
        } else if (reg == 2) {
            r = GEWRAM[o & 262143];
        } else if (reg == 3) {
            r = GIWRAM[o & 32767];
        } else if (reg == 4) {
            if (o < 1024) {
                r = GIO[o];
                if (o == 0x202) { r = this.iff & 255; }
                if (o == 0x203) { r = (this.iff >> 8) & 255; }
                if (o >= 0x100 && o < 0x110 && (o & 2) == 0) {
                    // reading TMxCNT_L gives the counter, not the reload value
                    let tc: int = TCNT[(o - 0x100) >> 2];
                    if ((o & 1) == 0) { r = tc & 255; } else { r = (tc >> 8) & 255; }
                }
            }
        } else if (reg == 5) {
            r = GPAL[o & 1023];
        } else if (reg == 6) {
            r = GVRAM[this.vramOff(o)];
        } else if (reg == 7) {
            r = GOAM[o & 1023];
        } else if (reg == 13 && this.eepZone(a)) {
            r = this.eepRead();
        } else if (reg >= 8 && reg <= 13) {
            let ro: int = (a & 33554431) as int;
            if (ro < this.romLen) {
                r = GROM[ro];
            } else {
                let hw: int = (ro >> 1) & 65535;
                if ((ro & 1) == 0) { r = hw & 255; } else { r = (hw >> 8) & 255; }
            }
        } else if (reg == 14 || reg == 15) {
            r = this.flashRead(o & 65535);
        }
        return r;
    }

    get16(a: i64) => int {
        let aa: i64 = a & 4294967294;
        let reg: int = ((aa >> 24) & 15) as int;
        let r: int = 0;
        let fast: bool = false;
        if (reg == 13 && this.eepZone(aa)) {
            r = this.eepRead();
            fast = true;
        } else if (reg >= 8 && reg <= 13) {
            let ro: int = (aa & 33554431) as int;
            if (ro + 1 < this.romLen) {
                let lo: int = GROM[ro];
                let hi: int = GROM[ro + 1];
                r = lo | (hi << 8);
                fast = true;
            }
        } else if (reg == 3) {
            let o3: int = (aa & 32767) as int;
            let lo3: int = GIWRAM[o3];
            let hi3: int = GIWRAM[o3 + 1];
            r = lo3 | (hi3 << 8);
            fast = true;
        }
        if (!fast) {
            let b0: int = this.get8(aa);
            let b1: int = this.get8(aa + 1);
            r = b0 | (b1 << 8);
        }
        return r;
    }

    get32(a: i64) => i64 {
        let aa: i64 = a & 4294967292;
        let reg: int = ((aa >> 24) & 15) as int;
        let r: i64 = 0;
        let fast: bool = false;
        if (reg >= 8 && reg <= 13) {
            let ro: int = (aa & 33554431) as int;
            if (ro + 3 < this.romLen) {
                r = mk32(GROM[ro], GROM[ro + 1], GROM[ro + 2], GROM[ro + 3]);
                fast = true;
            }
        } else if (reg == 3) {
            let o3: int = (aa & 32767) as int;
            r = mk32(GIWRAM[o3], GIWRAM[o3 + 1], GIWRAM[o3 + 2], GIWRAM[o3 + 3]);
            fast = true;
        }
        if (!fast) {
            let lo: int = this.get16(aa);
            let hi: int = this.get16(aa + 2);
            r = (lo as i64) | ((hi as i64) << 16);
        }
        return r;
    }

    logIe(o: int, v: int) => void {
        let i: int = this.iewN & 15;
        IEWPC[i] = R[15];
        IEWV[i] = v;
        IEWO[i] = o;
        IEWF[i] = LAYN[6];
        this.iewN = this.iewN + 1;
    }

    wrIO8(o: int, v: int) => void {
        if (o >= 1024) { return; }
        if (o == 0x200 || o == 0x201) { this.logIe(o, v); }
        if (o >= 0x20 && o < 0x40 && QDBG == 1 && this.affL < 150 && (GIO[0] & 7) == 1) {
            this.affL = this.affL + 1;
            Console.print("[frame "); Console.print(LAYN[6]); Console.print("] IO write BG affine reg "); Console.print(o);
            Console.print(" = "); Console.println(v);
        }
        if (o == 0x04) {
            let old: int = GIO[4];
            GIO[4] = ((old & 7) | (v & 0xF8)) as u8;
        } else if (o == 0x06 || o == 0x07) {
            // VCOUNT is read-only
        } else if (o == 0x130 || o == 0x131) {
            // KEYINPUT is read-only
        } else if (o == 0x202) {
            this.iff = this.iff & (~v);
        } else if (o == 0x203) {
            this.iff = this.iff & (~(v << 8));
        } else if (o == 0x102 || o == 0x106 || o == 0x10A || o == 0x10E) {
            // TMxCNT_H: enabling a stopped timer loads the counter from the reload value
            let old: int = GIO[o];
            GIO[o] = v as u8;
            if ((old & 0x80) == 0 && (v & 0x80) != 0) {
                let t: int = (o - 0x102) >> 2;
                TCNT[t] = this.ioHalf(0x100 + t * 4);
                TSUB[t] = 0;
            }
        } else if (o >= 0xA0 && o < 0xA8) {
            this.fifoPush((o - 0xA0) >> 2, v);
        } else if (o == 0x83) {
            // SOUNDCNT_H high byte: bits 3 and 7 reset FIFO A / B
            GIO[o] = (v & 0x77) as u8;
            if ((v & 0x08) != 0) { this.fifoReset(0); }
            if ((v & 0x80) != 0) { this.fifoReset(1); }
        } else if (o >= 0x60 && o <= 0x7F) {
            this.psgWrite(o, v);
        } else if (o == 0x84) {
            // SOUNDCNT_X: bit 7 master enable, low bits are read-only channel flags
            GIO[o] = ((v & 0x80) | (GIO[o] & 0x0F)) as u8;
            if ((v & 0x80) == 0) {
                for (let ch: int = 0; ch < 4; ch = ch + 1) { PON[ch] = 0; }
            }
        } else if (o >= 0x90 && o < 0xA0) {
            // wave RAM: the CPU sees the bank that is not playing
            GIO[o] = v as u8;
            let selw: int = (GIO[0x70] >> 6) & 1;
            WAVE[(1 - selw) * 16 + (o - 0x90)] = v as u8;
        } else if ((o >= 0x28 && o < 0x30) || (o >= 0x38 && o < 0x40)) {
            // BG2 / BG3 reference points: reload the internal copy on the next line
            GIO[o] = v as u8;
            if (o < 0x30) { RDIRTY[0] = 1; } else { RDIRTY[1] = 1; }
        } else if (o == 0x301) {
            this.halted = true;
        } else if (o == 0xBB || o == 0xC7 || o == 0xD3 || o == 0xDF) {
            // high byte of DMAxCNT_H: a 0 -> 1 change of the enable bit latches the addresses
            let old: int = GIO[o];
            GIO[o] = v as u8;
            if ((old & 0x80) == 0 && (v & 0x80) != 0) { this.dmaStart((o - 0xBB) / 12); }
        } else {
            GIO[o] = v as u8;
        }
    }

    put8(a: i64, v: int) => void {
        let reg: int = ((a >> 24) & 15) as int;
        let o: int = (a & 16777215) as int;
        if (reg == 2) {
            GEWRAM[o & 262143] = v as u8;
            if ((o & 262140) == 163532 || (o & 262140) == 163536 || (o & 262140) == 163540) { this.w7(R[15], (o & 262143) as i64, v as i64, R[14], R[13], 8); }
        } else if (reg == 3) {
            GIWRAM[o & 32767] = v as u8;
            if ((o & 32767) >= 32640 && (o & 32767) < 32672) { this.stkWatch(o & 32767, v); }
            if ((o & 32767) < 1024) { IWWP[(o & 1023) >> 2] = R[15]; IWWF[(o & 1023) >> 2] = LAYN[6]; }
        } else if (reg == 4) {
            this.wrIO8(o, v);
        } else if (reg == 5) {
            let p: int = o & 1022;
            GPAL[p] = v as u8;
            GPAL[p + 1] = v as u8;
        } else if (reg == 6) {
            let vo: int = this.vramOff(o);
            let lim: int = 65536;
            if ((GIO[0] & 7) >= 3) { lim = 81920; }
            if (vo < lim) {
                let ve: int = vo & 131070;
                GVRAM[ve] = v as u8;
                GVRAM[ve + 1] = v as u8;
            }
        } else if (reg == 14 || reg == 15) {
            this.flashWrite(o & 65535, v & 255);
        }
    }

    put16(a: i64, v: int) => void {
        let aa: i64 = a & 4294967294;
        let reg: int = ((aa >> 24) & 15) as int;
        let o: int = (aa & 16777215) as int;
        let lo: int = v & 255;
        let hi: int = (v >> 8) & 255;
        if (reg == 2) {
            GEWRAM[o & 262143] = lo as u8;
            GEWRAM[(o & 262143) + 1] = hi as u8;
            if ((o & 262140) == 163532 || (o & 262140) == 163536 || (o & 262140) == 163540) { this.w7(R[15], (o & 262143) as i64, v as i64, R[14], R[13], 16); }
        } else if (reg == 3) {
            GIWRAM[o & 32767] = lo as u8;
            GIWRAM[(o & 32767) + 1] = hi as u8;
            if ((o & 32767) >= 32640 && (o & 32767) < 32672) { this.stkWatch(o & 32767, v); }
            if ((o & 32767) < 1024) { IWWP[(o & 1023) >> 2] = R[15]; IWWF[(o & 1023) >> 2] = LAYN[6]; }
        } else if (reg == 4) {
            this.wrIO8(o, lo);
            this.wrIO8(o + 1, hi);
        } else if (reg == 5) {
            GPAL[o & 1022] = lo as u8;
            GPAL[(o & 1022) + 1] = hi as u8;
        } else if (reg == 6) {
            let vo: int = this.vramOff(o) & 131070;
            let lim: int = 65536;
            if ((GIO[0] & 7) >= 3) { lim = 81920; }
            GVRAM[vo] = lo as u8;
            GVRAM[vo + 1] = hi as u8;
        } else if (reg == 7) {
            GOAM[o & 1022] = lo as u8;
            GOAM[(o & 1022) + 1] = hi as u8;
        } else if (reg == 13) {
            if (this.eepZone(aa)) { this.eepWrite(v & 1); }
        } else if (reg == 14 || reg == 15) {
            this.flashWrite(o & 65535, lo);
        }
    }

    // ---------------------------------------------------------------- Direct Sound
    fifoReset(f: int) => void {
        FHEAD[f] = 0;
        FLEN[f] = 0;
        FCUR[f] = 0;
    }

    fifoPush(f: int, v: int) => void {
        if (FLEN[f] < 32) {
            FIFO[f * 32 + ((FHEAD[f] + FLEN[f]) & 31)] = v as u8;
            FLEN[f] = FLEN[f] + 1;
        }
    }

    // Timer t (0 or 1) overflowed: each FIFO clocked by it takes one sample and asks for more when half empty.
    fifoTick(t: int) => void {
        let hi: int = GIO[0x83];
        for (let f: int = 0; f < 2; f = f + 1) {
            if (((hi >> (2 + f * 4)) & 1) == t) {
                if (FLEN[f] > 0) {
                    let s: int = FIFO[f * 32 + FHEAD[f]];
                    if (s >= 128) { s = s - 256; }
                    FCUR[f] = s;
                    FHEAD[f] = (FHEAD[f] + 1) & 31;
                    FLEN[f] = FLEN[f] - 1;
                }
                if (FLEN[f] <= 16) { this.soundDma(f); }
            }
        }
    }

    // DMA 1 / 2 in "special" timing: four words from memory into the FIFO.
    soundDma(f: int) => void {
        let target: i64 = 0x040000A0;
        if (f == 1) { target = 0x040000A4; }
        for (let ch: int = 1; ch <= 2; ch = ch + 1) {
            let base: int = 0xB0 + ch * 12;
            let ctl: int = this.ioHalf(base + 10);
            if ((ctl & 0x8000) != 0 && ((ctl >> 12) & 3) == 3 && DDST[ch] == target) {
                let smode: int = (ctl >> 7) & 3;
                let step: i64 = 4;
                if (smode == 1) { step = 0 - 4; }
                if (smode == 2) { step = 0; }
                let sa: i64 = DSRC[ch];
                for (let i: int = 0; i < 4; i = i + 1) {
                    let w: i64 = this.get32(sa);
                    for (let b: int = 0; b < 4; b = b + 1) {
                        this.fifoPush(f, ((w >> (b * 8)) & 255) as int);
                    }
                    sa = (sa + step) & 268435455;
                }
                DSRC[ch] = sa;
                if ((ctl & 0x4000) != 0) { this.iff = this.iff | (256 << ch); }
            }
        }
    }

    // Resample the current FIFO outputs to 44.1 kHz.
    audioAdvance(c: int) => void {
        this.audAcc = this.audAcc + c * 44100;
        while (this.audAcc >= 16777216) {
            this.audAcc = this.audAcc - 16777216;
            let left: int = 0;
            let right: int = 0;
            let master: int = GIO[0x84];
            if ((master & 0x80) != 0) {
                let lo: int = GIO[0x82];
                let hi: int = GIO[0x83];
                for (let f: int = 0; f < 2; f = f + 1) {
                    let vol: int = 64;
                    if (((lo >> (2 + f)) & 1) != 0) { vol = 128; }
                    let s: int = FCUR[f] * vol;
                    if (((hi >> (f * 4)) & 1) != 0) { right = right + s; }
                    if (((hi >> (1 + f * 4)) & 1) != 0) { left = left + s; }
                }
                this.psgStep();
                left = left + this.psgL;
                right = right + this.psgR;
            }
            if (left > 32767) { left = 32767; }
            if (left < -32768) { left = -32768; }
            if (right > 32767) { right = 32767; }
            if (right < -32768) { right = -32768; }
            if (this.audN < 8192) {
                GAUD[this.audN * 2] = left as i16;
                GAUD[this.audN * 2 + 1] = right as i16;
                this.audN = this.audN + 1;
            }
        }
    }


    // ---------------------------------------------------------------- PSG (channels 1-4)
    psgReset() => void {
        for (let i: int = 0; i < 4; i = i + 1) { PON[i] = 0; PVOL[i] = 0; PENVT[i] = 0; PLEN[i] = 0; PPH[i] = 0; }
        for (let i: int = 0; i < 32; i = i + 1) { WAVE[i] = 0 as u8; }
        DUTYP[0] = 0x01; DUTYP[1] = 0x81; DUTYP[2] = 0x87; DUTYP[3] = 0x7E;
        this.lfsr = 0x7FFF;
        this.sFreq = 0;
        this.sT = 0;
        this.sEn = false;
        this.fsAcc = 0;
        this.fsPos = 0;
        this.hpLi = 0; this.hpLo = 0; this.hpRi = 0; this.hpRo = 0;
        this.psgL = 0; this.psgR = 0;
    }

    // Byte write to 0x60-0x7F (sound channel registers).
    psgWrite(o: int, v: int) => void {
        let keep: int = v;
        if (o == 0x65 || o == 0x6D || o == 0x75 || o == 0x7D) { keep = v & 0x7F; }     // trigger bit reads as 0
        GIO[o] = keep as u8;
        if (o == 0x62) { PLEN[0] = 64 - (v & 63); }
        if (o == 0x68) { PLEN[1] = 64 - (v & 63); }
        if (o == 0x72) { PLEN[2] = 256 - v; }
        if (o == 0x78) { PLEN[3] = 64 - (v & 63); }
        // envelope registers: all-zero volume and direction switches the channel's DAC off
        if (o == 0x63 && (v & 0xF8) == 0) { PON[0] = 0; }
        if (o == 0x69 && (v & 0xF8) == 0) { PON[1] = 0; }
        if (o == 0x79 && (v & 0xF8) == 0) { PON[3] = 0; }
        if (o == 0x70 && (v & 0x80) == 0) { PON[2] = 0; }
        if ((v & 0x80) != 0) {
            if (o == 0x65) { this.trigger(0); }
            if (o == 0x6D) { this.trigger(1); }
            if (o == 0x75) { this.trigger(2); }
            if (o == 0x7D) { this.trigger(3); }
        }
    }

    trigger(ch: int) => void {
        if (ch == 2) {
            if ((GIO[0x70] & 0x80) != 0) { PON[2] = 1; }
            if (PLEN[2] == 0) { PLEN[2] = 256; }
            PPH[2] = 0;
            return;
        }
        let er: int = 0x63;
        if (ch == 1) { er = 0x69; }
        if (ch == 3) { er = 0x79; }
        let e: int = GIO[er];
        PVOL[ch] = (e >> 4) & 15;
        let pace: int = e & 7;
        if (pace == 0) { pace = 8; }
        PENVT[ch] = pace;
        if (PLEN[ch] == 0) { PLEN[ch] = 64; }
        PON[ch] = 1;
        if ((e & 0xF8) == 0) { PON[ch] = 0; }
        PPH[ch] = 0;
        if (ch == 3) { this.lfsr = 0x7FFF; }
        if (ch == 0) {
            let f0: int = GIO[0x64];
            let f1: int = GIO[0x65];
            this.sFreq = f0 | ((f1 & 7) << 8);
            let tm: int = (GIO[0x60] >> 4) & 7;
            this.sT = tm;
            if (tm == 0) { this.sT = 8; }
            this.sEn = tm != 0 || (GIO[0x60] & 7) != 0;
        }
    }

    // One step of the 512 Hz frame sequencer: length (256 Hz), sweep (128 Hz), envelope (64 Hz).
    fsRun() => void {
        let s: int = this.fsPos;
        this.fsPos = (s + 1) & 7;
        if ((s & 1) == 0) {
            for (let ch: int = 0; ch < 4; ch = ch + 1) {
                let lr: int = 0x65 + ch * 8;
                if (((GIO[lr] >> 6) & 1) != 0 && PLEN[ch] > 0) {
                    PLEN[ch] = PLEN[ch] - 1;
                    if (PLEN[ch] == 0) { PON[ch] = 0; }
                }
            }
        }
        if ((s == 2 || s == 6) && PON[0] != 0 && this.sEn) {
            this.sT = this.sT - 1;
            if (this.sT <= 0) {
                let sw: int = GIO[0x60];
                let per: int = (sw >> 4) & 7;
                this.sT = per;
                if (per == 0) { this.sT = 8; }
                if (per != 0) {
                    let delta: int = this.sFreq >> (sw & 7);
                    let nfq: int = this.sFreq + delta;
                    if ((sw & 8) != 0) { nfq = this.sFreq - delta; }
                    if (nfq > 2047) {
                        PON[0] = 0;
                    } else if ((sw & 7) != 0 && nfq >= 0) {
                        this.sFreq = nfq;
                        GIO[0x64] = (nfq & 255) as u8;
                        GIO[0x65] = ((GIO[0x65] & 0xF8) | (nfq >> 8)) as u8;
                    }
                }
            }
        }
        if (s == 7) {
            for (let ch: int = 0; ch < 4; ch = ch + 1) {
                if (ch != 2 && PON[ch] != 0) {
                    let er: int = 0x63;
                    if (ch == 1) { er = 0x69; }
                    if (ch == 3) { er = 0x79; }
                    let e: int = GIO[er];
                    let pace: int = e & 7;
                    if (pace != 0) {
                        PENVT[ch] = PENVT[ch] - 1;
                        if (PENVT[ch] <= 0) {
                            PENVT[ch] = pace;
                            if ((e & 8) != 0) {
                                if (PVOL[ch] < 15) { PVOL[ch] = PVOL[ch] + 1; }
                            } else {
                                if (PVOL[ch] > 0) { PVOL[ch] = PVOL[ch] - 1; }
                            }
                        }
                    }
                }
            }
        }
        GIO[0x84] = ((GIO[0x84] & 0xF0) | PON[0] | (PON[1] << 1) | (PON[2] << 2) | (PON[3] << 3)) as u8;
    }

    // Advance channel ch by one output sample and return its level 0-15.
    psgCh(ch: int) => int {
        if (ch == 0 || ch == 1) {
            let fq: int = 0;
            let dr: int = 0;
            if (ch == 0) {
                fq = this.sFreq;
                dr = (GIO[0x62] >> 6) & 3;
            } else {
                let f0: int = GIO[0x6C];
                let f1: int = GIO[0x6D];
                fq = f0 | ((f1 & 7) << 8);
                dr = (GIO[0x68] >> 6) & 3;
            }
            let ph: int = (PPH[ch] + PK1 / (2048 - fq)) & 524287;
            PPH[ch] = ph;
            if (((DUTYP[dr] >> (ph >> 16)) & 1) != 0) { return PVOL[ch]; }
            return 0;
        }
        if (ch == 2) {
            let f0: int = GIO[0x74];
            let f1: int = GIO[0x75];
            let fq: int = f0 | ((f1 & 7) << 8);
            let selb: int = (GIO[0x70] >> 6) & 1;
            let ph: int = (PPH[2] + PK3 / (2048 - fq)) & 4194303;
            PPH[2] = ph;
            let p: int = ph >> 16;
            let q: int = p & 31;
            let bank: int = selb;
            if ((GIO[0x70] & 0x20) != 0) { bank = (selb + (p >> 5)) & 1; }
            let byv: int = WAVE[bank * 16 + (q >> 1)];
            let nib: int = byv & 15;
            if ((q & 1) == 0) { nib = byv >> 4; }
            let vc: int = (GIO[0x73] >> 5) & 3;
            if ((GIO[0x73] & 0x80) != 0) { return (nib * 3) >> 2; }
            if (vc == 0) { return 0; }
            if (vc == 1) { return nib; }
            if (vc == 2) { return nib >> 1; }
            return nib >> 2;
        }
        let nr: int = GIO[0x7C];
        let sh: int = (nr >> 4) & 15;
        let rr: int = nr & 7;
        let dv: int = 1 << sh;
        if (rr != 0) { dv = rr * (2 << sh); }
        let ph: int = PPH[3] + PK4 / dv;
        while (ph >= 65536) {
            ph = ph - 65536;
            let x: int = (this.lfsr ^ (this.lfsr >> 1)) & 1;
            this.lfsr = (this.lfsr >> 1) | (x << 14);
            if ((nr & 8) != 0) { this.lfsr = (this.lfsr & 0x7FBF) | (x << 6); }
        }
        PPH[3] = ph;
        if ((this.lfsr & 1) == 0) { return PVOL[3]; }
        return 0;
    }

    // One output sample of the four channels into psgL / psgR (after master volume, ratio and a DC blocker).
    psgStep() => void {
        this.fsAcc = this.fsAcc + 512;
        while (this.fsAcc >= 44100) {
            this.fsAcc = this.fsAcc - 44100;
            this.fsRun();
        }
        let en: int = GIO[0x81];
        let lv: int = (GIO[0x80] >> 4) & 7;
        let rv: int = GIO[0x80] & 7;
        let l: int = 0;
        let r: int = 0;
        for (let ch: int = 0; ch < 4; ch = ch + 1) {
            let v: int = 0;
            if (PON[ch] != 0) { v = this.psgCh(ch); }
            if (v != 0) {
                if (((en >> ch) & 1) != 0) { r = r + v; }
                if (((en >> (4 + ch)) & 1) != 0) { l = l + v; }
            }
        }
        let ratio: int = GIO[0x82] & 3;
        let rn: int = 1;
        if (ratio == 1) { rn = 2; }
        if (ratio >= 2) { rn = 4; }
        let ml: int = (l * (lv + 1) * 32 * rn) >> 2;
        let mr: int = (r * (rv + 1) * 32 * rn) >> 2;
        let ol: int = ml - this.hpLi + ((this.hpLo * 4091) / 4096);
        let orr: int = mr - this.hpRi + ((this.hpRo * 4091) / 4096);
        this.hpLi = ml;
        this.hpLo = ol;
        this.hpRi = mr;
        this.hpRo = orr;
        this.psgL = ol;
        this.psgR = orr;
    }

    audioCount() => int { return this.audN; }
    audioPtr() => i16* { return GAUD; }
    audioClear() => void { this.audN = 0; }

    // ---------------------------------------------------------------- timers
    timersAdvance(c: int) => void {
        let over: int = 0;          // overflows of the previous timer, for count-up mode
        for (let t: int = 0; t < 4; t = t + 1) {
            let ctl: int = GIO[0x102 + t * 4];
            let ticks: int = 0;
            if ((ctl & 0x80) != 0) {
                if (t > 0 && (ctl & 4) != 0) {
                    ticks = over;
                } else {
                    let shift: int = 0;
                    let ps: int = ctl & 3;
                    if (ps == 1) { shift = 6; }
                    if (ps == 2) { shift = 8; }
                    if (ps == 3) { shift = 10; }
                    let total: int = TSUB[t] + c;
                    ticks = total >> shift;
                    TSUB[t] = total - (ticks << shift);
                }
            }
            over = 0;
            if (ticks > 0) {
                let n: int = TCNT[t] + ticks;
                while (n >= 65536) {
                    n = n - 65536 + this.ioHalf(0x100 + t * 4);
                    over = over + 1;
                }
                TCNT[t] = n;
                if (t < 2) {
                    for (let k: int = 0; k < over; k = k + 1) { this.fifoTick(t); }
                }
                if (over > 0 && (ctl & 0x40) != 0) { this.iff = this.iff | (8 << t); }
            }
        }
    }

    // ---------------------------------------------------------------- DMA
    ioHalf(o: int) => int {
        let lo: int = GIO[o];
        let hi: int = GIO[o + 1];
        return lo | (hi << 8);
    }

    // 28-bit bus address from a pair of I/O registers
    ioAddr(o: int) => i64 {
        let lo: i64 = this.ioHalf(o) as i64;
        let hi: i64 = this.ioHalf(o + 2) as i64;
        return (lo | (hi << 16)) & 268435455;
    }

    dmaStart(ch: int) => void {
        let base: int = 0xB0 + ch * 12;
        DSRC[ch] = this.ioAddr(base);
        DDST[ch] = this.ioAddr(base + 4);
        let ctl: int = this.ioHalf(base + 10);
        if (((ctl >> 12) & 3) == 0) { this.dmaRun(ch); }
    }

    // Start every enabled channel waiting for this timing: 1 VBlank, 2 HBlank.
    dmaTrigger(timing: int) => void {
        for (let ch: int = 0; ch < 4; ch = ch + 1) {
            let ctl: int = this.ioHalf(0xBA + ch * 12);
            if ((ctl & 0x8000) != 0 && ((ctl >> 12) & 3) == timing) { this.dmaRun(ch); }
        }
    }

    dmaRun(ch: int) => void {
        let base: int = 0xB0 + ch * 12;
        let ctl: int = this.ioHalf(base + 10);
        let count: int = this.ioHalf(base + 8);
        if (ch != 3) { count = count & 0x3FFF; }
        if (count == 0) {
            count = 0x4000;
            if (ch == 3) { count = 0x10000; }
        }
        let wide: bool = (ctl & 0x400) != 0;
        let size: i64 = 2;
        if (wide) { size = 4; }
        let dmode: int = (ctl >> 5) & 3;
        let smode: int = (ctl >> 7) & 3;
        let dstep: i64 = size;
        if (dmode == 1) { dstep = 0 - size; }
        if (dmode == 2) { dstep = 0; }
        let sstep: i64 = size;
        if (smode == 1) { sstep = 0 - size; }
        if (smode == 2) { sstep = 0; }
        let sa: i64 = DSRC[ch];
        let da: i64 = DDST[ch];
        this.logIw(4, sa, da, count * (size as int));
        if ((da & 16777215) == 256 && ((da >> 24) & 15) == 3 && count * (size as int) == 1492) { this.ovlSwi = this.swiCnt; }
        if (ch == 3 && this.saveType == 2) {
            if (((da >> 24) & 15) == 13 && this.eepZone(da)) {
                this.eepN = 0;                    // a write transfer always starts a new request
                if (count == 9 || count == 73) { this.eepBits = 6; }
                if (count == 17 || count == 81) { this.eepBits = 14; }
            }
            if (((sa >> 24) & 15) == 13 && this.eepZone(sa) && this.eepBits == 0) { this.eepBits = 14; }
        }
        if (QDBG == 1 && this.dmaL < 120 && (GIO[0] & 7) == 1 && ((da >> 24) & 15) == 6 && (da & 16777215) >= 65536) {
            this.dmaL = this.dmaL + 1;
            Console.print("[frame "); Console.print(LAYN[6]); Console.print("] DMA"); Console.print(ch);
            Console.print(" to OBJ VRAM off "); Console.print(da & 16777215);
            Console.print("  bytes "); Console.print(count * (size as int));
            Console.print("  src region "); Console.print((sa >> 24) & 15); Console.print(" off "); Console.println(sa & 16777215);
        }
        for (let i: int = 0; i < count; i = i + 1) {
            if (wide) {
                let w: i64 = this.get32(sa);
                let al: i64 = da & 4294967292;
                this.put16(al, (w & 65535) as int);
                this.put16(al + 2, ((w >> 16) & 65535) as int);
            } else {
                this.put16(da, this.get16(sa));
            }
            sa = (sa + sstep) & 268435455;
            da = (da + dstep) & 268435455;
        }
        DSRC[ch] = sa;
        DDST[ch] = da;
        if ((ctl & 0x4000) != 0) { this.iff = this.iff | (256 << ch); }
        if ((ctl & 0x200) != 0 && ((ctl >> 12) & 3) != 0) {
            // repeat: stay enabled; destination mode 3 reloads the destination
            if (dmode == 3) { DDST[ch] = this.ioAddr(base + 4); }
        } else {
            GIO[base + 11] = ((ctl >> 8) & 0x7F) as u8;
        }
    }

    // ---------------------------------------------------------------- memory (with timing)
    rd8(a: i64) => int {
        this.cyc = this.cyc + W16[((a >> 24) & 15) as int];
        return this.get8(a);
    }

    rd16(a: i64) => int {
        this.lastRd = a;
        this.cyc = this.cyc + W16[((a >> 24) & 15) as int];
        return this.get16(a);
    }

    rd32(a: i64) => i64 {
        this.lastRd = a;
        this.cyc = this.cyc + W32[((a >> 24) & 15) as int];
        return this.get32(a);
    }

    wr8(a: i64, v: int) => void {
        this.cyc = this.cyc + W16[((a >> 24) & 15) as int];
        this.put8(a, v & 255);
    }

    wr16(a: i64, v: int) => void {
        this.cyc = this.cyc + W16[((a >> 24) & 15) as int];
        this.put16(a, v & 65535);
    }

    wr32(a: i64, v: i64) => void {
        this.cyc = this.cyc + W32[((a >> 24) & 15) as int];
        let aa: i64 = a & 4294967292;
        this.put16(aa, (v & 65535) as int);
        this.put16(aa + 2, ((v >> 16) & 65535) as int);
    }

    ldr32(a: i64) => i64 {
        let v: i64 = this.rd32(a);
        return ror32(v, ((a & 3) * 8) as int);
    }

    ldrh(a: i64) => i64 {
        let v: i64 = this.rd16(a) as i64;
        if ((a & 1) != 0) { v = ror32(v, 8); }
        return v;
    }

    ldrsb(a: i64) => i64 {
        let b: int = this.rd8(a);
        let v: i64 = b as i64;
        if (b >= 128) { v = (v - 256) & M32; }
        return v;
    }

    ldrsh(a: i64) => i64 {
        let v: i64 = 0;
        if ((a & 1) != 0) {
            v = this.ldrsb(a);
        } else {
            let h: int = this.rd16(a);
            v = h as i64;
            if (h >= 32768) { v = (v - 65536) & M32; }
        }
        return v;
    }

    // ---------------------------------------------------------------- registers and PSR
    isThumb() => bool { return (this.ctl & 0x20) != 0; }

    rdOp(n: int) => i64 {
        let v: i64 = R[n];
        if (n == 15) {
            if ((this.ctl & 0x20) != 0) { v = (v + 2) & M32; } else { v = (v + 4) & M32; }
        }
        return v;
    }

    setReg(n: int, v: i64) => void {
        if (n == 15) {
            if ((this.ctl & 0x20) != 0) { R[15] = v & 4294967294; } else { R[15] = v & 4294967292; }
        } else {
            R[n] = v & M32;
        }
    }

    getCpsr() => i64 {
        let v: i64 = ((this.flN as i64) << 31) | ((this.flZ as i64) << 30) | ((this.flC as i64) << 29) | ((this.flV as i64) << 28);
        return v | (this.ctl as i64);
    }

    setFlags(v: i64) => void {
        this.flN = ((v >> 31) & 1) as int;
        this.flZ = ((v >> 30) & 1) as int;
        this.flC = ((v >> 29) & 1) as int;
        this.flV = ((v >> 28) & 1) as int;
    }

    switchMode(nm: int) => void {
        let om: int = this.ctl & 0x1F;
        let ob: int = bankOf(om);
        let nb: int = bankOf(nm);
        if (ob != nb) {
            BR13[ob] = R[13];
            BR14[ob] = R[14];
            if (ob == 1) {
                for (let i: int = 0; i < 5; i = i + 1) { FIQHI[i] = R[8 + i]; R[8 + i] = USRHI[i]; }
            }
            if (nb == 1) {
                for (let i: int = 0; i < 5; i = i + 1) { USRHI[i] = R[8 + i]; R[8 + i] = FIQHI[i]; }
            }
            R[13] = BR13[nb];
            R[14] = BR14[nb];
        }
        this.ctl = (this.ctl & 0xE0) | (nm & 0x1F);
    }

    // CPSR = SPSR of the current mode (return from exception)
    restoreSpsr() => void {
        let b: int = bankOf(this.ctl & 0x1F);
        if (b != 0) {
            let s: i64 = BSPSR[b];
            this.setFlags(s);
            this.switchMode((s & 31) as int);
            this.ctl = (s & 255) as int;
        }
    }

    // MSR: fm = field mask (bit 3 flags, bit 0 control), val = value to write
    msr(useSpsr: bool, fm: int, val: i64) => void {
        if (useSpsr) {
            let b: int = bankOf(this.ctl & 0x1F);
            if (b != 0) {
                let s: i64 = BSPSR[b];
                if ((fm & 8) != 0) { s = (s & 268435455) | (val & 4026531840); }
                if ((fm & 1) != 0) { s = (s & 4294967040) | (val & 255); }
                BSPSR[b] = s;
            }
        } else {
            if ((fm & 8) != 0) { this.setFlags(val); }
            if ((fm & 1) != 0 && (this.ctl & 0x1F) != 0x10) {
                let nm: int = (val & 31) as int;
                if (nm != (this.ctl & 0x1F)) { this.switchMode(nm); }
                this.ctl = (this.ctl & 0x1F) | ((val & 0xC0) as int) | (this.ctl & 0x20);
            }
        }
    }

    cond(c: int) => bool {
        let r: bool = true;
        switch (c) {
            case 0: r = this.flZ == 1; break;
            case 1: r = this.flZ == 0; break;
            case 2: r = this.flC == 1; break;
            case 3: r = this.flC == 0; break;
            case 4: r = this.flN == 1; break;
            case 5: r = this.flN == 0; break;
            case 6: r = this.flV == 1; break;
            case 7: r = this.flV == 0; break;
            case 8: r = (this.flC == 1 && this.flZ == 0); break;
            case 9: r = (this.flC == 0 || this.flZ == 1); break;
            case 10: r = this.flN == this.flV; break;
            case 11: r = this.flN != this.flV; break;
            case 12: r = (this.flZ == 0 && this.flN == this.flV); break;
            case 13: r = (this.flZ == 1 || this.flN != this.flV); break;
            case 14: r = true; break;
            default: r = false; break;
        }
        return r;
    }

    // ---------------------------------------------------------------- ALU helpers
    // a + b + c as 32-bit; leaves carry and overflow in ac / av.
    addc(a: i64, b: i64, c: int) => i64 {
        let sum: i64 = a + b + (c as i64);
        let res: i64 = sum & M32;
        this.ac = 0;
        if (sum > M32) { this.ac = 1; }
        this.av = ((((a ^ res) & (b ^ res)) >> 31) & 1) as int;
        return res;
    }

    setNZ(v: i64) => void {
        this.flN = ((v >> 31) & 1) as int;
        this.flZ = 0;
        if (v == 0) { this.flZ = 1; }
    }

    // amt >= 1 is the real shift amount here. Result in the return value, carry out in shc.
    shiftCore(st: int, v: i64, amt: int) => i64 {
        let r: i64 = 0;
        if (st == 0) {
            if (amt < 32) {
                r = (v << amt) & M32;
                this.shc = ((v >> (32 - amt)) & 1) as int;
            } else if (amt == 32) {
                r = 0;
                this.shc = (v & 1) as int;
            } else {
                r = 0;
                this.shc = 0;
            }
        } else if (st == 1) {
            if (amt < 32) {
                r = v >> amt;
                this.shc = ((v >> (amt - 1)) & 1) as int;
            } else if (amt == 32) {
                r = 0;
                this.shc = ((v >> 31) & 1) as int;
            } else {
                r = 0;
                this.shc = 0;
            }
        } else if (st == 2) {
            let neg: bool = ((v >> 31) & 1) != 0;
            if (amt < 32) {
                r = (s32(v) >> amt) & M32;
                this.shc = ((v >> (amt - 1)) & 1) as int;
            } else {
                if (neg) { r = M32; } else { r = 0; }
                this.shc = ((v >> 31) & 1) as int;
            }
        } else {
            let k: int = amt & 31;
            if (k == 0) {
                r = v;
                this.shc = ((v >> 31) & 1) as int;
            } else {
                r = ror32(v, k);
                this.shc = ((r >> 31) & 1) as int;
            }
        }
        return r;
    }

    // Immediate-encoded shifts (amount 0 has special meanings).
    shiftImm(st: int, v: i64, amt: int) => i64 {
        let r: i64 = v;
        this.shc = this.flC;
        if (amt == 0) {
            if (st == 0) {
                r = v;
            } else if (st == 1 || st == 2) {
                r = this.shiftCore(st, v, 32);
            } else {
                r = ((v >> 1) | ((this.flC as i64) << 31)) & M32;
                this.shc = (v & 1) as int;
            }
        } else {
            r = this.shiftCore(st, v, amt);
        }
        return r;
    }

    // Register-specified shifts (amount 0 leaves value and carry alone).
    shiftReg(st: int, v: i64, amt: int) => i64 {
        let r: i64 = v;
        this.shc = this.flC;
        if (amt != 0) { r = this.shiftCore(st, v, amt); }
        return r;
    }

    // ---------------------------------------------------------------- ARM
    execArm(op: i64) => void {
        let cc: int = ((op >> 28) & 15) as int;
        if (!this.cond(cc)) { return; }
        let top: int = ((op >> 25) & 7) as int;
        if (top == 0) {
            if ((op & 0xF0) == 0x90) {
                if ((op & 0x0FC00000) == 0) {
                    this.mulArm(op);
                } else if ((op & 0x0F800000) == 0x00800000) {
                    this.mullArm(op);
                } else if ((op & 0x0FB00000) == 0x01000000) {
                    this.swpArm(op);
                } else {
                    this.undef(op);
                }
            } else if ((op & 0x90) == 0x90) {
                this.hwArm(op);
            } else if ((op & 0x0FFFFFF0) == 0x012FFF10) {
                let v: i64 = this.rdOp((op & 15) as int);
                if ((v & 1) != 0) {
                    this.ctl = this.ctl | 0x20;
                    R[15] = v & 4294967294;
                } else {
                    R[15] = v & 4294967292;
                }
            } else {
                let opc: int = ((op >> 21) & 15) as int;
                let s: int = ((op >> 20) & 1) as int;
                if (opc >= 8 && opc <= 11 && s == 0) {
                    this.psrArm(op);
                } else {
                    this.dataProc(op);
                }
            }
        } else if (top == 1) {
            let opc: int = ((op >> 21) & 15) as int;
            let s: int = ((op >> 20) & 1) as int;
            if (opc >= 8 && opc <= 11 && s == 0) {
                this.psrArm(op);
            } else {
                this.dataProc(op);
            }
        } else if (top == 2) {
            this.ldst(op);
        } else if (top == 3) {
            if ((op & 16) != 0) { this.undef(op); } else { this.ldst(op); }
        } else if (top == 4) {
            this.ldm(op);
        } else if (top == 5) {
            let off: i64 = op & 16777215;
            if (off >= 8388608) { off = off - 16777216; }
            if (((op >> 24) & 1) != 0) { R[14] = R[15] & M32; }
            R[15] = (R[15] + 4 + (off << 2)) & 4294967292;
            this.cyc = this.cyc + 3;
        } else if (top == 7) {
            if (((op >> 24) & 1) != 0) { this.swi(((op >> 16) & 255) as int); } else { this.undef(op); }
        } else {
            this.undef(op);
        }
    }

    undef(op: i64) => void {
        if (this.badOps == 0) {
            this.firstPc = R[15];
            this.firstOp = op;
            this.firstCtl = this.ctl;
            this.firstSwi = this.lastSwiAny;
            this.firstHead = this.smpN & 15;
            for (let i: int = 0; i < 16; i = i + 1) { BADR[i] = R[i]; }
        }
        this.badOps = this.badOps + 1;
        this.lastBad = op;
    }

    dataProc(op: i64) => void {
        let opc: int = ((op >> 21) & 15) as int;
        let s: int = ((op >> 20) & 1) as int;
        let rn: int = ((op >> 16) & 15) as int;
        let rd: int = ((op >> 12) & 15) as int;
        let b: i64 = 0;
        let regShift: bool = false;
        this.shc = this.flC;
        if (((op >> 25) & 1) != 0) {
            let rot: int = ((((op >> 8) & 15)) * 2) as int;
            b = ror32(op & 255, rot);
            if (rot != 0) { this.shc = ((b >> 31) & 1) as int; }
        } else {
            let rm: int = (op & 15) as int;
            let st: int = ((op >> 5) & 3) as int;
            let v: i64 = this.rdOp(rm);
            if (((op >> 4) & 1) != 0) {
                regShift = true;
                let rs: int = ((op >> 8) & 15) as int;
                let amt: int = (this.rdOp(rs) & 255) as int;
                if (rm == 15) { v = (v + 4) & M32; }
                b = this.shiftReg(st, v, amt);
                this.cyc = this.cyc + 1;
            } else {
                b = this.shiftImm(st, v, ((op >> 7) & 31) as int);
            }
        }
        let a: i64 = this.rdOp(rn);
        if (regShift && rn == 15) { a = (a + 4) & M32; }
        let r: i64 = 0;
        let write: bool = true;
        let logical: bool = false;
        switch (opc) {
            case 0: r = a & b; logical = true; break;
            case 1: r = a ^ b; logical = true; break;
            case 2: r = this.addc(a, (~b) & M32, 1); break;
            case 3: r = this.addc(b, (~a) & M32, 1); break;
            case 4: r = this.addc(a, b, 0); break;
            case 5: r = this.addc(a, b, this.flC); break;
            case 6: r = this.addc(a, (~b) & M32, this.flC); break;
            case 7: r = this.addc(b, (~a) & M32, this.flC); break;
            case 8: r = a & b; logical = true; write = false; break;
            case 9: r = a ^ b; logical = true; write = false; break;
            case 10: r = this.addc(a, (~b) & M32, 1); write = false; break;
            case 11: r = this.addc(a, b, 0); write = false; break;
            case 12: r = a | b; logical = true; break;
            case 13: r = b; logical = true; break;
            case 14: r = a & ((~b) & M32); logical = true; break;
            default: r = (~b) & M32; logical = true; break;
        }
        r = r & M32;
        if (s != 0 && !(rd == 15 && write)) {
            this.setNZ(r);
            if (logical) {
                this.flC = this.shc;
            } else {
                this.flC = this.ac;
                this.flV = this.av;
            }
        }
        if (write) {
            if (rd == 15) {
                if (s != 0) {
                    this.restoreSpsr();
                    this.setReg(15, r);
                } else {
                    R[15] = r & 4294967292;
                }
                this.cyc = this.cyc + 3;
            } else {
                R[rd] = r;
            }
        }
    }

    psrArm(op: i64) => void {
        let useSpsr: bool = ((op >> 22) & 1) != 0;
        if ((op & 0x0FBF0FFF) == 0x010F0000) {
            let rd: int = ((op >> 12) & 15) as int;
            let v: i64 = 0;
            if (useSpsr) {
                let b: int = bankOf(this.ctl & 0x1F);
                if (b != 0) { v = BSPSR[b]; } else { v = this.getCpsr(); }
            } else {
                v = this.getCpsr();
            }
            R[rd] = v & M32;
        } else if ((op & 0x0FB0F000) == 0x0120F000 || (op & 0x0FB0F000) == 0x0320F000) {
            let fm: int = ((op >> 16) & 15) as int;
            let v: i64 = 0;
            if (((op >> 25) & 1) != 0) {
                v = ror32(op & 255, ((((op >> 8) & 15)) * 2) as int);
            } else {
                v = this.rdOp((op & 15) as int);
            }
            this.msr(useSpsr, fm, v);
        } else {
            this.undef(op);
        }
    }

    mulArm(op: i64) => void {
        let rd: int = ((op >> 16) & 15) as int;
        let rn: int = ((op >> 12) & 15) as int;
        let rs: int = ((op >> 8) & 15) as int;
        let rm: int = (op & 15) as int;
        let r: i64 = mul32(R[rm], R[rs]);
        if (((op >> 21) & 1) != 0) { r = (r + R[rn]) & M32; }
        R[rd] = r;
        if (((op >> 20) & 1) != 0) { this.setNZ(r); }
        this.cyc = this.cyc + 3;
    }

    mullArm(op: i64) => void {
        let rdh: int = ((op >> 16) & 15) as int;
        let rdl: int = ((op >> 12) & 15) as int;
        let rs: int = ((op >> 8) & 15) as int;
        let rm: int = (op & 15) as int;
        let signed: bool = ((op >> 22) & 1) != 0;
        let acc: bool = ((op >> 21) & 1) != 0;
        let a: i64 = R[rm];
        let b: i64 = R[rs];
        let lo: i64 = umul64(a, b);
        let hi: i64 = MULHI;
        if (signed) {
            if (a >= B31) { hi = (hi - b) & M32; }
            if (b >= B31) { hi = (hi - a) & M32; }
        }
        if (acc) {
            let nl: i64 = lo + R[rdl];
            hi = (hi + R[rdh] + (nl >> 32)) & M32;
            lo = nl & M32;
        }
        R[rdl] = lo;
        R[rdh] = hi;
        if (((op >> 20) & 1) != 0) {
            this.flN = ((hi >> 31) & 1) as int;
            this.flZ = 0;
            if (lo == 0 && hi == 0) { this.flZ = 1; }
        }
        this.cyc = this.cyc + 4;
    }

    swpArm(op: i64) => void {
        let rn: int = ((op >> 16) & 15) as int;
        let rd: int = ((op >> 12) & 15) as int;
        let rm: int = (op & 15) as int;
        let addr: i64 = R[rn];
        let src: i64 = R[rm];
        if (((op >> 22) & 1) != 0) {
            let t: int = this.rd8(addr);
            this.wr8(addr, (src & 255) as int);
            R[rd] = t as i64;
        } else {
            let t: i64 = this.ldr32(addr);
            this.wr32(addr, src);
            R[rd] = t;
        }
    }

    ldst(op: i64) => void {
        let pre: int = ((op >> 24) & 1) as int;
        let up: int = ((op >> 23) & 1) as int;
        let byt: int = ((op >> 22) & 1) as int;
        let wb: int = ((op >> 21) & 1) as int;
        let ld: int = ((op >> 20) & 1) as int;
        let rn: int = ((op >> 16) & 15) as int;
        let rd: int = ((op >> 12) & 15) as int;
        let off: i64 = 0;
        if (((op >> 25) & 1) != 0) {
            off = this.shiftImm(((op >> 5) & 3) as int, this.rdOp((op & 15) as int), ((op >> 7) & 31) as int);
        } else {
            off = op & 4095;
        }
        let base: i64 = this.rdOp(rn);
        let nb: i64 = 0;
        if (up != 0) { nb = (base + off) & M32; } else { nb = (base - off) & M32; }
        let addr: i64 = base;
        if (pre != 0) { addr = nb; }
        if (ld != 0) {
            let v: i64 = 0;
            if (byt != 0) { v = this.rd8(addr) as i64; } else { v = this.ldr32(addr); }
            if (pre == 0 || wb != 0) { R[rn] = nb; }
            this.setReg(rd, v);
            this.cyc = this.cyc + 1;
        } else {
            let sv: i64 = this.rdOp(rd);
            if (rd == 15) { sv = (sv + 4) & M32; }
            if (byt != 0) { this.wr8(addr, (sv & 255) as int); } else { this.wr32(addr, sv); }
            if (pre == 0 || wb != 0) { R[rn] = nb; }
        }
    }

    hwArm(op: i64) => void {
        let pre: int = ((op >> 24) & 1) as int;
        let up: int = ((op >> 23) & 1) as int;
        let imm: int = ((op >> 22) & 1) as int;
        let wb: int = ((op >> 21) & 1) as int;
        let ld: int = ((op >> 20) & 1) as int;
        let rn: int = ((op >> 16) & 15) as int;
        let rd: int = ((op >> 12) & 15) as int;
        let sh: int = ((op >> 5) & 3) as int;
        let off: i64 = 0;
        if (imm != 0) { off = ((op >> 4) & 0xF0) | (op & 15); } else { off = this.rdOp((op & 15) as int); }
        let base: i64 = this.rdOp(rn);
        let nb: i64 = 0;
        if (up != 0) { nb = (base + off) & M32; } else { nb = (base - off) & M32; }
        let addr: i64 = base;
        if (pre != 0) { addr = nb; }
        if (ld != 0) {
            let v: i64 = 0;
            if (sh == 1) { v = this.ldrh(addr); }
            else if (sh == 2) { v = this.ldrsb(addr); }
            else { v = this.ldrsh(addr); }
            if (pre == 0 || wb != 0) { R[rn] = nb; }
            this.setReg(rd, v);
            this.cyc = this.cyc + 1;
        } else {
            let sv: i64 = this.rdOp(rd);
            if (rd == 15) { sv = (sv + 4) & M32; }
            this.wr16(addr, (sv & 65535) as int);
            if (pre == 0 || wb != 0) { R[rn] = nb; }
        }
    }

    ldm(op: i64) => void {
        let pre: int = ((op >> 24) & 1) as int;
        let up: int = ((op >> 23) & 1) as int;
        let sbit: int = ((op >> 22) & 1) as int;
        let wb: int = ((op >> 21) & 1) as int;
        let ld: int = ((op >> 20) & 1) as int;
        let rn: int = ((op >> 16) & 15) as int;
        let rl: int = (op & 65535) as int;
        let base: i64 = R[rn];
        let n: int = 0;
        for (let i: int = 0; i < 16; i = i + 1) { if ((rl & (1 << i)) != 0) { n = n + 1; } }
        let empty: bool = false;
        if (rl == 0) { rl = 32768; n = 16; empty = true; }
        let start: i64 = base;
        let wbv: i64 = base;
        if (up != 0) {
            wbv = (base + (n * 4)) & M32;
            if (pre != 0) { start = (base + 4) & M32; }
        } else {
            wbv = (base - (n * 4)) & M32;
            start = wbv;
            if (pre == 0) { start = (start + 4) & M32; }
        }
        let userBank: bool = false;
        let om: int = this.ctl & 0x1F;
        if (sbit != 0 && !(ld != 0 && (rl & 32768) != 0)) { userBank = true; }
        if (userBank) { this.switchMode(0x10); }
        let addr: i64 = start;
        if (ld != 0) {
            let pcv: i64 = 0;
            let loadedPc: bool = false;
            for (let i: int = 0; i < 16; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    let v: i64 = this.rd32(addr);
                    if (i == 15) { pcv = v; loadedPc = true; } else { R[i] = v; }
                    addr = (addr + 4) & M32;
                }
            }
            if (userBank) { this.switchMode(om); }
            if (wb != 0 && (rl & (1 << rn)) == 0) { R[rn] = wbv; }
            if (empty) { if (wb != 0) { R[rn] = wbv; } }
            if (loadedPc) {
                if (sbit != 0) {
                    this.restoreSpsr();
                    this.setReg(15, pcv);
                } else {
                    R[15] = pcv & 4294967292;
                }
            }
            this.cyc = this.cyc + 2;
        } else {
            let first: bool = true;
            for (let i: int = 0; i < 16; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    let v: i64 = R[i];
                    if (i == 15) { v = (R[15] + 8) & M32; }
                    if (i == rn && !first && !userBank) { v = wbv; }
                    this.wr32(addr, v);
                    addr = (addr + 4) & M32;
                    first = false;
                }
            }
            if (userBank) { this.switchMode(om); }
            if (wb != 0) { R[rn] = wbv; }
            this.cyc = this.cyc + 1;
        }
    }

    // ---------------------------------------------------------------- THUMB
    execThumb(op: int) => void {
        let hi5: int = op >> 11;
        if (hi5 < 3) {
            let rd: int = op & 7;
            let rs: int = (op >> 3) & 7;
            let r: i64 = this.shiftImm(hi5, R[rs], (op >> 6) & 31);
            R[rd] = r;
            this.setNZ(r);
            this.flC = this.shc;
        } else if (hi5 == 3) {
            let rd: int = op & 7;
            let rs: int = (op >> 3) & 7;
            let rn: int = (op >> 6) & 7;
            let b: i64 = rn as i64;
            if (((op >> 10) & 1) == 0) { b = R[rn]; }
            let r: i64 = 0;
            if (((op >> 9) & 1) != 0) { r = this.addc(R[rs], (~b) & M32, 1); } else { r = this.addc(R[rs], b, 0); }
            R[rd] = r;
            this.setNZ(r);
            this.flC = this.ac;
            this.flV = this.av;
        } else if (hi5 <= 7) {
            let rd: int = (op >> 8) & 7;
            let imm: i64 = (op & 255) as i64;
            let sub: int = hi5 - 4;
            let r: i64 = 0;
            if (sub == 0) {
                r = imm;
                R[rd] = r;
                this.setNZ(r);
            } else if (sub == 1) {
                r = this.addc(R[rd], (~imm) & M32, 1);
                this.setNZ(r);
                this.flC = this.ac;
                this.flV = this.av;
            } else if (sub == 2) {
                r = this.addc(R[rd], imm, 0);
                R[rd] = r;
                this.setNZ(r);
                this.flC = this.ac;
                this.flV = this.av;
            } else {
                r = this.addc(R[rd], (~imm) & M32, 1);
                R[rd] = r;
                this.setNZ(r);
                this.flC = this.ac;
                this.flV = this.av;
            }
        } else if (hi5 == 8) {
            if ((op >> 10) == 0x10) {
                this.thumbAlu(op);
            } else {
                this.thumbHi(op);
            }
        } else if (hi5 == 9) {
            let rd: int = (op >> 8) & 7;
            let addr: i64 = (((R[15] + 2) & 4294967292) + ((op & 255) * 4)) & M32;
            R[rd] = this.rd32(addr);
            this.cyc = this.cyc + 1;
        } else if (hi5 == 10 || hi5 == 11) {
            this.thumbRegOff(op);
        } else if (hi5 >= 12 && hi5 <= 15) {
            let rd: int = op & 7;
            let rb: int = (op >> 3) & 7;
            let off: int = (op >> 6) & 31;
            let kind: int = hi5 - 12;
            if (kind == 0) {
                this.wr32((R[rb] + (off * 4)) & M32, R[rd]);
            } else if (kind == 1) {
                R[rd] = this.ldr32((R[rb] + (off * 4)) & M32);
                this.cyc = this.cyc + 1;
            } else if (kind == 2) {
                this.wr8((R[rb] + off) & M32, (R[rd] & 255) as int);
            } else {
                R[rd] = this.rd8((R[rb] + off) & M32) as i64;
                this.cyc = this.cyc + 1;
            }
        } else if (hi5 == 16) {
            let rd: int = op & 7;
            let rb: int = (op >> 3) & 7;
            this.wr16((R[rb] + (((op >> 6) & 31) * 2)) & M32, (R[rd] & 65535) as int);
        } else if (hi5 == 17) {
            let rd: int = op & 7;
            let rb: int = (op >> 3) & 7;
            R[rd] = this.ldrh((R[rb] + (((op >> 6) & 31) * 2)) & M32);
            this.cyc = this.cyc + 1;
        } else if (hi5 == 18) {
            let rd: int = (op >> 8) & 7;
            this.wr32((R[13] + ((op & 255) * 4)) & M32, R[rd]);
        } else if (hi5 == 19) {
            let rd: int = (op >> 8) & 7;
            R[rd] = this.ldr32((R[13] + ((op & 255) * 4)) & M32);
            this.cyc = this.cyc + 1;
        } else if (hi5 == 20) {
            let rd: int = (op >> 8) & 7;
            R[rd] = (((R[15] + 2) & 4294967292) + ((op & 255) * 4)) & M32;
        } else if (hi5 == 21) {
            let rd: int = (op >> 8) & 7;
            R[rd] = (R[13] + ((op & 255) * 4)) & M32;
        } else if (hi5 == 22 || hi5 == 23) {
            this.thumbMisc(op);
        } else if (hi5 == 24 || hi5 == 25) {
            this.thumbBlock(op);
        } else if (hi5 == 26 || hi5 == 27) {
            let c: int = (op >> 8) & 15;
            if (c == 15) {
                this.swi(op & 255);
            } else if (c == 14) {
                this.undef(op as i64);
            } else if (this.cond(c)) {
                let off: int = op & 255;
                if (off >= 128) { off = off - 256; }
                R[15] = (R[15] + 2 + (off * 2)) & M32;
                this.cyc = this.cyc + 3;
            }
        } else if (hi5 == 28) {
            let off: int = op & 2047;
            if (off >= 1024) { off = off - 2048; }
            R[15] = (R[15] + 2 + (off * 2)) & M32;
            this.cyc = this.cyc + 3;
        } else if (hi5 == 30) {
            let off: int = op & 2047;
            if (off >= 1024) { off = off - 2048; }
            R[14] = (R[15] + 2 + ((off as i64) << 12)) & M32;
        } else if (hi5 == 31) {
            let off: i64 = (op & 2047) as i64;
            let t: i64 = (R[14] + (off << 1)) & M32;
            R[14] = R[15] | 1;
            R[15] = t & 4294967294;
            this.cyc = this.cyc + 3;
        } else {
            this.undef(op as i64);
        }
    }

    thumbAlu(op: int) => void {
        let rd: int = op & 7;
        let rs: int = (op >> 3) & 7;
        let a: i64 = R[rd];
        let b: i64 = R[rs];
        let code: int = (op >> 6) & 15;
        let r: i64 = 0;
        let write: bool = true;
        let arith: bool = false;
        let shift: bool = false;
        switch (code) {
            case 0: r = a & b; break;
            case 1: r = a ^ b; break;
            case 2: r = this.shiftReg(0, a, (b & 255) as int); shift = true; break;
            case 3: r = this.shiftReg(1, a, (b & 255) as int); shift = true; break;
            case 4: r = this.shiftReg(2, a, (b & 255) as int); shift = true; break;
            case 5: r = this.addc(a, b, this.flC); arith = true; break;
            case 6: r = this.addc(a, (~b) & M32, this.flC); arith = true; break;
            case 7: r = this.shiftReg(3, a, (b & 255) as int); shift = true; break;
            case 8: r = a & b; write = false; break;
            case 9: r = this.addc(0, (~b) & M32, 1); arith = true; break;
            case 10: r = this.addc(a, (~b) & M32, 1); arith = true; write = false; break;
            case 11: r = this.addc(a, b, 0); arith = true; write = false; break;
            case 12: r = a | b; break;
            case 13: r = mul32(a, b); this.cyc = this.cyc + 3; break;
            case 14: r = a & ((~b) & M32); break;
            default: r = (~b) & M32; break;
        }
        r = r & M32;
        this.setNZ(r);
        if (arith) {
            this.flC = this.ac;
            this.flV = this.av;
        }
        if (shift) {
            this.flC = this.shc;
            this.cyc = this.cyc + 1;
        }
        if (write) { R[rd] = r; }
    }

    thumbHi(op: int) => void {
        let rd: int = (op & 7) | ((op >> 4) & 8);
        let rs: int = (op >> 3) & 15;
        let code: int = (op >> 8) & 3;
        let b: i64 = this.rdOp(rs);
        if (code == 0) {
            let r: i64 = (this.rdOp(rd) + b) & M32;
            if (rd == 15) { R[15] = r & 4294967294; this.cyc = this.cyc + 3; } else { R[rd] = r; }
        } else if (code == 1) {
            let r: i64 = this.addc(this.rdOp(rd), (~b) & M32, 1);
            this.setNZ(r);
            this.flC = this.ac;
            this.flV = this.av;
        } else if (code == 2) {
            if (rd == 15) { R[15] = b & 4294967294; this.cyc = this.cyc + 3; } else { R[rd] = b; }
        } else {
            if ((b & 1) != 0) {
                R[15] = b & 4294967294;
            } else {
                this.ctl = this.ctl & (~0x20);
                R[15] = b & 4294967292;
            }
            this.cyc = this.cyc + 3;
        }
    }

    thumbRegOff(op: int) => void {
        let rd: int = op & 7;
        let rb: int = (op >> 3) & 7;
        let ro: int = (op >> 6) & 7;
        let kind: int = (op >> 9) & 7;
        let addr: i64 = (R[rb] + R[ro]) & M32;
        if (kind == 0) {
            this.wr32(addr, R[rd]);
        } else if (kind == 1) {
            this.wr16(addr, (R[rd] & 65535) as int);
        } else if (kind == 2) {
            this.wr8(addr, (R[rd] & 255) as int);
        } else if (kind == 3) {
            R[rd] = this.ldrsb(addr);
            this.cyc = this.cyc + 1;
        } else if (kind == 4) {
            R[rd] = this.ldr32(addr);
            this.cyc = this.cyc + 1;
        } else if (kind == 5) {
            R[rd] = this.ldrh(addr);
            this.cyc = this.cyc + 1;
        } else if (kind == 6) {
            R[rd] = this.rd8(addr) as i64;
            this.cyc = this.cyc + 1;
        } else {
            R[rd] = this.ldrsh(addr);
            this.cyc = this.cyc + 1;
        }
    }

    thumbMisc(op: int) => void {
        let top: int = op >> 8;
        if (top == 0xB0) {
            let imm: i64 = ((op & 127) * 4) as i64;
            if ((op & 128) != 0) { R[13] = (R[13] - imm) & M32; } else { R[13] = (R[13] + imm) & M32; }
        } else if (top == 0xB4 || top == 0xB5) {
            let rl: int = op & 255;
            let n: int = 0;
            for (let i: int = 0; i < 8; i = i + 1) { if ((rl & (1 << i)) != 0) { n = n + 1; } }
            if (top == 0xB5) { n = n + 1; }
            let sp: i64 = (R[13] - (n * 4)) & M32;
            let addr: i64 = sp;
            for (let i: int = 0; i < 8; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    this.wr32(addr, R[i]);
                    addr = (addr + 4) & M32;
                }
            }
            if (top == 0xB5) { this.wr32(addr, R[14]); }
            R[13] = sp;
        } else if (top == 0xBC || top == 0xBD) {
            let rl: int = op & 255;
            let addr: i64 = R[13];
            for (let i: int = 0; i < 8; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    R[i] = this.rd32(addr);
                    addr = (addr + 4) & M32;
                }
            }
            if (top == 0xBD) {
                let v: i64 = this.rd32(addr);
                addr = (addr + 4) & M32;
                R[15] = v & 4294967294;
                this.cyc = this.cyc + 3;
            }
            R[13] = addr;
            this.cyc = this.cyc + 1;
        } else {
            this.undef(op as i64);
        }
    }

    thumbBlock(op: int) => void {
        let rb: int = (op >> 8) & 7;
        let rl: int = op & 255;
        let ld: bool = ((op >> 11) & 1) != 0;
        let addr: i64 = R[rb];
        let n: int = 0;
        for (let i: int = 0; i < 8; i = i + 1) { if ((rl & (1 << i)) != 0) { n = n + 1; } }
        if (rl == 0) {
            if (ld) {
                R[15] = this.rd32(addr) & 4294967294;
            } else {
                this.wr32(addr, (R[15] + 4) & M32);
            }
            R[rb] = (addr + 64) & M32;
        } else if (ld) {
            for (let i: int = 0; i < 8; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    R[i] = this.rd32(addr);
                    addr = (addr + 4) & M32;
                }
            }
            if ((rl & (1 << rb)) == 0) { R[rb] = addr; }
            this.cyc = this.cyc + 1;
        } else {
            let first: bool = true;
            let nbase: i64 = (addr + (n * 4)) & M32;
            for (let i: int = 0; i < 8; i = i + 1) {
                if ((rl & (1 << i)) != 0) {
                    let v: i64 = R[i];
                    if (i == rb && !first) { v = nbase; }
                    this.wr32(addr, v);
                    addr = (addr + 4) & M32;
                    first = false;
                }
            }
            R[rb] = nbase;
        }
    }

    // ---------------------------------------------------------------- BIOS (high level)
    // ---------------------------------------------------------------- BIOS: affine matrices
    // sine of an angle index (0..255 = one full turn) as 1.14 fixed point, like the BIOS table
    sin14(idx: int) => int {
        let k: int = idx & 255;
        if (k >= 128) { k = k - 256; }
        let x: double = (k as double) * 0.02454369260617026;
        let x2: double = x * x;
        let t: double = x;
        let s: double = x;
        for (let n: int = 1; n <= 7; n = n + 1) {
            t = (0.0 - t) * x2 / (((2 * n) * (2 * n + 1)) as double);
            s = s + t;
        }
        let v: double = s * 16384.0;
        if (v >= 0.0) { v = v + 0.5; } else { v = v - 0.5; }
        return v as int;
    }

    // arithmetic shift right by 14 (floor)
    sar14(x: int) => int {
        if (x >= 0) { return x >> 14; }
        return 0 - (((0 - x) + 16383) >> 14);
    }

    s16at(a: i64) => int {
        let v: int = this.get16(a);
        if (v >= 32768) { v = v - 65536; }
        return v;
    }

    // SWI 0x0F ObjAffineSet: R0 = source (sx s16, sy s16, angle u16, pad), R1 = destination,
    // R2 = count, R3 = byte distance between the four output halfwords (8 for OAM, 2 for plain memory)
    objAffineSet() => void {
        let src: i64 = R[0];
        let dst: i64 = R[1];
        let cnt: int = (R[2] & 65535) as int;
        let off: int = (R[3] & 65535) as int;
        for (let i: int = 0; i < cnt; i = i + 1) {
            let sx: int = this.s16at(src);
            let sy: int = this.s16at(src + 2);
            let th: int = (this.get16(src + 4) >> 8) & 255;
            src = src + 8;
            let sn: int = this.sin14(th);
            let cs: int = this.sin14(th + 64);
            this.put16(dst, this.sar14(sx * cs) & 65535);
            this.put16(dst + off, this.sar14(0 - sx * sn) & 65535);
            this.put16(dst + off * 2, this.sar14(sy * sn) & 65535);
            this.put16(dst + off * 3, this.sar14(sy * cs) & 65535);
            dst = dst + off * 4;
        }
    }

    // SWI 0x0E BgAffineSet: source 20 bytes (origin x/y s32 8.8, display x/y s16, scale x/y s16, angle u16),
    // destination 16 bytes (pa pb pc pd s16, start x/y s32)
    bgAffineSet() => void {
        let src: i64 = R[0];
        let dst: i64 = R[1];
        let cnt: int = (R[2] & 65535) as int;
        for (let i: int = 0; i < cnt; i = i + 1) {
            let ox: int = this.get32(src) as int;
            let oy: int = this.get32(src + 4) as int;
            let dx: int = this.s16at(src + 8);
            let dy: int = this.s16at(src + 10);
            let sx: int = this.s16at(src + 12);
            let sy: int = this.s16at(src + 14);
            let th: int = (this.get16(src + 16) >> 8) & 255;
            src = src + 20;
            if (QDBG == 1 && this.affL < 150) {
                this.affL = this.affL + 1;
                Console.print("[frame "); Console.print(LAYN[6]); Console.print("] BgAffineSet ox "); Console.print(ox);
                Console.print(" oy "); Console.print(oy); Console.print(" dx "); Console.print(dx); Console.print(" dy "); Console.print(dy);
                Console.print(" sx "); Console.print(sx); Console.print(" sy "); Console.print(sy); Console.print(" th "); Console.print(th);
                Console.print(" dst "); Console.println(dst & 16777215);
            }
            let sn: int = this.sin14(th);
            let cs: int = this.sin14(th + 64);
            let pa: int = this.sar14(sx * cs);
            let pb: int = this.sar14(0 - sx * sn);
            let pc: int = this.sar14(sy * sn);
            let pd: int = this.sar14(sy * cs);
            let rx: int = ox - (pa * dx + pb * dy);
            let ry: int = oy - (pc * dx + pd * dy);
            this.put16(dst, pa & 65535);
            this.put16(dst + 2, pb & 65535);
            this.put16(dst + 4, pc & 65535);
            this.put16(dst + 6, pd & 65535);
            this.put16(dst + 8, rx & 65535);
            this.put16(dst + 10, (rx >> 16) & 65535);
            this.put16(dst + 12, ry & 65535);
            this.put16(dst + 14, (ry >> 16) & 65535);
            dst = dst + 16;
        }
    }

    swi(n: int) => void {
        this.cyc = this.cyc + 20;
        this.lastSwiAny = n;
        this.swiCnt = this.swiCnt + 1;
        SWIH[n & 255] = SWIH[n & 255] + 1;
        if ((n == 0x0B || n == 0x0C) && R[1] >= 50331904 && R[1] < 50331968) {
            this.clobN = this.clobN + 1; this.clobSwi = this.swiCnt;
            this.clobR0 = R[0]; this.clobR1 = R[1]; this.clobR2 = R[2]; this.clobLr = R[14]; this.clobSp = R[13];
        }
        if (QDBG == 1 && (n == 0x0B || n == 0x0C) && R[1] == 50331904 && this.clobN == 1) {
            Console.print("FIRST CLOBBER: swiCnt "); Console.print(this.swiCnt); Console.print(" lr "); Console.print(R[14]); Console.print(" struct 0x02027EC0 words (EC0..EFC):");
            for (let q: int = 0; q < 16; q = q + 1) { Console.print(" "); Console.print(this.get32(33717952 + q * 4)); }
            Console.println("");
        }
        if (n >= 0x0B && n <= 0x15 && ((R[1] >> 24) & 15) == 3) { this.ev(5, n as i64, R[0], R[1], R[2], R[14], R[13]); }
        if (n == 0x01) {
            this.biosRamReset((R[0] & 255) as int);
        } else if (n == 0x02 || n == 0x03) {
            this.halted = true;
        } else if (n == 0x04) {
            this.intrWait((R[0] & 1) as int, (R[1] & 16383) as int);
        } else if (n == 0x05) {
            this.intrWait(1, 1);
        } else if (n == 0x06) {
            this.biosDiv(R[0], R[1]);
        } else if (n == 0x07) {
            this.biosDiv(R[1], R[0]);
        } else if (n == 0x08) {
            let x: i64 = R[0];
            let r: i64 = 0;
            for (let bit: int = 15; bit >= 0; bit = bit - 1) {
                let cand: i64 = r | ((1 as i64) << bit);
                if (cand * cand <= x) { r = cand; }
            }
            R[0] = r;
        } else if (n == 0x0B) {
            this.cpuSet(false);
        } else if (n == 0x0C) {
            this.cpuSet(true);
        } else if (n == 0x0D) {
            R[0] = 3131961471;
        } else if (n == 0x0E) {
            this.bgAffineSet();
        } else if (n == 0x0F) {
            this.objAffineSet();
        } else if (n == 0x11) {
            this.lzDecode(R[0], R[1], false);
        } else if (n == 0x12) {
            this.lzDecode(R[0], R[1], true);
        } else if (n == 0x14) {
            this.rlDecode(R[0], R[1], false);
        } else if (n == 0x15) {
            this.rlDecode(R[0], R[1], true);
        } else {
            this.swiMiss = this.swiMiss + 1;
            this.lastSwi = n;
        }
    }

    // BG2/BG3 affine matrices start as identity (PA = PD = 0x100), like after the real BIOS boot / RegisterRamReset
    affIdentity() => void {
        GIO[0x20] = 0 as u8; GIO[0x21] = 1 as u8; GIO[0x26] = 0 as u8; GIO[0x27] = 1 as u8;
        GIO[0x30] = 0 as u8; GIO[0x31] = 1 as u8; GIO[0x36] = 0 as u8; GIO[0x37] = 1 as u8;
    }

    biosRamReset(flags: int) => void {
        if ((flags & 0x80) != 0) { this.affIdentity(); }
        if ((flags & 1) != 0) { for (let i: int = 0; i < 262144; i = i + 1) { GEWRAM[i] = 0 as u8; } }
        if ((flags & 2) != 0) {
            for (let i: int = 0; i < 32256; i = i + 1) { GIWRAM[i] = 0 as u8; }
            for (let i: int = 0; i < 256; i = i + 1) { IWWP[i] = 1; IWWF[i] = LAYN[6]; }
            this.ev(4, R[15], 0, 0, 0, 0, 0);
        }
        if ((flags & 4) != 0) { for (let i: int = 0; i < 1024; i = i + 1) { GPAL[i] = 0 as u8; } }
        if ((flags & 8) != 0) { for (let i: int = 0; i < 98304; i = i + 1) { GVRAM[i] = 0 as u8; } }
        if ((flags & 16) != 0) { for (let i: int = 0; i < 1024; i = i + 1) { GOAM[i] = 0 as u8; } }
    }

    intrWait(discard: int, flags: int) => void {
        GIO[0x208] = 1 as u8;
        // the real BIOS also enables the awaited interrupts in IE
        let ie0: int = GIO[0x200];
        let ie1: int = GIO[0x201];
        let ie: int = (ie0 | (ie1 << 8)) | (flags & 0x3FFF);
        GIO[0x200] = (ie & 255) as u8;
        GIO[0x201] = ((ie >> 8) & 255) as u8;
        this.logIe(1, ie);
        let lo: int = GIWRAM[0x7FF8];
        let hi: int = GIWRAM[0x7FF9];
        let cur: int = lo | (hi << 8);
        if (discard != 0) {
            cur = cur & (~flags);
            GIWRAM[0x7FF8] = (cur & 255) as u8;
            GIWRAM[0x7FF9] = ((cur >> 8) & 255) as u8;
        }
        this.waiting = true;
        this.waitFlags = flags;
    }

    // true (and the wait is over) once the IRQ handler has set one of the awaited flags
    waitDone() => bool {
        let lo: int = GIWRAM[0x7FF8];
        let hi: int = GIWRAM[0x7FF9];
        let cur: int = lo | (hi << 8);
        let done: bool = false;
        if ((cur & this.waitFlags) != 0) {
            cur = cur & (~this.waitFlags);
            GIWRAM[0x7FF8] = (cur & 255) as u8;
            GIWRAM[0x7FF9] = ((cur >> 8) & 255) as u8;
            this.waiting = false;
            done = true;
        }
        return done;
    }

    biosDiv(numr: i64, denr: i64) => void {
        let num: i64 = s32(numr);
        let den: i64 = s32(denr);
        if (den == 0) {
            if (num < 0) { R[0] = M32; } else { R[0] = 1; }
            R[1] = num & M32;
            R[3] = 1;
        } else {
            let q: i64 = num / den;
            let rem: i64 = num - (q * den);
            let aq: i64 = q;
            if (aq < 0) { aq = 0 - aq; }
            R[0] = q & M32;
            R[1] = rem & M32;
            R[3] = aq & M32;
        }
    }

    // debug: struct field writes: first 20 go to the event log (kind 7), the last 20 stay in a ring (W7)
    w7(pc: i64, off: i64, v: i64, lr: i64, sp: i64, bits: i64) => void {
        if (v == 0) { return; }
        if (QDBG == 1 && off == 163532 && this.w7P < 3) {
            this.w7P = this.w7P + 1;
            Console.print("PTR WRITE regs r0-r12 sp lr pc, swiCnt "); Console.print(this.swiCnt); Console.print(":");
            for (let q: int = 0; q < 16; q = q + 1) { Console.print(" "); Console.print(R[q]); }
            Console.println("");
        }
        let i: int = (this.w7N % 20) * 8;
        W7[i] = pc; W7[i + 1] = off; W7[i + 2] = v; W7[i + 3] = lr; W7[i + 4] = sp; W7[i + 5] = bits; W7[i + 6] = this.swiCnt as i64;
        this.w7N = this.w7N + 1;
        this.ev(7, pc, off, v, lr, sp, bits);
    }

    // debug: one compact event log, printed by the K dump
    ev(kind: int, a: i64, b: i64, c: i64, d: i64, e: i64, f: i64) => void {
        let cap: int = 30;
        if (kind == 2) { cap = 24; }
        if (kind == 3) { cap = 8; }
        if (kind == 4) { cap = 10; }
        if (kind == 6) { cap = 20; }
        if (kind == 5) { cap = 40; }
        if (kind == 7) { cap = 30; }
        if (kind == 1) { cap = 30; }
        let dup: bool = false;
        if (kind == 5) {
            if ((EV5L[0] == b && EV5L[1] == c) || (EV5L[4] == b && EV5L[5] == c)) { dup = true; }
            else { EV5L[4] = EV5L[0]; EV5L[5] = EV5L[1]; EV5L[0] = b; EV5L[1] = c; }
        }
        if (kind == 1) {
            if ((EV5L[8] == b && EV5L[9] == c && EV5L[10] == d) || (EV5L[12] == b && EV5L[13] == c && EV5L[14] == d)) { dup = true; }
            else { EV5L[12] = EV5L[8]; EV5L[13] = EV5L[9]; EV5L[14] = EV5L[10]; EV5L[8] = b; EV5L[9] = c; EV5L[10] = d; }
        }
        if (kind == 6) {
            if (EV5L[2] == a && EV5L[3] == b) { dup = true; } else { EV5L[2] = a; EV5L[3] = b; }
        }
        if (!dup && this.evN < 160 && EVC[kind] < cap) {
            EVC[kind] = EVC[kind] + 1;
            let q: int = this.evN * 8;
            EV[q] = kind as i64;
            EV[q + 1] = LAYN[6] as i64;
            EV[q + 2] = a; EV[q + 3] = b; EV[q + 4] = c; EV[q + 5] = d; EV[q + 6] = e; EV[q + 7] = f;
            this.evN = this.evN + 1;
        }
    }

    // debug: bulk copies that land in IWRAM (game code is often copied there)
    logIw(kind: int, src: i64, dst: i64, bytes: int) => void {
        if (((dst >> 24) & 15) == 3 && bytes >= 16) { this.ev(1, kind as i64, src, dst & 16777215, bytes as i64, 0, 0); }
    }

    dumpEvents() => void {
        Console.println("==== EVENT LOG (decimal; frame = emulated frame) ====");
        Console.println("kinds: 1 hle copy into IWRAM (a=1 CpuSet/Fast,3 LZ77,4 DMA; b=src c=dst offset d=bytes)");
        Console.println("       2 non-BIOS write into IRQ frame area (a=pc b=offset c=value d=irqDepth e=mode f=sp)");
        Console.println("       3 IRQ RETURN MISMATCH (a=lr at entry b=sp at entry c=lr at return d=sp at return e=mode f=interrupted pc)");
        Console.println("       4 RegisterRamReset cleared IWRAM (a=pc)");
        Console.println("       5 swi 0x0B..0x15 with dest in IWRAM (a=swi b=r0 c=r1 d=r2 e=lr f=sp)");
        Console.println("       6 jump from ROM into IWRAM code (a=from b=to c=lr d=r12 e=sp f=r2)");
        for (let i: int = 0; i < this.evN; i = i + 1) {
            let q: int = i * 8;
            Console.print("EV "); Console.print(EV[q]); Console.print(" f"); Console.print(EV[q + 1]);
            for (let k: int = 2; k < 8; k = k + 1) { Console.print(" "); Console.print(EV[q + k]); }
            Console.println("");
        }
        Console.print("swi histogram (number:count):");
        for (let n: int = 0; n < 256; n = n + 1) {
            if (SWIH[n] > 0) { Console.print(" "); Console.print(n); Console.print(":"); Console.print(SWIH[n]); }
        }
        Console.println("");
        Console.print("overlay 7 DMA'd to 0x03000100 when swiCnt was "); Console.print(this.ovlSwi);
        Console.print(" ; CpuSet into 0x03000100..0x0300013F: count "); Console.print(this.clobN); Console.print(" last at swiCnt "); Console.println(this.clobSwi);
        Console.print("  last clobbering CpuSet: r0 "); Console.print(this.clobR0); Console.print(" r1 "); Console.print(this.clobR1);
        Console.print(" r2 "); Console.print(this.clobR2); Console.print(" lr "); Console.print(this.clobLr); Console.print(" sp "); Console.println(this.clobSp);
        Console.print("struct writes total "); Console.print(this.w7N); Console.println("  (kind 7 above = first 20; last 20 below, oldest first: pc eoff value lr sp bits swiCnt)");
        let wn: int = this.w7N;
        let wf: int = 0;
        if (wn > 20) { wf = wn - 20; }
        for (let k: int = wf; k < wn; k = k + 1) {
            let q: int = (k % 20) * 8;
            Console.print("W7"); for (let m: int = 0; m < 7; m = m + 1) { Console.print(" "); Console.print(W7[q + m]); }
            Console.println("");
        }
        Console.println("ROM halfwords from 0x08033060 (64 hw):");
        for (let i: int = 0; i < 64; i = i + 1) { Console.print(this.get16(134426720 + i * 2)); Console.print(" "); }
        Console.println("");
        Console.println("ROM halfwords from 0x0800C380 (64 hw):");
        for (let i: int = 0; i < 64; i = i + 1) { Console.print(this.get16(134267776 + i * 2)); Console.print(" "); }
        Console.println("");
        Console.println("ROM halfwords from 0x08011D40 (32 hw):");
        for (let i: int = 0; i < 32; i = i + 1) { Console.print(this.get16(134290752 + i * 2)); Console.print(" "); }
        Console.println("");
        Console.println("ROM halfwords from 0x080323E0 (96 hw):");
        for (let i: int = 0; i < 96; i = i + 1) { Console.print(this.get16(134423520 + i * 2)); Console.print(" "); }
        Console.println("");
        Console.println("ROM halfwords from 0x08032D40 (48 hw):");
        for (let i: int = 0; i < 48; i = i + 1) { Console.print(this.get16(134425920 + i * 2)); Console.print(" "); }
        Console.println("");
        Console.println("==== END EVENT LOG ====");
    }

    // debug: find the 3 words at address a in the ROM and print the 8 words before the first match
    romFind(a: i64) => void {
        let w0: i64 = this.get32(a);
        let w1: i64 = this.get32(a + 4);
        let w2: i64 = this.get32(a + 8);
        let b0: int = (w0 & 255) as int;
        let hits: int = 0;
        let lim: int = this.romLen - 16;
        for (let i: int = 32; i < lim; i = i + 4) {
            if (hits < 3 && GROM[i] == b0) {
                let x0: i64 = mk32(GROM[i], GROM[i + 1], GROM[i + 2], GROM[i + 3]);
                let x1: i64 = mk32(GROM[i + 4], GROM[i + 5], GROM[i + 6], GROM[i + 7]);
                let x2: i64 = mk32(GROM[i + 8], GROM[i + 9], GROM[i + 10], GROM[i + 11]);
                if (x0 == w0 && x1 == w1 && x2 == w2) {
                    hits = hits + 1;
                    Console.print("    ROM match at rom offset "); Console.print(i); Console.print(", 8 words before it:");
                    for (let k: int = 8; k >= 1; k = k - 1) {
                        let y: i64 = mk32(GROM[i - k * 4], GROM[i - k * 4 + 1], GROM[i - k * 4 + 2], GROM[i - k * 4 + 3]);
                        Console.print(" "); Console.print(y);
                    }
                    Console.println("");
                    if (this.cmpDepth == 0) { this.cmpDepth = 1; this.romCmp(a, i); this.cmpDepth = 0; }
                }
            }
        }
        if (hits == 0) { Console.println("    no ROM match (the code was not copied verbatim, or was decompressed)"); }
    }

    // debug: log non-BIOS writes into the IRQ stack frame area 0x03007F80..0x03007F9F
    stkWatch(o: int, v: int) => void {
        let pc: i64 = R[15];
        if (pc >= 16384) { this.ev(2, pc, o as i64, v as i64, this.irqDepth as i64, (this.ctl & 31) as i64, R[13]); }
    }

    // debug: compare IWRAM around entry address a with the ROM around rom offset ri; prints runs: match / iwram zero / differ
    romCmp(a: i64, ri: int) => void {
        Console.println("    IWRAM vs ROM around entry (byte offset from entry, state):");
        let st: int = -1;
        let startK: int = 0 - 256;
        for (let k: int = 0 - 256; k <= 768; k = k + 4) {
            let st2: int = 2;
            if (ri + k < 0) {
                st2 = 3;
            } else {
                let iw: i64 = this.get32(a + k);
                let rm: i64 = mk32(GROM[ri + k], GROM[ri + k + 1], GROM[ri + k + 2], GROM[ri + k + 3]);
                if (iw == rm) { st2 = 0; } else { if (iw == 0) { st2 = 1; } }
            }
            if (st2 != st) {
                if (st >= 0) {
                    Console.print("      "); Console.print(startK); Console.print(" .. "); Console.print(k - 4);
                    Console.print("  state "); Console.println(st);
                }
                st = st2;
                startK = k;
            }
        }
        Console.print("      "); Console.print(startK); Console.print(" .. 768  state "); Console.println(st);
        Console.println("    last writer of IWRAM words 0x03000000.. (runs: first offset .. last offset, writer pc, frame; pc 1 = RegisterRamReset):");
        let rs: int = 0;
        for (let w: int = 1; w <= 256; w = w + 1) {
            let brk: bool = (w == 256);
            if (w < 256) { if (IWWP[w] != IWWP[rs] || IWWF[w] != IWWF[rs]) { brk = true; } }
            if (brk) {
                if (IWWP[rs] != 0 || w - rs < 256) {
                    Console.print("      "); Console.print(rs * 4); Console.print(" .. "); Console.print(w * 4 - 4);
                    Console.print("  pc "); Console.print(IWWP[rs]); Console.print("  frame "); Console.println(IWWF[rs]);
                }
                rs = w;
            }
        }
        Console.println("    where do the 3 words at entry+64 and entry+256 come from in the ROM?");
        this.romFind(a + 64);
        this.romFind(a + 256);
        Console.println("      (state 0 = IWRAM equals ROM, 1 = IWRAM is zero but ROM is not, 2 = differs, 3 = before rom start)");
    }

    cpuSet(fast: bool) => void {
        let src: i64 = R[0];
        let dst: i64 = R[1];
        let ctl: i64 = R[2];
        let count: int = (ctl & 2097151) as int;
        let fill: bool = ((ctl >> 24) & 1) != 0;
        let word: bool = ((ctl >> 26) & 1) != 0;
        if (fast) {
            word = true;
            count = (count + 7) & (~7);
        }
        let wsz2: int = 2;
        if (word) { wsz2 = 4; }
        this.logIw(1, src, dst, count * wsz2);
        if (QDBG == 1 && this.dmaL < 120 && (GIO[0] & 7) == 1 && ((dst >> 24) & 15) == 6 && (dst & 16777215) >= 65536) {
            this.dmaL = this.dmaL + 1;
            let wsz: int = 2;
            if (word) { wsz = 4; }
            Console.print("[frame "); Console.print(LAYN[6]); Console.print("] CpuSet to OBJ VRAM off "); Console.print(dst & 16777215);
            Console.print("  bytes "); Console.print(count * wsz);
            Console.print("  src region "); Console.print((src >> 24) & 15); Console.print(" off "); Console.println(src & 16777215);
        }
        if (word) {
            let fv: i64 = this.get32(src);
            for (let i: int = 0; i < count; i = i + 1) {
                let v: i64 = fv;
                if (!fill) { v = this.get32(src + (i * 4)); }
                this.put16(dst + (i * 4), (v & 65535) as int);
                this.put16(dst + (i * 4) + 2, ((v >> 16) & 65535) as int);
            }
        } else {
            let fv: int = this.get16(src);
            for (let i: int = 0; i < count; i = i + 1) {
                let v: int = fv;
                if (!fill) { v = this.get16(src + (i * 2)); }
                this.put16(dst + (i * 2), v);
            }
        }
        this.cyc = this.cyc + (count * 2);
    }

    // GTMP -> memory: bytes for WRAM targets, halfwords for VRAM targets
    copyOut(dst: i64, size: int, half: bool) => void {
        if (half) {
            let i: int = 0;
            while (i < size) {
                let lo: int = GTMP[i];
                let hi: int = GTMP[i + 1];
                this.put16(dst + i, lo | (hi << 8));
                i = i + 2;
            }
        } else {
            for (let i: int = 0; i < size; i = i + 1) {
                let b: int = GTMP[i];
                this.put8(dst + i, b);
            }
        }
        this.cyc = this.cyc + (size * 2);
    }

    lzDecode(src: i64, dst: i64, half: bool) => void {
        let hdr: i64 = this.get32(src);
        let size: int = (hdr >> 8) as int;
        if (size > 262140) { size = 262140; }
        if (QDBG == 1 && this.lzN < 150 && (GIO[0] & 7) == 1) {
            this.lzN = this.lzN + 1;
            Console.print("[frame "); Console.print(LAYN[6]); Console.print("] LZ77 src region "); Console.print((src >> 24) & 15);
            Console.print(" off "); Console.print(src & 16777215);
            Console.print("  dst region "); Console.print((dst >> 24) & 15);
            Console.print(" off "); Console.print(dst & 16777215);
            Console.print("  size "); Console.print(size);
            Console.print("  hdr "); Console.println(hdr & 255);
        }
        this.logIw(3, src, dst, size);
        let sp: i64 = src + 4;
        let n: int = 0;
        while (n < size) {
            let flags: int = this.get8(sp);
            sp = sp + 1;
            for (let k: int = 0; k < 8; k = k + 1) {
                if (n < size) {
                    if ((flags & (128 >> k)) != 0) {
                        let b0: int = this.get8(sp);
                        let b1: int = this.get8(sp + 1);
                        sp = sp + 2;
                        let len: int = (b0 >> 4) + 3;
                        let disp: int = (((b0 & 15) << 8) | b1) + 1;
                        for (let j: int = 0; j < len; j = j + 1) {
                            if (n < size) {
                                let v: int = 0;
                                if (n - disp >= 0) { v = GTMP[n - disp]; }
                                GTMP[n] = v as u8;
                                n = n + 1;
                            }
                        }
                    } else {
                        let v: int = this.get8(sp);
                        sp = sp + 1;
                        GTMP[n] = v as u8;
                        n = n + 1;
                    }
                }
            }
        }
        this.copyOut(dst, size, half);
    }

    rlDecode(src: i64, dst: i64, half: bool) => void {
        let hdr: i64 = this.get32(src);
        let size: int = (hdr >> 8) as int;
        if (size > 262140) { size = 262140; }
        let sp: i64 = src + 4;
        let n: int = 0;
        while (n < size) {
            let f: int = this.get8(sp);
            sp = sp + 1;
            if ((f & 128) != 0) {
                let len: int = (f & 127) + 3;
                let v: int = this.get8(sp);
                sp = sp + 1;
                for (let j: int = 0; j < len; j = j + 1) {
                    if (n < size) { GTMP[n] = v as u8; n = n + 1; }
                }
            } else {
                let len: int = (f & 127) + 1;
                for (let j: int = 0; j < len; j = j + 1) {
                    let v: int = this.get8(sp);
                    sp = sp + 1;
                    if (n < size) { GTMP[n] = v as u8; n = n + 1; }
                }
            }
        }
        this.copyOut(dst, size, half);
    }

    // ---------------------------------------------------------------- interrupts and the frame loop
    enterIrq() => void {
        let old: i64 = this.getCpsr();
        let lr: i64 = (R[15] + 4) & M32;
        this.switchMode(0x12);
        this.irqDepth = this.irqDepth + 1;
        BSPSR[2] = old;
        R[14] = lr;
        this.irqEntLr = lr;
        this.irqEntSp = R[13];
        this.irqEntPc = (R[15] - 2) & M32;
        this.ctl = (this.ctl & 0xDF) | 0x80;
        R[15] = 0x18;
    }

    takeSample() => void {
        let i: int = this.smpI & 15;
        let pc: i64 = R[15];
        SMPPC[i] = pc;
        if ((this.ctl & 0x20) != 0) { SMPTH[i] = 1; SMPOP[i] = this.get16(pc); } else { SMPTH[i] = 0; SMPOP[i] = this.get32(pc); }
        SMPRD[i] = this.lastRd;
        this.smpI = this.smpI + 1;
    }

    dumpSamples() => void {
        Console.print("bad ops "); Console.print(this.badOps); Console.print("  last bad opcode "); Console.println(this.lastBad);
        Console.println("build: v9 GTA pool-reset fix"); Console.print("pool resets handled: "); Console.println(this.poolResets);
        Console.print("missing swi count "); Console.print(this.swiMiss); Console.print("  last missing swi "); Console.println(this.lastSwi);
        if (this.badOps > 0) {
            Console.print("FIRST BAD OP: pc "); Console.print(this.firstPc); Console.print("  opcode "); Console.print(this.firstOp);
            Console.print("  ctl "); Console.print(this.firstCtl); Console.print("  last swi before "); Console.println(this.firstSwi);
            Console.print("  regs r0-r15:");
            for (let i: int = 0; i < 16; i = i + 1) { Console.print(" "); Console.print(BADR[i]); }
            Console.println("");
            Console.println("  last 32 jumps before it (oldest first): from -> to  lr  thumb");
            let jn: int = this.jN;
            let jf: int = 0;
            if (jn > 32) { jf = jn - 32; }
            for (let k: int = jf; k < jn; k = k + 1) {
                let q: int = k & 31;
                Console.print("    "); Console.print(JFROM[q]); Console.print(" -> "); Console.print(JTO[q]);
                Console.print("  "); Console.print(JLR[q]); Console.print("  "); Console.println(JTH[q]);
            }
            Console.println("  stack at sp (16 words, decimal):");
            let spb: i64 = BADR[13];
            Console.print("   ");
            for (let i: int = 0; i < 16; i = i + 1) { Console.print(" "); Console.print(this.get32(spb + i * 4)); }
            Console.println("");
            Console.println("  code before each jump source that is in IWRAM: from, then 10 words ending at the source word:");
            let jn2: int = this.jN;
            let jf2: int = 0;
            if (jn2 > 8) { jf2 = jn2 - 8; }
            for (let k: int = jf2; k < jn2; k = k + 1) {
                let q: int = k & 31;
                let src: i64 = JFROM[q];
                let dst: i64 = JTO[q];
                if (src >= 134217728 && dst >= 50331648 && dst < 50364416) {
                    this.romFind(dst);
                    Console.print("   veneer words from "); Console.print(src - 8); Console.print(":");
                    for (let vi: int = 0; vi < 16; vi = vi + 1) { Console.print(" "); Console.print(this.get32(src - 8 + vi * 4)); }
                    Console.println("");
                    Console.print("   entry "); Console.print(dst); Console.print(":");
                    for (let i: int = 0; i < 12; i = i + 1) { Console.print(" "); Console.print(this.get32(dst + i * 4)); }
                    Console.println("");
                }
                if (src >= 50331648 && src < 50364416 && JTH[q] == 0) {
                    Console.print("   "); Console.print(src); Console.print(":");
                    for (let i: int = 9; i >= 0; i = i - 1) { Console.print(" "); Console.print(this.get32(src - i * 4)); }
                    Console.println("");
                }
            }
            Console.print("  last 16 PCs before it (oldest first):");
            for (let i: int = 0; i < 16; i = i + 1) { Console.print(" "); Console.print(TRPC[(this.firstHead + 1 + i) & 15]); }
            Console.println("");
        }
        Console.println("last IE writes (oldest first): frame pc offset value   [offset 1 = IntrWait, value = new IE]");
        let ien: int = this.iewN;
        let first: int = 0;
        if (ien > 16) { first = ien - 16; }
        for (let k: int = first; k < ien; k = k + 1) {
            let q: int = k & 15;
            Console.print("  "); Console.print(IEWF[q]); Console.print(" "); Console.print(IEWPC[q]);
            Console.print(" "); Console.print(IEWO[q]); Console.print(" "); Console.println(IEWV[q]);
        }
        let f0: int = GIWRAM[0x7FF8];
        let f1: int = GIWRAM[0x7FF9];
        let h0: i64 = GIWRAM[0x7FFC];
        let h1: i64 = GIWRAM[0x7FFD];
        let h2: i64 = GIWRAM[0x7FFE];
        let h3: i64 = GIWRAM[0x7FFF];
        Console.print("last swi "); Console.print(this.lastSwiAny); Console.print("  swi count "); Console.print(this.swiCnt);
        Console.print("  waitFlags "); Console.print(this.waitFlags);
        Console.print("  bios flags "); Console.print(f0 | (f1 << 8));
        Console.print("  irq handler ptr "); Console.print(h0 | (h1 << 8) | (h2 << 16) | (h3 << 24));
        Console.print("  DISPSTAT "); Console.println(this.ioHalf(4));
        Console.print("CPSR ctl "); Console.print(this.ctl); Console.print("  IME "); Console.print(GIO[0x208]); Console.print("  waiting "); Console.println(this.waiting);
        Console.println("pc samples (decimal): pc thumb opcode lastRead");
        for (let i: int = 0; i < 16; i = i + 1) {
            Console.print("  "); Console.print(SMPPC[i]); Console.print(" "); Console.print(SMPTH[i]);
            Console.print(" "); Console.print(SMPOP[i]); Console.print(" "); Console.println(SMPRD[i]);
        }
    }

    step() => int {
        this.smpN = this.smpN + 1;
        if ((this.smpN & 8191) == 0) { this.takeSample(); }
        this.cyc = 0;
        let ie0: int = GIO[0x200];
        let ie1: int = GIO[0x201];
        let ime: int = GIO[0x208];
        let pend: int = (ie0 | (ie1 << 8)) & this.iff & 0x3FFF;
        if (pend != 0) { this.halted = false; }
        if (pend != 0 && (ime & 1) == 1 && (this.ctl & 0x80) == 0) {
            this.enterIrq();
            this.cyc = this.cyc + 3;
        } else if (this.halted) {
            this.cyc = 8;
        } else if (this.waiting && this.irqDepth == 0 && !this.waitDone()) {
            this.cyc = 8;
        } else {
            let pc: i64 = R[15];
            if (this.badOps == 0) {
                TRPC[this.smpN & 15] = pc;
                if (pc != this.expectPc) {
                    let j: int = this.jN & 31;
                    JFROM[j] = this.prevPc;
                    JTO[j] = pc;
                    JLR[j] = R[14];
                    JTH[j] = (this.ctl >> 5) & 1;
                    if (pc >= 50331648 && pc < 50332672 && this.prevPc >= 134217728) { this.ev(6, this.prevPc, pc, R[14], R[12], R[13], R[2]); }
                    this.jN = this.jN + 1;
                }
                this.prevPc = pc;
                if ((this.ctl & 0x20) != 0) { this.expectPc = pc + 2; } else { this.expectPc = pc + 4; }
            }
            if ((this.ctl & 0x20) != 0) {
                if (pc == 134268724) {
                    // GTA Advance: 0x0800C734 re-creates the IWRAM memory pool (0x02014ED0, base 0x03000100). The game's buffer manager
                    // (struct 0x02027330) keeps pointers into the old pool, and its flush copies inside them every frame, which destroys
                    // overlay code loaded afterwards. Drop the stale pointers and the pending-flush flags together with the pool.
                    for (let z: int = 163532; z < 163544; z = z + 1) { GEWRAM[z] = 0 as u8; }
                    this.poolResets = this.poolResets + 1;
                }
                this.cyc = this.cyc + W16[((pc >> 24) & 15) as int];
                let op: int = this.get16(pc);
                R[15] = (pc + 2) & M32;
                this.execThumb(op);
            } else {
                this.cyc = this.cyc + W32[((pc >> 24) & 15) as int];
                let op: i64 = this.get32(pc);
                R[15] = (pc + 4) & M32;
                if (pc == 0x13C && this.irqDepth > 0) {
                    this.irqDepth = this.irqDepth - 1;
                    if (R[14] != this.irqEntLr || R[13] != this.irqEntSp || (this.ctl & 31) != 0x12) {
                        this.ev(3, this.irqEntLr, this.irqEntSp, R[14], R[13], (this.ctl & 31) as i64, this.irqEntPc);
                    }
                }   // BIOS IRQ return stub
                this.execArm(op);
            }
        }
        this.timersAdvance(this.cyc);
        this.audioAdvance(this.cyc);
        this.ppuAdvance(this.cyc);
        return this.cyc;
    }

    runFrame(budget: int) => int {
        let spent: int = 0;
        while (spent < budget) { spent = spent + this.step(); }
        return spent;
    }

    // ---------------------------------------------------------------- LCD
    pal(i: int) => int {
        let lo: int = GPAL[i * 2];
        let hi: int = GPAL[i * 2 + 1];
        return lo | (hi << 8);
    }

    ppuAdvance(c: int) => void {
        this.lineCyc = this.lineCyc + c;
        if (!this.hbl && this.lineCyc >= 960) {
            this.hbl = true;
            let ds: int = GIO[4];
            GIO[4] = (ds | 2) as u8;
            if (this.ly < 160) {
                this.renderLine(this.ly);
                if ((ds & 16) != 0) { this.iff = this.iff | 2; }
                this.dmaTrigger(2);
            }
        }
        if (this.lineCyc >= 1232) {
            this.lineCyc = this.lineCyc - 1232;
            this.hbl = false;
            this.ly = this.ly + 1;
            if (this.ly >= 228) { this.ly = 0; }
            GIO[6] = this.ly as u8;
            let ds2: int = GIO[4];
            ds2 = ds2 & 0xFD;
            if (this.ly == 160) {
                ds2 = ds2 | 1;
                if ((ds2 & 8) != 0) { this.iff = this.iff | 1; }
                this.frameDone = true;
            }
            if (this.ly == 0) { ds2 = ds2 & 0xFE; }
            let lyc: int = GIO[5];
            if (this.ly == lyc) {
                if ((ds2 & 4) == 0 && (ds2 & 32) != 0) { this.iff = this.iff | 4; }
                ds2 = ds2 | 4;
            } else {
                ds2 = ds2 & 0xFB;
            }
            GIO[4] = ds2 as u8;
            if (this.ly == 160) { this.dmaTrigger(1); }
        }
    }

    renderLine(y: int) => void {
        let d0: int = GIO[0];
        let d1: int = GIO[1];
        let dc: int = d0 | (d1 << 8);
        let mode: int = dc & 7;
        this.rl = this.rl + 1;
        this.affLatch(y);
        if (y == 0 && QDBG == 1) { this.spriteLog(dc); }
        if ((dc & 0x80) != 0) {
            for (let x: int = 0; x < 240; x = x + 1) { LB[x] = 0x7FFF; }
        } else {
            for (let x: int = 0; x < 240; x = x + 1) { OBJP[x] = 4; OBJT[x] = 0; OBJWIN[x] = 0; }
            this.semi = false;
            if ((dc & 0x1000) != 0) { this.objLine(y, dc); }
            // BG layers that exist in this mode and are switched on
            let lm: int = 15;
            if (mode == 1) { lm = 7; }
            if (mode == 2) { lm = 12; }
            if (mode >= 3) { lm = 4; }
            if (mode > 5) { lm = 0; }
            lm = lm & ((dc >> 8) & 15);
            for (let b: int = 0; b < 4; b = b + 1) {
                if (((lm >> b) & 1) != 0) {
                    if (mode >= 3) {
                        this.bitmapBg(y, dc, mode);
                    } else if (mode == 0 || (mode == 1 && b < 2)) {
                        this.textBg(b, y);
                    } else {
                        this.affBg(b, y);
                    }
                }
            }
            if (y == 80) {
                for (let q: int = 0; q < 4; q = q + 1) {
                    let cn: int = 0 - 1;
                    if (((lm >> q) & 1) != 0) {
                        cn = 0;
                        for (let x: int = 0; x < 240; x = x + 1) { if (BGL[q * 240 + x] >= 0) { cn = cn + 1; } }
                    }
                    LAYN[q] = cn;
                }
                let on: int = 0;
                for (let x: int = 0; x < 240; x = x + 1) { if (OBJP[x] < 4) { on = on + 1; } }
                LAYN[4] = on;
            }
            this.compose(y, dc, lm);
        }
        this.affAdvance();
        let fo: int = y * 960;
        for (let x: int = 0; x < 240; x = x + 1) {
            let c: int = LB[x];
            let r5: int = c & 31;
            let g5: int = (c >> 5) & 31;
            let b5: int = (c >> 10) & 31;
            let q: int = fo + x * 4;
            GFB[q] = ((r5 << 3) | (r5 >> 2)) as u8;
            GFB[q + 1] = ((g5 << 3) | (g5 >> 2)) as u8;
            GFB[q + 2] = ((b5 << 3) | (b5 >> 2)) as u8;
            GFB[q + 3] = 255 as u8;
        }
    }

    // Debug: at the top of each frame, watch the big sprites (size code 3, e.g. 64x64 character pictures) and any
    // hidden-but-used OAM entries. Prints the list whenever either count changes (max 80 events after reset).
    spriteLog(dc: int) => void {
        LAYN[6] = LAYN[6] + 1;
        let big: int = 0;
        let hidn: int = 0;
        for (let i: int = 0; i < 128; i = i + 1) {
            let a0: int = this.oam16(i * 8);
            let a1: int = this.oam16(i * 8 + 2);
            let a2: int = this.oam16(i * 8 + 4);
            let hid: bool = (a0 & 0x300) == 0x200;
            let blank: bool = (a0 == 0x2A0 || a0 == 0 || (a0 & 255) == 160) && a1 == 0 && a2 == 0;
            if (hid && !blank) { hidn = hidn + 1; }
            if (!hid && ((a1 >> 14) & 3) == 3 && !(a1 == 304 && a2 == 3072)) { big = big + 1; }
        }
        let sig: int = big * 1000 + hidn + dc * 100000;
        if (sig != LAYN[5] && LAYN[7] < 80) {
            LAYN[5] = sig;
            LAYN[7] = LAYN[7] + 1;
            Console.print("[frame "); Console.print(LAYN[6]); Console.print("] DISPCNT "); Console.print(dc);
            Console.print("  big sprites "); Console.print(big); Console.print("  hidden-used "); Console.println(hidn);
            for (let i: int = 0; i < 128; i = i + 1) {
                let a0: int = this.oam16(i * 8);
                let a1: int = this.oam16(i * 8 + 2);
                let a2: int = this.oam16(i * 8 + 4);
                let hid: bool = (a0 & 0x300) == 0x200;
                let blank: bool = (a0 == 0x2A0 || a0 == 0 || (a0 & 255) == 160) && a1 == 0 && a2 == 0;
                if ((hid && !blank) || (!hid && ((a1 >> 14) & 3) == 3 && !(a1 == 304 && a2 == 3072))) {
                    Console.print("   "); Console.print(i); Console.print(": ");
                    Console.print(a0); Console.print(" "); Console.print(a1); Console.print(" "); Console.print(a2);
                    if (hid) { Console.print("  hidden"); }
                    Console.println("");
                }
            }
        }
    }

    ew16(o: int) => int {
        let r: int = 0;
        if (o >= 0 && o + 1 < 262144) {
            let lo: int = GEWRAM[o];
            let hi: int = GEWRAM[o + 1];
            r = lo | (hi << 8);
        }
        return r;
    }

    // Debug: find the game's own sprite table in work RAM (the platform sprite's a0,a1,a2 = 1120,32904,6240 marks it)
    // and print every slot that is in use: attributes, x, y, x2, y2, two flag bytes and the callback pointer.
    dumpSprites() => void {
        Console.println("---- game sprite table (work RAM) ----");
        let found: int = 0 - 1;
        let o: int = 0;
        while (o < 262100 && found < 0) {
            if (this.ew16(o) == 1120 && this.ew16(o + 2) == 32904 && this.ew16(o + 4) == 6240) { found = o; }
            o = o + 2;
        }
        if (found < 0) {
            Console.println("platform sprite not found in work RAM");
        } else {
            Console.print("platform slot at work RAM offset "); Console.println(found);
            for (let k: int = 0 - 24; k < 48; k = k + 1) {
                let b: int = found + k * 68;
                if (b >= 0 && b + 68 < 262144) {
                    let a0: int = this.ew16(b);
                    let a1: int = this.ew16(b + 2);
                    let a2: int = this.ew16(b + 4);
                    let cbl: int = this.ew16(b + 28);
                    let cbh: int = this.ew16(b + 30);
                    if (a1 != 0 || a2 != 0 || cbl != 0 || cbh != 0) {
                        Console.print("slot "); Console.print(k); Console.print(": oam "); Console.print(a0); Console.print(" ");
                        Console.print(a1); Console.print(" "); Console.print(a2);
                        Console.print("  x,y "); Console.print(this.ew16(b + 32)); Console.print(","); Console.print(this.ew16(b + 34));
                        Console.print("  x2,y2 "); Console.print(this.ew16(b + 36)); Console.print(","); Console.print(this.ew16(b + 38));
                        let f0: int = GEWRAM[b + 62];
                        let f1: int = GEWRAM[b + 63];
                        Console.print("  flags "); Console.print(f0); Console.print(" "); Console.print(f1);
                        Console.print("  cb "); Console.print(cbh); Console.print(":"); Console.println(cbl);
                    }
                }
            }
        }
    }

    // Debug (K key): where the CPU and the LCD are.
    dumpState() => void {
        this.dumpSamples();
        this.dumpEvents();
        Console.print("pc "); Console.print(R[15]);
        Console.print("  ly "); Console.print(this.ly);
        Console.print("  lines rendered "); Console.print(this.rl);
        Console.print("  frame lines seen by ppu "); Console.print(this.ly);
        Console.print("  DISPCNT "); Console.print(this.ioHalf(0));
        Console.print("  BLDCNT "); Console.print(this.ioHalf(0x50));
        Console.print("  IE "); Console.print(this.ioHalf(0x200));
        Console.print("  IF "); Console.print(this.iff);
        Console.print("  halted "); Console.print(this.halted);
        Console.print("  pixel0 rgba "); Console.print(GFB[0] as int); Console.print(","); Console.print(GFB[1] as int);
        Console.print(","); Console.print(GFB[2] as int); Console.print(","); Console.print(GFB[3] as int);
        Console.println("");
        Console.print("BGCNT "); Console.print(this.ioHalf(8)); Console.print(" "); Console.print(this.ioHalf(10));
        Console.print(" "); Console.print(this.ioHalf(12)); Console.print(" "); Console.println(this.ioHalf(14));
        Console.print("BG2 pa pb pc pd "); Console.print(this.affS16(0x20)); Console.print(" "); Console.print(this.affS16(0x22));
        Console.print(" "); Console.print(this.affS16(0x24)); Console.print(" "); Console.println(this.affS16(0x26));
        Console.print("BG2 ref x y "); Console.print(this.aff28(0x28)); Console.print(" "); Console.println(this.aff28(0x2C));
        Console.print("BG0 ofs "); Console.print(this.ioHalf(16)); Console.print(","); Console.print(this.ioHalf(18));
        Console.print("  BG1 ofs "); Console.print(this.ioHalf(20)); Console.print(","); Console.println(this.ioHalf(22));
        Console.print("line80 pixels BG0-3 OBJ: "); Console.print(LAYN[0]); Console.print(" "); Console.print(LAYN[1]);
        Console.print(" "); Console.print(LAYN[2]); Console.print(" "); Console.print(LAYN[3]); Console.print(" "); Console.println(LAYN[4]);
        Console.print("WININ/OUT "); Console.print(this.ioHalf(0x48)); Console.print(" "); Console.print(this.ioHalf(0x4A));
        Console.print("  MOSAIC "); Console.println(this.ioHalf(0x4C));
        this.dumpSprites();
    }

    // ---------------------------------------------------------------- compositor
    objPut(x: int, pidx: int, prio: int, gfx: int) => void {
        if (gfx == 2) {
            OBJWIN[x] = 1;
        } else {
            OBJC[x] = this.pal(pidx);
            OBJP[x] = prio;
            OBJT[x] = 0;
            if (gfx == 1) { OBJT[x] = 1; this.semi = true; }
        }
    }

    pushL(c: int, l: int) => void {
        if (this.nf == 0) {
            this.t1c = c;
            this.t1l = l;
        } else if (this.nf == 1) {
            this.t2c = c;
            this.t2l = l;
        }
        this.nf = this.nf + 1;
    }

    blend(a: int, b: int, ea: int, eb: int) => int {
        let r: int = ((a & 31) * ea + (b & 31) * eb) >> 4;
        let g: int = (((a >> 5) & 31) * ea + ((b >> 5) & 31) * eb) >> 4;
        let bl: int = (((a >> 10) & 31) * ea + ((b >> 10) & 31) * eb) >> 4;
        if (r > 31) { r = 31; }
        if (g > 31) { g = 31; }
        if (bl > 31) { bl = 31; }
        return r | (g << 5) | (bl << 10);
    }

    bright(a: int, ey: int) => int {
        let r: int = a & 31;
        let g: int = (a >> 5) & 31;
        let b: int = (a >> 10) & 31;
        r = r + (((31 - r) * ey) >> 4);
        g = g + (((31 - g) * ey) >> 4);
        b = b + (((31 - b) * ey) >> 4);
        return r | (g << 5) | (b << 10);
    }

    dark(a: int, ey: int) => int {
        let r: int = a & 31;
        let g: int = (a >> 5) & 31;
        let b: int = (a >> 10) & 31;
        r = r - ((r * ey) >> 4);
        g = g - ((g * ey) >> 4);
        b = b - ((b * ey) >> 4);
        return r | (g << 5) | (b << 10);
    }

    // Window mask for every pixel of line y into WINM.
    winLine(y: int, dc: int) => void {
        let wi0: int = GIO[0x48];
        let wi1: int = GIO[0x49];
        let wo: int = GIO[0x4A];
        let wob: int = GIO[0x4B];
        let xa1: int = GIO[0x41];
        let xa2: int = GIO[0x40];
        if (xa2 > 240 || xa1 > xa2) { xa2 = 240; }
        let ya1: int = GIO[0x45];
        let ya2: int = GIO[0x44];
        if (ya2 > 160 || ya1 > ya2) { ya2 = 160; }
        let xb1: int = GIO[0x43];
        let xb2: int = GIO[0x42];
        if (xb2 > 240 || xb1 > xb2) { xb2 = 240; }
        let yb1: int = GIO[0x47];
        let yb2: int = GIO[0x46];
        if (yb2 > 160 || yb1 > yb2) { yb2 = 160; }
        let inA: bool = (dc & 0x2000) != 0 && y >= ya1 && y < ya2;
        let inB: bool = (dc & 0x4000) != 0 && y >= yb1 && y < yb2;
        let objw: bool = (dc & 0x8000) != 0;
        for (let x: int = 0; x < 240; x = x + 1) {
            let m: int = wo & 63;
            if (objw && OBJWIN[x] != 0) { m = wob & 63; }
            if (inB && x >= xb1 && x < xb2) { m = wi1 & 63; }
            if (inA && x >= xa1 && x < xa2) { m = wi0 & 63; }
            WINM[x] = m;
        }
    }

    // Picks the two top layers of every pixel (windows, priorities), then applies BLDCNT effects.
    compose(y: int, dc: int, lm: int) => void {
        let winOn: bool = (dc & 0xE000) != 0;
        if (winOn) { this.winLine(y, dc); }
        let objOn: bool = (dc & 0x1000) != 0;
        let n: int = 0;
        for (let p: int = 0; p < 4; p = p + 1) {
            for (let b: int = 0; b < 4; b = b + 1) {
                if (((lm >> b) & 1) != 0 && (GIO[8 + 2 * b] & 3) == p) {
                    BORD[n] = b;
                    BPRI[n] = p;
                    n = n + 1;
                }
            }
        }
        let bld: int = this.ioHalf(0x50);
        let fmode: int = (bld >> 6) & 3;
        let tg1: int = bld & 63;
        let tg2: int = (bld >> 8) & 63;
        let ea0: int = GIO[0x52];
        let eb0: int = GIO[0x53];
        let ey0: int = GIO[0x54];
        let eva: int = ea0 & 31;
        let evb: int = eb0 & 31;
        let evy: int = ey0 & 31;
        if (eva > 16) { eva = 16; }
        if (evb > 16) { evb = 16; }
        if (evy > 16) { evy = 16; }
        let bd: int = this.pal(0);
        if (!winOn && fmode == 0 && !this.semi) {
            // fast path: no windows, no effects: the first opaque layer wins, no calls per pixel
            for (let x: int = 0; x < 240; x = x + 1) {
                let op: int = 4;
                if (objOn) { op = OBJP[x]; }
                let c: int = bd;
                let found: bool = false;
                let k: int = 0;
                while (k < n && !found) {
                    let bc: int = BGL[BORD[k] * 240 + x];
                    if (bc >= 0) {
                        found = true;
                        c = bc;
                        if (op <= BPRI[k]) { c = OBJC[x]; }
                    }
                    k = k + 1;
                }
                if (!found && op < 4) { c = OBJC[x]; }
                LB[x] = c;
            }
            return;
        }
        for (let x: int = 0; x < 240; x = x + 1) {
            let wm: int = 63;
            if (winOn) { wm = WINM[x]; }
            let op: int = 4;
            if (objOn && (wm & 16) != 0) { op = OBJP[x]; }
            this.nf = 0;
            let objDone: bool = false;
            let k: int = 0;
            while (k < n && this.nf < 2) {
                let b: int = BORD[k];
                if (((wm >> b) & 1) != 0) {
                    let c: int = BGL[b * 240 + x];
                    if (c >= 0) {
                        if (!objDone && op <= BPRI[k]) {
                            this.pushL(OBJC[x], 16);
                            objDone = true;
                        }
                        if (this.nf < 2) { this.pushL(c, 1 << b); }
                    }
                }
                k = k + 1;
            }
            if (!objDone && op < 4 && this.nf < 2) { this.pushL(OBJC[x], 16); }
            if (this.nf == 0) {
                this.t1c = bd;
                this.t1l = 32;
                this.t2l = 0;
            } else if (this.nf == 1) {
                this.t2c = bd;
                this.t2l = 32;
            }
            let c1: int = this.t1c;
            if ((wm & 32) != 0) {
                if (this.t1l == 16 && OBJT[x] != 0 && (tg2 & this.t2l) != 0) {
                    c1 = this.blend(this.t1c, this.t2c, eva, evb);
                } else if (fmode == 1) {
                    if ((tg1 & this.t1l) != 0 && (tg2 & this.t2l) != 0) { c1 = this.blend(this.t1c, this.t2c, eva, evb); }
                } else if (fmode == 2) {
                    if ((tg1 & this.t1l) != 0) { c1 = this.bright(this.t1c, evy); }
                } else if (fmode == 3) {
                    if ((tg1 & this.t1l) != 0) { c1 = this.dark(this.t1c, evy); }
                }
            }
            LB[x] = c1;
        }
    }

    // Bitmap modes 3, 4, 5 are layer 2.
    bitmapBg(y: int, dc: int, mode: int) => void {
        let base: int = 0;
        if (mode != 3 && (dc & 0x10) != 0) { base = 40960; }
        for (let x: int = 0; x < 240; x = x + 1) {
            let col: int = -1;
            if (mode == 3) {
                let o: int = y * 480 + x * 2;
                let lo: int = GVRAM[o];
                let hi: int = GVRAM[o + 1];
                col = lo | (hi << 8);
            } else if (mode == 4) {
                let idx: int = GVRAM[base + y * 240 + x];
                if (idx != 0) { col = this.pal(idx); }
            } else if (y < 128 && x < 160) {
                let o: int = base + (y * 160 + x) * 2;
                let lo: int = GVRAM[o];
                let hi: int = GVRAM[o + 1];
                col = lo | (hi << 8);
            }
            BGL[480 + x] = col;
        }
    }

    // ---------------------------------------------------------------- rotation / scaling BGs
    affS16(o: int) => int {
        let v: int = this.ioHalf(o);
        if (v >= 32768) { v = v - 65536; }
        return v;
    }

    aff28(o: int) => int {
        let lo: int = this.ioHalf(o);
        let hi: int = this.ioHalf(o + 2) & 0x0FFF;
        let v: int = lo | (hi << 16);
        if (v >= 134217728) { v = v - 268435456; }
        return v;
    }

    // Reload the internal reference points at the top of the frame, or after the game wrote them.
    affLatch(y: int) => void {
        for (let i: int = 0; i < 2; i = i + 1) {
            if (y == 0 || RDIRTY[i] != 0) {
                REFX[i] = this.aff28(0x28 + i * 16);
                REFY[i] = this.aff28(0x2C + i * 16);
                RDIRTY[i] = 0;
            }
        }
    }

    affAdvance() => void {
        for (let i: int = 0; i < 2; i = i + 1) {
            REFX[i] = REFX[i] + this.affS16(0x22 + i * 16);
            REFY[i] = REFY[i] + this.affS16(0x26 + i * 16);
        }
    }

    // BG2 / BG3 as an affine layer: 8-bit tiles, 8-bit map entries.
    affBg(b: int, y: int) => void {
        let i: int = b - 2;
        let pa: int = this.affS16(0x20 + i * 16);
        let pc: int = this.affS16(0x24 + i * 16);
        let cnt: int = this.ioHalf(8 + 2 * b);
        let cbase: int = ((cnt >> 2) & 3) * 16384;
        let sbase: int = ((cnt >> 8) & 31) * 2048;
        let wrap: bool = (cnt & 0x2000) != 0;
        let dim: int = 128 << ((cnt >> 14) & 3);
        let tw: int = dim >> 3;
        let fx: int = REFX[i];
        let fy: int = REFY[i];
        for (let x: int = 0; x < 240; x = x + 1) {
            let col: int = -1;
            let ok: bool = true;
            let tx: int = 0;
            let ty: int = 0;
            if (wrap) {
                tx = (fx >> 8) & (dim - 1);
                ty = (fy >> 8) & (dim - 1);
            } else if (fx < 0 || fy < 0) {
                ok = false;
            } else {
                tx = fx >> 8;
                ty = fy >> 8;
                if (tx >= dim || ty >= dim) { ok = false; }
            }
            if (ok) {
                let tn: int = GVRAM[sbase + (ty >> 3) * tw + (tx >> 3)];
                let idx: int = GVRAM[cbase + tn * 64 + (ty & 7) * 8 + (tx & 7)];
                if (idx != 0) { col = this.pal(idx); }
            }
            BGL[b * 240 + x] = col;
            fx = fx + pa;
            fy = fy + pc;
        }
    }

    // Debug: print every visible sprite (index, attr0-2) and, for affine ones, the matrix pa pb pc pd.
    dumpOam() => void {
        Console.println("---- OAM ----");
        for (let i: int = 0; i < 128; i = i + 1) {
            let a0: int = this.oam16(i * 8);
            let a1: int = this.oam16(i * 8 + 2);
            let a2: int = this.oam16(i * 8 + 4);
            let hidden: bool = (a0 & 0x300) == 0x200;
            let blank: bool = (a0 == 0x2A0 || a0 == 0 || (a0 & 255) == 160) && a1 == 0 && a2 == 0;
            if (hidden && !blank) {
                Console.print(i); Console.print(" (hidden): ");
                Console.print(a0); Console.print(" "); Console.print(a1); Console.print(" "); Console.println(a2);
            } else if (!hidden && (a0 & 255) >= 160 && !blank) {
                Console.print(i); Console.print(" (y>=160): ");
                Console.print(a0); Console.print(" "); Console.print(a1); Console.print(" "); Console.println(a2);
            }
            if (!hidden && (a0 & 255) < 160) {
                Console.print(i); Console.print(": ");
                Console.print(a0); Console.print(" ");
                Console.print(a1); Console.print(" ");
                Console.println(a2);
                if ((a0 & 0x100) != 0) {
                    let grp: int = (a1 >> 9) & 31;
                    let g: int = grp * 32;
                    Console.print("   group ");
                    Console.print(grp); Console.print(" byte offset ");
                    Console.println(g);
                    Console.print("   matrix ");
                    Console.print(this.oamS16(g + 6)); Console.print(" ");
                    Console.print(this.oamS16(g + 14)); Console.print(" ");
                    Console.print(this.oamS16(g + 22)); Console.print(" ");
                    Console.println(this.oamS16(g + 30));
                }
            }
        }
        this.dumpMatrices();
    }

    // Debug: matrices of groups 0-7 read at fixed offsets, independent of any sprite.
    dumpMatrices() => void {
        Console.println("---- matrices 0-7 ----");
        for (let k: int = 0; k < 8; k = k + 1) {
            let o: int = k * 32;
            Console.print(k); Console.print(": ");
            Console.print(this.oamS16(o + 6)); Console.print(" ");
            Console.print(this.oamS16(o + 14)); Console.print(" ");
            Console.print(this.oamS16(o + 22)); Console.print(" ");
            Console.println(this.oamS16(o + 30));
        }
    }

    objOver(p: int) => void {
        for (let x: int = 0; x < 240; x = x + 1) {
            if (OBJP[x] == p) { LB[x] = OBJC[x]; }
        }
    }

    oam16(o: int) => int {
        let lo: int = GOAM[o];
        let hi: int = GOAM[o + 1];
        return lo | (hi << 8);
    }

    oamS16(o: int) => int {
        let v: int = this.oam16(o);
        if (v >= 32768) { v = v - 65536; }
        return v;
    }

    // All sprites crossing scanline y, into OBJC / OBJP. The lowest OAM index wins a pixel,
    // unless a later sprite has a better priority.
    objLine(y: int, dc: int) => void {
        let oneD: bool = (dc & 0x40) != 0;
        let bitmap: bool = (dc & 7) >= 3;
        for (let i: int = 0; i < 128; i = i + 1) {
            let a0: int = this.oam16(i * 8);
            let a1: int = this.oam16(i * 8 + 2);
            let a2: int = this.oam16(i * 8 + 4);
            let affine: bool = (a0 & 0x100) != 0;
            let flag9: bool = (a0 & 0x200) != 0;
            let gfx: int = (a0 >> 10) & 3;
            let shape: int = (a0 >> 14) & 3;
            let size: int = (a1 >> 14) & 3;
            // skip hidden sprites, window sprites and the invalid shape
            if ((affine || !flag9) && gfx != 3 && shape != 3) {
                let w: int = 8 << size;
                let h: int = 8 << size;
                if (shape == 1) {
                    if (size == 0) { w = 16; h = 8; }
                    if (size == 1) { w = 32; h = 8; }
                    if (size == 2) { w = 32; h = 16; }
                    if (size == 3) { w = 64; h = 32; }
                }
                if (shape == 2) {
                    if (size == 0) { w = 8; h = 16; }
                    if (size == 1) { w = 8; h = 32; }
                    if (size == 2) { w = 16; h = 32; }
                    if (size == 3) { w = 32; h = 64; }
                }
                let bw: int = w;             // on-screen box
                let bh: int = h;
                if (affine && flag9) { bw = w * 2; bh = h * 2; }
                let row: int = (y - (a0 & 255)) & 255;
                if (row < bh) {
                    let sx: int = a1 & 511;
                    if (sx >= 256) { sx = sx - 512; }
                    let c8: bool = (a0 & 0x2000) != 0;
                    let prio: int = (a2 >> 10) & 3;
                    let tile: int = a2 & 1023;
                    let bank: int = (a2 >> 12) & 15;
                    let pa: int = 256;
                    let pb: int = 0;
                    let pc: int = 0;
                    let pd: int = 256;
                    if (affine) {
                        let g: int = ((a1 >> 9) & 31) * 32;
                        pa = this.oamS16(g + 6);
                        pb = this.oamS16(g + 14);
                        pc = this.oamS16(g + 22);
                        pd = this.oamS16(g + 30);
                    }
                    let step: int = 1;       // tile numbers per 8x8 tile
                    if (c8) { step = 2; }
                    let stride: int = 32;    // tile numbers per row of tiles
                    if (oneD) { stride = (w >> 3) * step; }
                    if (c8 && !oneD) { tile = tile & 1022; }
                    for (let col: int = 0; col < bw; col = col + 1) {
                        let x: int = sx + col;
                        if (x >= 0 && x < 240 && (gfx == 2 || prio < OBJP[x])) {
                            let tx: int = col;
                            let ty: int = row;
                            let inside: bool = true;
                            if (affine) {
                                let dx: int = col - (bw >> 1);
                                let dy: int = row - (bh >> 1);
                                let fx: int = pa * dx + pb * dy + (w << 7);
                                let fy: int = pc * dx + pd * dy + (h << 7);
                                inside = fx >= 0 && fy >= 0 && fx < (w << 8) && fy < (h << 8);
                                if (inside) { tx = fx >> 8; ty = fy >> 8; }
                            } else {
                                if ((a1 & 0x1000) != 0) { tx = w - 1 - col; }
                                if ((a1 & 0x2000) != 0) { ty = h - 1 - row; }
                            }
                            if (inside) {
                                let t: int = (tile + (ty >> 3) * stride + (tx >> 3) * step) & 1023;
                                if (!bitmap || t >= 512) {
                                    let px: int = tx & 7;
                                    let py: int = ty & 7;
                                    let idx: int = 0;
                                    if (c8) {
                                        let ad: int = 65536 + t * 32 + py * 8 + px;
                                        if (ad < 98304) { idx = GVRAM[ad]; }
                                        if (idx != 0) { this.objPut(x, 256 + idx, prio, gfx); }
                                    } else {
                                        let by: int = GVRAM[65536 + t * 32 + py * 4 + (px >> 1)];
                                        if ((px & 1) != 0) { idx = by >> 4; } else { idx = by & 15; }
                                        if (idx != 0) { this.objPut(x, 256 + bank * 16 + idx, prio, gfx); }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // One text-mode background layer for scanline y, drawn over LB (colour index 0 is transparent).
    textBg(b: int, y: int) => void {
        let c0: int = GIO[8 + 2 * b];
        let c1: int = GIO[9 + 2 * b];
        let cnt: int = c0 | (c1 << 8);
        let charBase: int = ((cnt >> 2) & 3) * 16384;
        let c8: bool = ((cnt >> 7) & 1) != 0;
        let sbase: int = ((cnt >> 8) & 31) * 2048;
        let size: int = (cnt >> 14) & 3;
        let h0: int = GIO[16 + 4 * b];
        let h1: int = GIO[17 + 4 * b];
        let v0: int = GIO[18 + 4 * b];
        let v1: int = GIO[19 + 4 * b];
        let hofs: int = (h0 | (h1 << 8)) & 511;
        let vofs: int = (v0 | (v1 << 8)) & 511;
        let wide: bool = (size & 1) != 0;
        let tall: bool = (size & 2) != 0;
        let wmask: int = 255;
        if (wide) { wmask = 511; }
        let hmask: int = 255;
        if (tall) { hmask = 511; }
        let my: int = (y + vofs) & hmask;
        for (let x: int = 0; x < 240; x = x + 1) {
            let mx: int = (x + hofs) & wmask;
            let blk: int = 0;
            if (wide && mx >= 256) { blk = 1; }
            if (tall && my >= 256) {
                if (wide) { blk = blk + 2; } else { blk = blk + 1; }
            }
            let tx: int = (mx & 255) >> 3;
            let ty: int = (my & 255) >> 3;
            let eo: int = sbase + blk * 2048 + (ty * 32 + tx) * 2;
            let e0: int = GVRAM[eo];
            let e1: int = GVRAM[eo + 1];
            let e: int = e0 | (e1 << 8);
            let tile: int = e & 1023;
            let px: int = mx & 7;
            let py: int = my & 7;
            if (((e >> 10) & 1) != 0) { px = 7 - px; }
            if (((e >> 11) & 1) != 0) { py = 7 - py; }
            let idx: int = 0;
            let col: int = 0;
            if (c8) {
                let ad: int = charBase + tile * 64 + py * 8 + px;
                if (ad < 98304) { idx = GVRAM[ad]; }
                if (idx != 0) { col = this.pal(idx); }
            } else {
                let ad: int = charBase + tile * 32 + py * 4 + (px >> 1);
                let by: int = 0;
                if (ad < 98304) { by = GVRAM[ad]; }
                if ((px & 1) != 0) { idx = by >> 4; } else { idx = by & 15; }
                if (idx != 0) { col = this.pal(((e >> 12) & 15) * 16 + idx); }
            }
            if (idx != 0) { BGL[b * 240 + x] = col; } else { BGL[b * 240 + x] = -1; }
        }
    }
}

// File types this core opens (";" separated, lower case). The front end finds games with this list (emu/cores.os).
function gbaExtensions() => char* { return ".gba"; }
