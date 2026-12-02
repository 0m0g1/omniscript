// ps1/ps1_mdec.os  MDEC (motion decoder) for FMVs. Include after ps1_cdrom.os and BEFORE ps1_dma.os / ps1_bus.os.
// Registers: 0x1F801820 command / parameter (write), data (read); 0x1F801824 control (write), status (read).
// DMA: channel 0 (RAM -> MDEC) calls mdecWriteWord(word) per word, channel 1 (MDEC -> RAM) calls mdecReadWord() per word.
// Model: input halfwords are buffered across multi-slice DMA0 transfers; macroblocks are decoded one at a time, lazily, when DMA1/output asks for data.
// Commands: 1 = decode macroblocks (bits 28-27 depth 0=4bit 1=8bit 2=24bit 3=15bit, bit 26 signed, bit 25 bit15, low 16 = word count),
//           2 = set quant tables (bit 0: also colour table, 16 or 32 words), 3 = set scale table (32 words).

let MDEC_DIAG: bool = false;         // trace MDEC / DMA0 / DMA1 activity (first 80 lines), set false when done
let MDEC_DLOG: int = 0;
let MDEC_SEEN: bool = false;       // set by the MDEC enable (0x60000000); starts the GPU trace in ps1_bus.os
let MDEC_NCMD: int = 0;            // commands received
let MDEC_NMB: int = 0;              // macroblocks decoded

function mdecLog(tag: char*, a: i64, b: i64) => void {
    if (!MDEC_DIAG || MDEC_DLOG >= 80) { return; }
    MDEC_DLOG = MDEC_DLOG + 1;
    Console.print("MDEC "); Console.print(tag);
    Console.print(" "); printHex(a);
    Console.print(" "); printHex(b);
    Console.print("\n");
}

let MDEC_QLOG: int = 0;             // DEBUG: q-mismatch lines printed
let MDEC_FQ: i64 = 0 - 1;           // DEBUG: quant scale of the first block of the current command
let MDEC_BIDX: int = 0;             // DEBUG: block counter of the current command
let MDEC_FLOG: int = 0;             // DEBUG: per-command stats lines printed
let MDEC_NMB0: int = 0;             // DEBUG: MDEC_NMB at the start of the current command
let MDEC_IN_DMA: bool = false;      // true while DMA channel 0 is feeding words (set by dmaRun)
let MDEC_TAIL: bool = false;        // the command got its last word during the current DMA0 run: later words of the run are padding
let MDEC_XPLOG: int = 0;
let MDEC_ST: int = 0;               // 0 idle/ready for command, 1 collecting decode data, 2 collecting quant, 3 collecting scale
let MDEC_CMD: i64 = 0;
let MDEC_CTRL: i64 = 0;
let MDEC_REM: int = 0;              // words still expected for the current command
let MDEC_QIDX: int = 0;
let MDEC_QCOL: bool = false;

let MDEC_IN: u16[131072];           // compressed halfwords (up to 65535 words)
let MDEC_HP: int = 0;               // next halfword to decode
let MDEC_HN: int = 0;               // halfwords stored

let MDEC_QL: i64[64];               // luma quant table
let MDEC_QC: i64[64];               // colour quant table
let MDEC_SCR: i64[64];              // scale table as sent
let MDEC_SC: i64[64];               // scale table transposed (used by the IDCT)
let MDEC_ZZ: i64[64];               // zigzag order: coefficient k goes to position MDEC_ZZ[k]
let MDEC_BLK: i64[64];
let MDEC_TMP: i64[64];
let MDEC_B: i64[384];               // decoded blocks: Cr 0, Cb 64, Y1..Y4 128..320
let MDEC_OUT: u8[1024];             // output of the last macroblock
let MDEC_ON: int = 0;               // bytes in MDEC_OUT
let MDEC_OP: int = 0;               // bytes already read


