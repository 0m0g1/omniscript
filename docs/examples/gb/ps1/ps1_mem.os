// ps1/ps1_mem.os  (textually pasted into ps1.os with `include`; do not import this file on its own)
// Constants, memory arrays, CPU register file and the small helpers every other ps1_*.os file uses.
// Convention (same as gba.os): every 32-bit value lives in an i64 holding 0..0xFFFFFFFF. Use s32() to get the signed value.

const M32: i64 = 4294967295;           // 0xFFFFFFFF
const B31: i64 = 2147483648;           // 0x80000000
const B32: i64 = 4294967296;
const RESET_PC: i64 = 3217031168;      // 0xBFC00000  BIOS reset vector (KSEG1)
const EXC_BEV: i64 = 3217031552;       // 0xBFC00180  exception vector while SR.BEV = 1
const EXC_RAM: i64 = 2147483776;       // 0x80000080  exception vector while SR.BEV = 0
const SHELL_PC: i64 = 2147680256;      // 0x80030000  the BIOS jumps here when it is ready to start the shell / a game
const CLR_CHCR: i64 = 4009754623;      // 0xEEFFFFFF  clears DMA CHCR bit 24 (busy) and bit 28 (manual trigger)
const MDEC_STAT: i64 = 2147745792;     // 0x80040000  MDEC status: "data-in FIFO empty", nothing else
const PL_MASK: i64 = 4026593280;       // 0xF000F000  polyline terminator test
const PL_TERM: i64 = 1342197760;       // 0x50005000

let RAM: u8[2097152];                  // 2 MB main RAM (mirrored x4 up to 8 MB)
let BIOS: u8[524288];                  // 512 KB BIOS ROM
let SCR: u8[1024];                     // 1 KB scratchpad
let EXEBUF: u8[2099200];               // a PS-X EXE read from disk (2 KB header + up to 2 MB)
let MEMCTL: i64[16];                   // memory control 0x1F801000..0x1F80103F (stored only)
let RAMSIZE: i64 = 2952;               // 0x00000B88

// ---- CPU state (R3000A)
let R: i64[32];
let HI: i64 = 0;
let LO: i64 = 0;
let PC: i64 = 0;                       // address of the NEXT instruction to fetch
let NPC: i64 = 0;                      // the one after it (delay slot machinery)
let PCUR: i64 = 0;                     // address of the instruction being executed
let BRANCHED: bool = false;            // the instruction just executed was a branch/jump (taken or not)
let INDELAY: bool = false;             // the instruction being executed sits in a delay slot
let LDR: int = 0;                      // load issued by the instruction being executed (register, value), lands one instruction later
let LDV: i64 = 0;
let PLR: int = 0;                      // load issued by the previous instruction (still in flight)
let PLV: i64 = 0;
let SR: i64 = 0;                       // COP0 r12
let CAUSE: i64 = 0;                    // COP0 r13
let EPC: i64 = 0;                      // COP0 r14
let BADV: i64 = 0;                     // COP0 r8
let COP0R: i64[32];                    // everything else (breakpoint registers, stored only)
let QDBG: int = 0;                     // debug mode: 1 = print BIOS TTY output and chatty logs
let MULHI: i64 = 0;
let FRAMES: int = 0;
let HEXD: char* = "0123456789ABCDEF";

function s32(x: i64) => i64 {
    let r: i64 = x;
    if (x >= B31) { r = x - B32; }
    return r;
}

function sext16(x: i64) => i64 {
    let v: i64 = x & 65535;
    if (v >= 32768) { v = v - 65536; }
    return v;
}

function sext8(x: int) => i64 {
    let v: i64 = (x & 255) as i64;
    if (v >= 128) { v = v - 256; }
    return v;
}

// 11-bit signed (GPU vertex coordinates)
function sext11(x: i64) => int {
    let v: int = (x & 2047) as int;
    if (v >= 1024) { v = v - 2048; }
    return v;
}

function mk32(b0: int, b1: int, b2: int, b3: int) => i64 {
    let v: i64 = b0 as i64;
    v = v | ((b1 as i64) << 8);
    v = v | ((b2 as i64) << 16);
    v = v | ((b3 as i64) << 24);
    return v;
}

// Unsigned 32 x 32 -> 64: returns the low word, the high word goes to MULHI.
function umul64(a: i64, b: i64) => i64 {
    let p0: i64 = a * (b & 65535);
    let p1: i64 = a * (b >> 16);
    let low: i64 = p0 + ((p1 & 65535) << 16);
    MULHI = ((p1 >> 16) + (low >> 32)) & M32;
    return low & M32;
}

// Main RAM word access used by DMA (address is masked to 2 MB, word aligned).
function ram32r(a: i64) => i64 {
    let o: int = (a & 0x1FFFFC) as int;
    return mk32(RAM[o], RAM[o + 1], RAM[o + 2], RAM[o + 3]);
}

function ram32w(a: i64, v: i64) => void {
    let o: int = (a & 0x1FFFFC) as int;
    RAM[o] = (v & 255) as u8;
    RAM[o + 1] = ((v >> 8) & 255) as u8;
    RAM[o + 2] = ((v >> 16) & 255) as u8;
    RAM[o + 3] = ((v >> 24) & 255) as u8;
}

function printHex(v: i64) => void {
    let s: Str.String;
    for (let i: int = 7; i >= 0; i = i - 1) { s.appendChar(HEXD[((v >> (i * 4)) & 15) as int]); }
    Console.print(s.cstr());
    s.free();
}
