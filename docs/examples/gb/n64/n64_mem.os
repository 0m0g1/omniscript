// n64/n64_mem.os  ALL global state of the core (so every later file can see it), byte helpers, logging and the n64Todo stop.
// The N64 is BIG-ENDIAN: RDRAM / ROM / DMEM hold the bytes exactly as the console does, and n64Be32 / n64Put32 assemble words.

const N64_M32: i64 = 4294967295;             // 0xFFFFFFFF
const N64_RDRAM_SIZE: int = 8388608;         // 8 MB (4 MB console + Expansion Pak). Games that need 4 MB only use the first half.
const N64_ROM_MAX: int = 33554432;           // 32 MB. If the compiler rejects the big arrays below, lower both numbers together.

let N64_RDRAM: u8[8388608];
let N64_DMEM: u8[4096];                      // RSP data memory (OSTask lives at 0xFC0)
let N64_IMEM: u8[4096];                      // RSP instruction memory (unused by HLE, kept so DMA / CPU access works)
let N64_PIFRAM: u8[64];                      // PIF RAM: joybus commands in, replies out
let N64_ROM: u8[33554432];
let N64_ROMLEN: int = 0;

// ---- VR4300 state ----
let N64_GPR: i64[32];
let N64_HI: i64 = 0;
let N64_LO: i64 = 0;
let N64_PC: i64 = 0;                         // address of the NEXT instruction to fetch (the delay slot while a branch is pending)
let N64_NPC: i64 = 0;                        // the one after that (a taken branch rewrites this)
let N64_CURPC: i64 = 0;                      // address of the instruction being executed
let N64_C0: i64[32];
let N64_LLBIT: bool = false;
let N64_NEXTDELAY: bool = false;             // the instruction that runs next is in a branch delay slot
let N64_INDELAY: bool = false;               // the current instruction is in a delay slot
let N64_CYC: i64 = 0;
let N64_FCYC: i64 = 0;                       // cycles run in this frame
let N64_FAULT: int = 0;                      // pending TLB fault set by n64_tlb.os: 0 none, 2 load/fetch (TLBL), 3 store (TLBS), 1 store to a clean page (Mod)
let N64_FAULTVA: i64 = 0;
let N64_FAULTREFILL: bool = false;           // true = no matching entry (refill vector), false = entry invalid (general vector)
let N64_FS: u32[2];                          // scratch for float <-> bit pattern conversion (n64_cp1.os)
let N64_FQ: u64[2];
let N64_SIGN: i64 = 0;                       // 1 << 63, set by cpuReset (used for unsigned compares)
const N64_FRAMECYC: i64 = 1562500;           // 93.75 MHz / 60

// COP0 register numbers
const C0_INDEX: int = 0;
const C0_RANDOM: int = 1;
const C0_ENTRYLO0: int = 2;
const C0_ENTRYLO1: int = 3;
const C0_CONTEXT: int = 4;
const C0_PAGEMASK: int = 5;
const C0_WIRED: int = 6;
const C0_BADVADDR: int = 8;
const C0_COUNT: int = 9;
const C0_ENTRYHI: int = 10;
const C0_COMPARE: int = 11;
const C0_STATUS: int = 12;
const C0_CAUSE: int = 13;
const C0_EPC: int = 14;
const C0_PRID: int = 15;
const C0_CONFIG: int = 16;
const C0_LLADDR: int = 17;
const C0_ERROREPC: int = 30;

// ---- control ----
let N64_HALT: bool = false;                  // set by n64Todo: the frame loop stops running the CPU
let N64_DEBUG: bool = false;
let N64_FRAMES: int = 0;
let N64_NOTED: u8[64];

function n64Sx32(v: i64) => i64 {
    let t: int = v as int;
    return t as i64;
}

function n64Sx16(v: i64) => i64 {
    let t: int = (v & 65535) as int;
    if (t >= 32768) { t = t - 65536; }
    return t as i64;
}

function n64Sx8(v: i64) => i64 {
    let t: int = (v & 255) as int;
    if (t >= 128) { t = t - 256; }
    return t as i64;
}

function n64Srl64(v: i64, n: int) => i64 {   // logical shift right of a 64 bit value
    if (n == 0) { return v; }
    let m: i64 = 0 - 1;
    m = m << (64 - n);
    m = ~m;
    return (v >> n) & m;
}

function n64Be16(p: u8*, o: int) => i64 {
    let a: i64 = p[o];
    let b: i64 = p[o + 1];
    return (a << 8) | b;
}

function n64Be32(p: u8*, o: int) => i64 {    // unsigned 32 bit value in an i64 (callers sign extend with n64Sx32 when needed)
    let a: i64 = p[o];
    let b: i64 = p[o + 1];
    let c: i64 = p[o + 2];
    let d: i64 = p[o + 3];
    return (a << 24) | (b << 16) | (c << 8) | d;
}

function n64Put16(p: u8*, o: int, v: i64) => void {
    p[o] = ((v >> 8) & 255) as u8;
    p[o + 1] = (v & 255) as u8;
}

function n64Put32(p: u8*, o: int, v: i64) => void {
    p[o] = ((v >> 24) & 255) as u8;
    p[o + 1] = ((v >> 16) & 255) as u8;
    p[o + 2] = ((v >> 8) & 255) as u8;
    p[o + 3] = (v & 255) as u8;
}

// One hex digit as a character code, computed (no string indexing).
function n64HexCh(nib: int) => int {
    if (nib < 10) { return 48 + nib; }
    return 55 + nib;
}

function n64Hex(s: Str.String*, v: i64, digits: int) => void {
    for (let i: int = digits - 1; i >= 0; i = i - 1) {
        let nib: int = ((v >> (i * 4)) & 15) as int;
        let ch: int = n64HexCh(nib);
        s.appendChar(ch as char);
    }
}

// Stops the core and tells you what to write next. Prints once.
function n64Todo(what: char*) => void {
    if (N64_HALT) { return; }
    N64_HALT = true;
    // the message goes out FIRST and on its own line, then the PC, so a problem in the hex printing can never hide what is missing
    let t: Str.String;
    t.append("n64 STOP (frame ");
    t.appendInt(N64_FRAMES);
    t.append("): ");
    t.append(what);
    Console.println(t.cstr());
    let u: Str.String;
    u.append("n64 STOP at PC = ");
    n64Hex(&u, N64_CURPC, 16);
    Console.println(u.cstr());
}

// Same as n64Todo plus one hex value (an opcode, a register, an address).
function n64TodoHex(what: char*, v: i64) => void {
    if (N64_HALT) { return; }
    let t: Str.String;
    t.append(what);
    t.append(" ");
    n64Hex(&t, v, 8);
    n64Todo(t.cstr());
}

// One-time notice that does NOT stop the core. id must be 0..63 and unique per call site.
function n64Note(id: int, what: char*) => void {
    if (N64_NOTED[id] != 0) { return; }
    N64_NOTED[id] = 1 as u8;
    let t: Str.String;
    t.append("n64 note: ");
    t.append(what);
    Console.println(t.cstr());
}