// Per-decode-command accounting (always on). A record is closed when the next frame starts; the freeze report also prints the open one.
// d1w = words requested by DMA1 during the command, starved = of those, words returned as 0 because the decoder was empty,
// ovr = halfword reads past the end of the input (a macroblock cut short), left = input halfwords not decoded.
let MDEC_BADEND: int = 0;           // blocks whose terminating halfword was NOT 0xFE00 (a valid stream always ends a block with EOB)
let MDEC_FULL: int = 0;             // blocks that used all 64 coefficients
let MDEC_BADLOG: int = 0;
let MDEC_BADCMD: int = 0 - 1;       // NCMD of the last command that logged a bad end
let MDEC_BLKN: int = 0;             // block counter of the current command
let MDEC_CBAD: int[32];
let MC_FULL: int[32];
let MDEC_D1W: int = 0;
let MDEC_STARVED: int = 0;
let MDEC_OVR: int = 0;
let MC_C: i64[32];
let MC_HN: int[32];
let MC_LEFT: int[32];
let MC_MB: int[32];
let MC_D1: int[32];
let MC_STV: int[32];
let MC_OVR: int[32];
let MC_N: int = 0;
// EOB accounting (step 1 of the short-frame hunt): a full 320x224 frame has 280 MB x 6 blocks = 1680 blocks, so ~1680 0xFE00 halfwords.
// eob = 0xFE00 halfwords in the command's input, eobLeft = of those, how many lie in the part never decoded,
// blk = blocks started by the decoder, pad = 0xFE00 skipped as padding at a block start.
let MDEC_PADSK: int = 0;
let MDEC_EOBLOG: int = 0;           // "MDEC eob" lines printed (cap 40)
let MC_EOB: int[32];
let MC_EOBL: int[32];
let MC_BLK: int[32];
let MC_PAD: int[32];
let MC_SE: int = 0;
let MC_SEL: int = 0;
let MDEC_RLEDUMP: int = 0;          // RLE dumps printed (cap 24 commands)

// DEBUG: RLE dump. No Str.String (it cannot hold a long line): two halfwords per printHex word, so the digits read h0 h1 in stream order.
function mdRleLine(ord: int, base: int) => void {
    Console.print("RLE "); printHex(ord as i64);
    Console.print(" "); printHex(base as i64);
    Console.print(" ");
    for (let j: int = 0; j < 256; j = j + 2) {
        if (base + j + 1 < MDEC_HN) {
            let w: i64 = ((MDEC_IN[base + j] as i64) << 16) | (MDEC_IN[base + j + 1] as i64);
            printHex(w);
        }
    }
    Console.print("\n");
}

// DEBUG: dump the current command's RLE input (what the game's VLC produced) as hex, 256 halfwords per line
function mdRleDump(ord: int) => void {
    if (((MDEC_CMD >> 29) & 7) != 1) { return; }
    Console.print("RLEH "); printHex(ord as i64);
    Console.print(" cmd "); printHex(MDEC_CMD);
    Console.print(" hn "); printHex(MDEC_HN as i64);
    Console.print(" mb "); printHex((MDEC_NMB - MDEC_NMB0) as i64);
    Console.print("\n");
    for (let base: int = 0; base < MDEC_HN; base = base + 256) { mdRleLine(ord, base); }
}

function mcScan() => void {
    let e: int = 0;
    let el: int = 0;
    for (let h: int = 0; h < MDEC_HN; h = h + 1) {
        if ((MDEC_IN[h] as i64) == 0xFE00) {
            e = e + 1;
            if (h >= MDEC_HP) { el = el + 1; }
        }
    }
    MC_SE = e;
    MC_SEL = el;
}

function mcLine(c: i64, hn: int, left: int, mb: int, d1: int, stv: int, ovr: int, bad: int, full: int, eob: int, eobl: int, blk: int, pad: int) => void {
    Console.print(" cmd="); printHex(c);
    Console.print(" inHW="); printHex(hn as i64);
    Console.print(" leftHW="); printHex(left as i64);
    Console.print(" mb="); printHex(mb as i64);
    Console.print(" dma1Words="); printHex(d1 as i64);
    Console.print(" starved="); printHex(stv as i64);
    Console.print(" ovr="); printHex(ovr as i64);
    Console.print(" badEnd="); printHex(bad as i64);
    Console.print(" fullBlk="); printHex(full as i64);
    Console.print(" eob="); printHex(eob as i64);
    Console.print(" eobLeft="); printHex(eobl as i64);
    Console.print(" blk="); printHex(blk as i64);
    Console.print(" pad="); printHex(pad as i64);
    Console.print("\n");
}

function mcClose() => void {
    if (((MDEC_CMD >> 29) & 7) != 1) { return; }
    mcScan();
    let i: int = MC_N & 31;
    MC_C[i] = MDEC_CMD;
    MC_HN[i] = MDEC_HN;
    MC_LEFT[i] = MDEC_HN - MDEC_HP;
    MC_MB[i] = MDEC_NMB - MDEC_NMB0;
    MC_D1[i] = MDEC_D1W;
    MC_STV[i] = MDEC_STARVED;
    MC_OVR[i] = MDEC_OVR;
    MDEC_CBAD[i] = MDEC_BADEND;
    MC_FULL[i] = MDEC_FULL;
    MC_EOB[i] = MC_SE;
    MC_EOBL[i] = MC_SEL;
    MC_BLK[i] = MDEC_BLKN;
    MC_PAD[i] = MDEC_PADSK;
    if (MDEC_EOBLOG < 40) {
        MDEC_EOBLOG = MDEC_EOBLOG + 1;
        Console.print("MDEC eob");
        mcLine(MC_C[i], MC_HN[i], MC_LEFT[i], MC_MB[i], MC_D1[i], MC_STV[i], MC_OVR[i], MDEC_CBAD[i], MC_FULL[i], MC_EOB[i], MC_EOBL[i], MC_BLK[i], MC_PAD[i]);
    }
    if (MDEC_RLEDUMP < 24) { MDEC_RLEDUMP = MDEC_RLEDUMP + 1; mdRleDump(MC_N); }
    MC_N = MC_N + 1;
    MDEC_D1W = 0;
    MDEC_STARVED = 0;
    MDEC_OVR = 0;
    MDEC_BADEND = 0;
    MDEC_FULL = 0;
    MDEC_BLKN = 0;
    MDEC_PADSK = 0;
}

function mcDump() => void {
    Console.print("MDEC per-command accounting (oldest first, then the open command; mb*192 should equal dma1Words)\n");
    let n: int = MC_N;
    if (n > 32) { n = 32; }
    for (let k: int = 0; k < n; k = k + 1) {
        let i: int = (MC_N - n + k) & 31;
        Console.print("mc"); mcLine(MC_C[i], MC_HN[i], MC_LEFT[i], MC_MB[i], MC_D1[i], MC_STV[i], MC_OVR[i], MDEC_CBAD[i], MC_FULL[i], MC_EOB[i], MC_EOBL[i], MC_BLK[i], MC_PAD[i]);
    }
    mcScan();
    Console.print("mc OPEN"); mcLine(MDEC_CMD, MDEC_HN, MDEC_HN - MDEC_HP, MDEC_NMB - MDEC_NMB0, MDEC_D1W, MDEC_STARVED, MDEC_OVR, MDEC_BADEND, MDEC_FULL, MC_SE, MC_SEL, MDEC_BLKN, MDEC_PADSK);
    if (MDEC_RLEDUMP < 24) { MDEC_RLEDUMP = MDEC_RLEDUMP + 1; mdRleDump(MC_N); }
}

function mdecS10(v: i64) => i64 {
    let n: i64 = v & 0x3FF;
    if (n >= 512) { return n - 1024; }
    return n;
}

function mdecS16(v: i64) => i64 {
    let n: i64 = v & 0xFFFF;
    if (n >= 32768) { return n - 65536; }
    return n;
}

function mdecReset() => void {
    MDEC_ST = 0;
    MDEC_CMD = 0;
    MDEC_CTRL = 0;
    MDEC_REM = 0;
    MDEC_QIDX = 0;
    MDEC_HP = 0;
    MDEC_HN = 0;
    MDEC_ON = 0;
    MDEC_OP = 0;
    // zigzag table
    let x: int = 0;
    let y: int = 0;
    for (let i: int = 0; i < 64; i = i + 1) {
        MDEC_ZZ[i] = (y * 8 + x) as i64;
        if (((x + y) & 1) == 0) {
            if (x == 7) { y = y + 1; }
            else if (y == 0) { x = x + 1; }
            else { x = x + 1; y = y - 1; }
        } else {
            if (y == 7) { x = x + 1; }
            else if (x == 0) { y = y + 1; }
            else { x = x - 1; y = y + 1; }
        }
    }
    // default tables (identity-ish) so a decode before the tables are loaded does not divide into zeros
    for (let i: int = 0; i < 64; i = i + 1) {
        MDEC_QL[i] = 2;
        MDEC_QC[i] = 2;
        MDEC_SCR[i] = 0;
        MDEC_SC[i] = 0;
    }
}

function mdecNext() => i64 {
    if (MDEC_HP >= MDEC_HN) { MDEC_OVR = MDEC_OVR + 1; return 0xFE00; }
    let v: i64 = MDEC_IN[MDEC_HP] as i64;
    MDEC_HP = MDEC_HP + 1;
    return v;
}

// run-length decode + dequantise + IDCT of one 8x8 block into MDEC_B[off..off+63] (values -128..127)
function mdecBlock(off: int, color: bool) => void {
    MDEC_BLKN = MDEC_BLKN + 1;
    for (let i: int = 0; i < 64; i = i + 1) { MDEC_BLK[i] = 0; }
    let rl: i64 = mdecNext();
    while (rl == 0xFE00 && MDEC_HP < MDEC_HN) { MDEC_PADSK = MDEC_PADSK + 1; rl = mdecNext(); }     // padding before the block
    let q: i64 = (rl >> 10) & 63;
    if (MDEC_DIAG) {
        if (MDEC_BIDX == 0) { MDEC_FQ = q; }
        if (q != MDEC_FQ && MDEC_QLOG < 12) {
            MDEC_QLOG = MDEC_QLOG + 1;
            Console.print("MDEC qmismatch cmd "); printHex(MDEC_CMD);
            Console.print(" mb "); printHex((MDEC_NMB - MDEC_NMB0) as i64);
            Console.print(" blk "); printHex((MDEC_BIDX % 6) as i64);
            Console.print(" hp "); printHex(MDEC_HP as i64);
            Console.print(" q "); printHex(q);
            Console.print(" fq "); printHex(MDEC_FQ);
            Console.print(" prev:");
            for (let d: int = 10; d >= 1; d = d - 1) {
                if (MDEC_HP - d >= 0) { Console.print(" "); printHex(MDEC_IN[MDEC_HP - d] as i64); }
            }
            Console.print("\n");
        }
        MDEC_BIDX = MDEC_BIDX + 1;
    }
    let qt0: i64 = MDEC_QL[0];
    if (color) { qt0 = MDEC_QC[0]; }
    let val: i64 = mdecS10(rl) * qt0;
    let k: int = 0;
    let go: bool = true;
    while (go) {
        if (q == 0) { val = mdecS10(rl) * 2; }
        if (val < 0 - 1024) { val = 0 - 1024; }
        if (val > 1023) { val = 1023; }
        if (q == 0) { MDEC_BLK[k] = val; } else { MDEC_BLK[MDEC_ZZ[k] as int] = val; }
        if (k == 63) { MDEC_FULL = MDEC_FULL + 1; }
        rl = mdecNext();
        k = k + (((rl >> 10) & 63) as int) + 1;
        if (k > 63) {
            go = false;                                                 // end of block (0xFE00 jumps past 63)
            if (rl != 0xFE00) {
                MDEC_BADEND = MDEC_BADEND + 1;
                if (MDEC_BADLOG < 12 && MDEC_BADCMD != MDEC_NCMD) {
                    MDEC_BADLOG = MDEC_BADLOG + 1;
                    MDEC_BADCMD = MDEC_NCMD;
                    Console.print("MDEC badend cmd "); printHex(MDEC_CMD);
                    Console.print(" mb "); printHex((MDEC_NMB - MDEC_NMB0) as i64);
                    Console.print(" blk "); printHex(((MDEC_BLKN - 1) % 6) as i64);
                    Console.print(" q "); printHex(q);
                    Console.print(" k "); printHex(k as i64);
                    Console.print(" hp "); printHex(MDEC_HP as i64);
                    Console.print(" term "); printHex(rl);
                    Console.print(" prev:");
                    for (let d: int = 12; d >= 1; d = d - 1) {
                        if (MDEC_HP - d >= 0) { Console.print(" "); printHex(MDEC_IN[MDEC_HP - d] as i64); }
                    }
                    Console.print(" next:");
                    for (let d: int = 0; d < 4; d = d + 1) {
                        if (MDEC_HP + d < MDEC_HN) { Console.print(" "); printHex(MDEC_IN[MDEC_HP + d] as i64); }
                    }
                    Console.print("\n");
                }
            }
        } else {
            let qk: i64 = MDEC_QL[k];
            if (color) { qk = MDEC_QC[k]; }
            let dq: i64 = mdecS10(rl) * qk * q + 4;
            if (dq >= 0) { val = dq >> 3; } else { val = 0 - ((0 - dq) >> 3); }
        }
    }
    // IDCT, two passes
    for (let x: int = 0; x < 8; x = x + 1) {
        for (let y: int = 0; y < 8; y = y + 1) {
            let sum: i64 = 0;
            for (let z: int = 0; z < 8; z = z + 1) {
                sum = sum + MDEC_BLK[y + z * 8] * (MDEC_SC[x + z * 8] >> 3);
            }
            MDEC_TMP[x + y * 8] = (sum + 0xFFF) >> 13;
        }
    }
    for (let x: int = 0; x < 8; x = x + 1) {
        for (let y: int = 0; y < 8; y = y + 1) {
            let sum: i64 = 0;
            for (let z: int = 0; z < 8; z = z + 1) {
                sum = sum + MDEC_TMP[y + z * 8] * (MDEC_SC[x + z * 8] >> 3);
            }
            let r: i64 = (sum + 0xFFF) >> 13;
            if (r < 0 - 128) { r = 0 - 128; }
            if (r > 127) { r = 127; }
            MDEC_B[off + x + y * 8] = r;
        }
    }
}

function mdecClamp(v: i64, signedOut: bool) => i64 {
    let r: i64 = v;
    if (r < 0 - 128) { r = 0 - 128; }
    if (r > 127) { r = 127; }
    if (!signedOut) { r = r + 128; }
    return r;
}

// decodes the next macroblock into MDEC_OUT
function mdecMacro() => void {
    MDEC_NMB = MDEC_NMB + 1;
    if (MDEC_NMB == 1 || MDEC_NMB == 100 || MDEC_NMB == 1000) { mdecLog("macroblock", MDEC_NMB as i64, MDEC_CMD); }
    let depth: int = ((MDEC_CMD >> 27) & 3) as int;
    let signedOut: bool = ((MDEC_CMD >> 26) & 1) != 0;
    let b15: i64 = (MDEC_CMD >> 25) & 1;
    MDEC_OP = 0;
    if (depth < 2) {
        mdecBlock(0, false);
        if (depth == 1) {
            for (let i: int = 0; i < 64; i = i + 1) {
                MDEC_OUT[i] = (mdecClamp(MDEC_B[i], signedOut) & 255) as u8;
            }
            MDEC_ON = 64;
        } else {
            for (let i: int = 0; i < 32; i = i + 1) {
                let lo: i64 = mdecClamp(MDEC_B[i * 2], signedOut) >> 4;
                let hi: i64 = mdecClamp(MDEC_B[i * 2 + 1], signedOut) >> 4;
                MDEC_OUT[i] = ((lo & 15) | ((hi & 15) << 4)) as u8;
            }
            MDEC_ON = 32;
        }
        return;
    }
    mdecBlock(0, true);        // Cr
    mdecBlock(64, true);       // Cb
    mdecBlock(128, false);     // Y1 top left
    mdecBlock(192, false);     // Y2 top right
    mdecBlock(256, false);     // Y3 bottom left
    mdecBlock(320, false);     // Y4 bottom right
    for (let y: int = 0; y < 16; y = y + 1) {
        for (let x: int = 0; x < 16; x = x + 1) {
            let ci: int = (x >> 1) + (y >> 1) * 8;
            let cr: i64 = MDEC_B[ci];
            let cb: i64 = MDEC_B[64 + ci];
            let yb: int = 128 + ((x >> 3) + ((y >> 3) << 1)) * 64 + (x & 7) + (y & 7) * 8;
            let yv: i64 = MDEC_B[yb];
            let r: i64 = mdecClamp(yv + ((359 * cr) >> 8), signedOut);
            let g: i64 = mdecClamp(yv + ((0 - 88 * cb - 183 * cr) >> 8), signedOut);
            let b: i64 = mdecClamp(yv + ((454 * cb) >> 8), signedOut);
            let p: int = y * 16 + x;
            if (depth == 2) {
                MDEC_OUT[p * 3]     = (r & 255) as u8;
                MDEC_OUT[p * 3 + 1] = (g & 255) as u8;
                MDEC_OUT[p * 3 + 2] = (b & 255) as u8;
            } else {
                let h: i64 = ((r >> 3) & 31) | (((g >> 3) & 31) << 5) | (((b >> 3) & 31) << 10) | (b15 << 15);
                MDEC_OUT[p * 2]     = (h & 255) as u8;
                MDEC_OUT[p * 2 + 1] = ((h >> 8) & 255) as u8;
            }
        }
    }
    if (depth == 2) { MDEC_ON = 768; } else { MDEC_ON = 512; }
}

// one word written to 0x1F801820 or sent by DMA channel 0: a command when idle, otherwise a parameter
function mdecWriteWord(v: i64) => void {
    if (MDEC_TAIL) { return; }       // padding after the last data word of this DMA block
    if (MDEC_ST == 0) {
        let cmd: i64 = (v >> 29) & 7;
        if (MDEC_DIAG && MDEC_FLOG < 60 && ((MDEC_CMD >> 29) & 7) == 1) {
            MDEC_FLOG = MDEC_FLOG + 1;
            Console.print("MDEC fstat cmd "); printHex(MDEC_CMD);
            Console.print(" mb "); printHex((MDEC_NMB - MDEC_NMB0) as i64);
            Console.print(" hp "); printHex(MDEC_HP as i64);
            Console.print(" hn "); printHex(MDEC_HN as i64);
            Console.print(" st "); printHex(MDEC_ST as i64);
            Console.print(" xa "); printHex(CD_XASKIP as i64);
            Console.print(" cdlost "); printHex(CD_LOST as i64);
            Console.print("\n");
        }
        // Only close accounting and reset pointers when all previous buffered data has been consumed
        if (MDEC_HP >= MDEC_HN && MDEC_OP >= MDEC_ON) {
            mcClose();
            MDEC_NMB0 = MDEC_NMB;
            MDEC_BIDX = 0;
            MDEC_HP = 0;
            MDEC_HN = 0;
            MDEC_ON = 0;
            MDEC_OP = 0;
        }
        MDEC_CMD = v;
        mdecLog("cmd", v, 0);
        MDEC_NCMD = MDEC_NCMD + 1;
        MDEC_REM = 0;
        if (cmd == 1) {
            MDEC_REM = (v & 0xFFFF) as int;
            if (MDEC_REM != 0) { MDEC_ST = 1; }
        } else if (cmd == 2) {
            MDEC_QCOL = (v & 1) != 0;
            MDEC_REM = 16;
            if (MDEC_QCOL) { MDEC_REM = 32; }
            MDEC_QIDX = 0;
            MDEC_ST = 2;
        } else if (cmd == 3) {
            MDEC_REM = 32;
            MDEC_QIDX = 0;
            MDEC_ST = 3;
        }
        return;
    }
    if (MDEC_ST == 1) {
        if (MDEC_HN >= 131070 && MDEC_HP > 0) {
            let remHw: int = MDEC_HN - MDEC_HP;
            for (let i: int = 0; i < remHw; i = i + 1) {
                MDEC_IN[i] = MDEC_IN[MDEC_HP + i];
            }
            MDEC_HP = 0;
            MDEC_HN = remHw;
        }
        if (MDEC_HN < 131070) {
            MDEC_IN[MDEC_HN]     = (v & 0xFFFF) as u16;
            MDEC_IN[MDEC_HN + 1] = ((v >> 16) & 0xFFFF) as u16;
            MDEC_HN = MDEC_HN + 2;
        }
        MDEC_REM = MDEC_REM - 1;
        if (MDEC_REM <= 0) {
            MDEC_ST = 0;
            if (MDEC_IN_DMA) { MDEC_TAIL = true; }
        }
    } else if (MDEC_ST == 2) {
        for (let b: int = 0; b < 4; b = b + 1) {
            let pos: int = MDEC_QIDX * 4 + b;
            let bv: i64 = (v >> (b * 8)) & 255;
            if (pos < 64) { MDEC_QL[pos] = bv; } else { MDEC_QC[pos - 64] = bv; }
        }
        MDEC_QIDX = MDEC_QIDX + 1;
        MDEC_REM = MDEC_REM - 1;
        if (MDEC_REM <= 0) { MDEC_ST = 0; }
    } else if (MDEC_ST == 3) {
        MDEC_SCR[MDEC_QIDX * 2]     = mdecS16(v);
        MDEC_SCR[MDEC_QIDX * 2 + 1] = mdecS16(v >> 16);
        MDEC_QIDX = MDEC_QIDX + 1;
        MDEC_REM = MDEC_REM - 1;
        if (MDEC_REM <= 0) {
            // The IDCT reads SC[x + z * 8]: row z = basis function of frequency z, so row 0 (the DC basis) is constant (0x5A82).
            // Use the table as received when row 0 is constant; transpose it only if column 0 is the constant one.
            let rowConst: bool = true;
            let colConst: bool = true;
            for (let i: int = 1; i < 8; i = i + 1) {
                if (MDEC_SCR[i] != MDEC_SCR[0]) { rowConst = false; }
                if (MDEC_SCR[i * 8] != MDEC_SCR[0]) { colConst = false; }
            }
            let xp: bool = false;
            if (!rowConst && colConst) { xp = true; }
            if (MDEC_DIAG && MDEC_XPLOG < 3) {
                MDEC_XPLOG = MDEC_XPLOG + 1;
                Console.print("MDEC scale table row0const "); if (rowConst) { Console.print("1"); } else { Console.print("0"); }
                Console.print(" col0const "); if (colConst) { Console.print("1"); } else { Console.print("0"); }
                Console.print(" [0] "); printHex(MDEC_SCR[0]);
                Console.print(" [1] "); printHex(MDEC_SCR[1]);
                Console.print(" [8] "); printHex(MDEC_SCR[8]);
                Console.print("\n");
            }
            for (let i: int = 0; i < 8; i = i + 1) {
                for (let j: int = 0; j < 8; j = j + 1) {
                    if (xp) { MDEC_SC[i + j * 8] = MDEC_SCR[j + i * 8]; } else { MDEC_SC[i + j * 8] = MDEC_SCR[i + j * 8]; }
                }
            }
            MDEC_ST = 0;
        }
    }
}

// is there decoded or still-decodable data for the output side?
function mdecOutReady() => bool {
    return MDEC_OP < MDEC_ON || MDEC_HP < MDEC_HN;
}

// one word read from 0x1F801820 or taken by DMA channel 1
function mdecReadWord() => i64 {
    if (MDEC_OP >= MDEC_ON && MDEC_HP < MDEC_HN) { mdecMacro(); }
    if (MDEC_OP >= MDEC_ON) { MDEC_STARVED = MDEC_STARVED + 1; return 0; }
    let o: int = MDEC_OP;
    let v: i64 = (MDEC_OUT[o] as i64) | ((MDEC_OUT[o + 1] as i64) << 8) | ((MDEC_OUT[o + 2] as i64) << 16) | ((MDEC_OUT[o + 3] as i64) << 24);
    MDEC_OP = MDEC_OP + 4;
    return v;
}

// write to 0x1F801824: bit 31 reset, bit 30 enable DMA0 (in), bit 29 enable DMA1 (out)
function mdecCtrlWrite(v: i64) => void {
    mdecLog("ctrl", v, 0);
    if (v == 0x60000000) { MDEC_SEEN = true; }
    if ((v & 0x80000000) != 0) {
        MDEC_ST = 0;
        MDEC_REM = 0;
        MDEC_HP = 0;
        MDEC_HN = 0;
        MDEC_ON = 0;
        MDEC_OP = 0;
        MDEC_CMD = 0;
        MDEC_TAIL = false;
    }
    MDEC_CTRL = v & 0x60000000;
}

function mdecDmaInEnabled() => bool {
    return (MDEC_CTRL & 0x40000000) != 0;
}

function mdecDmaOutEnabled() => bool {
    return (MDEC_CTRL & 0x20000000) != 0;
}

// read of 0x1F801824
function mdecStat() => i64 {
    let s: i64 = 0;
    let outReady: bool = mdecOutReady();
    if (!outReady) { s = s | 0x80000000; }                       // data-out FIFO empty
    if (MDEC_ST >= 1 && MDEC_ST <= 3) { s = s | 0x20000000; }   // command busy: only while parameter words are outstanding
    if (MDEC_ST >= 1 && MDEC_ST <= 3 && mdecDmaInEnabled()) { s = s | 0x10000000; }   // data-in request
    if (outReady && mdecDmaOutEnabled()) { s = s | 0x08000000; }                      // data-out request
    s = s | (((MDEC_CMD >> 27) & 3) << 25);
    s = s | (((MDEC_CMD >> 26) & 1) << 24);
    s = s | (((MDEC_CMD >> 25) & 1) << 23);
    if (MDEC_ST >= 1 && MDEC_ST <= 3) {
        s = s | (((MDEC_REM - 1) as i64) & 0xFFFF);
    } else {
        s = s | 0xFFFF;
    }
    return s;
}