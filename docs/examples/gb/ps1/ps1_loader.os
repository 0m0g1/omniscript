// ps1/ps1_loader.os  BIOS ROM loading, a no-BIOS stub, and PS-X EXE side-loading.
// Include AFTER ps1_cpu.os (needs ram32w and the CPU state).
// With a real BIOS an EXE is held back until the BIOS reaches SHELL_PC (kernel is set up by then).
// With the stub there is no kernel, so the EXE starts at once.

let HAVE_BIOS: bool = false;
let EXE_PENDING: bool = false;          // an EXE sits in EXEBUF, waiting for SHELL_PC
let EXE_LEN: i64 = 0;                   // bytes valid in EXEBUF

// Reads up to cap bytes of a file into dst. Returns the file size, or -1 (missing, empty, too big, short read).
function readWhole(path: char*, dst: u8*, cap: i64) => i64 {
    let f: IO.File;
    let n: i64 = 0 - 1;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= cap) {
            let got: u64 = f.readBytes(dst as void*, sz as u64);
            if (got == (sz as u64)) { n = sz; }
        }
        f.close();
    }
    return n;
}

function biosWord(off: int, w: i64) => void {
    BIOS[off] = (w & 255) as u8;
    BIOS[off + 1] = ((w >> 8) & 255) as u8;
    BIOS[off + 2] = ((w >> 16) & 255) as u8;
    BIOS[off + 3] = ((w >> 24) & 255) as u8;
}

// Stub ROM: the reset vector just spins.  j 0xBFC00000 ; nop
function biosStub() => void {
    for (let i: int = 0; i < 524288; i = i + 1) { BIOS[i] = 0 as u8; }
    biosWord(0, 0x0BF00000);
    biosWord(4, 0);
    HAVE_BIOS = false;
}

// A real dump is exactly 512 KB. On failure the stub is installed and false is returned.
function biosLoad(path: char*) => bool {
    let n: i64 = readWhole(path, BIOS, 524288);
    if (n != 524288) {
        biosStub();
        return false;
    }
    HAVE_BIOS = true;
    return true;
}

// Minimal RAM "kernel" for running without a BIOS. This is NOT a BIOS emulation:
//   A0 / B0 / C0 calls return immediately (v0 unchanged; putchar still prints when QDBG != 0),
//   SYSCALL returns to the next instruction (EnterCriticalSection etc. do nothing),
//   an interrupt acknowledges all of I_STAT and returns.
// Values >= 0x80000000 are written in decimal (same practice as the constants in ps1_mem.os).
function stubKernel() => void {
    SR = SR - (SR & 0x400000);          // clear BEV: exceptions / interrupts use the RAM vector at 0x80
    R[29] = 2149580784;                 // sp = 0x801FFFF0 (exeApply overrides it if the EXE header sets one)
    R[30] = R[29];
    // exception vector 0x80: jump out of the way, because 0xA0 and 0xB0 follow closely
    ram32w(0x80, 134217856);            // j 0x80000200            (0x08000080)
    ram32w(0x84, 0);

    // BIOS call vectors: jr ra ; nop
    ram32w(0xA0, 0x03E00008);
    ram32w(0xA4, 0);
    ram32w(0xB0, 0x03E00008);
    ram32w(0xB4, 0);
    ram32w(0xC0, 0x03E00008);
    ram32w(0xC4, 0);

    // handler
    ram32w(0x200, 0x401A6800);          // mfc0  k0, Cause
    ram32w(0x204, 0);                   // nop
    ram32w(0x208, 0x335A007C);          // andi  k0, k0, 0x7C
    ram32w(0x20C, 0x401B7000);          // mfc0  k1, EPC
    ram32w(0x210, 0x13400004);          // beq   k0, zero, +4      (interrupt -> 0x224)
    ram32w(0x214, 0);                   // nop
    ram32w(0x218, 0x277B0004);          // addiu k1, k1, 4
    ram32w(0x21C, 0x03600008);          // jr    k1
    ram32w(0x220, 0x42000010);          // rfe
    ram32w(0x224, 0x3C1A1F80);          // lui   k0, 0x1F80
    ram32w(0x228, 2940211312);          // sw    zero, 0x1070(k0)  (0xAF401070)
    ram32w(0x22C, 0x03600008);          // jr    k1
    ram32w(0x230, 0x42000010);          // rfe
}

function exeWord(off: int) => i64 {
    return mk32(EXEBUF[off], EXEBUF[off + 1], EXEBUF[off + 2], EXEBUF[off + 3]);
}

// Reads a PS-X EXE into EXEBUF and checks the header. Does not touch RAM or the CPU.
function exeRead(path: char*) => bool {
    EXE_PENDING = false;
    EXE_LEN = 0;
    let n: i64 = readWhole(path, EXEBUF, 2099200);
    if (n < 2048) { return false; }
    // "PS-X EXE" as two little-endian words
    if (exeWord(0) != 0x582D5350) { return false; }
    if (exeWord(4) != 0x45584520) { return false; }
    EXE_LEN = n;
    return true;
}

// Copies the EXE in EXEBUF to RAM and points the CPU at it.
// Header: 0x10 pc, 0x14 gp, 0x18 load addr, 0x1C size, 0x28 bss addr, 0x2C bss size, 0x30 sp base, 0x34 sp offset.
function exeApply() => void {
    let entry: i64 = exeWord(0x10);
    let gp: i64 = exeWord(0x14);
    let dest: i64 = exeWord(0x18);
    let size: i64 = exeWord(0x1C);
    let bssAddr: i64 = exeWord(0x28);
    let bssSize: i64 = exeWord(0x2C);
    let spBase: i64 = exeWord(0x30);
    let spOff: i64 = exeWord(0x34);

    // never read past the file or write more than RAM holds
    if (size > EXE_LEN - 2048) { size = EXE_LEN - 2048; }
    if (size > 2097152) { size = 2097152; }
    if (bssSize > 2097152) { bssSize = 2097152; }

    for (let i: i64 = 0; i < bssSize; i = i + 1) {
        RAM[((bssAddr + i) & 0x1FFFFF) as int] = 0 as u8;
    }
    for (let i: i64 = 0; i < size; i = i + 1) {
        RAM[((dest + i) & 0x1FFFFF) as int] = EXEBUF[(2048 + i) as int];
    }

    R[28] = gp;
    if (spBase != 0) {
        R[29] = (spBase + spOff) & M32;
        R[30] = R[29];
    }
    PC = entry;
    NPC = (entry + 4) & M32;
    PCUR = entry;
    BRANCHED = false;
    INDELAY = false;
    LDR = 0;
    PLR = 0;                            // drop any load still in flight
    EXE_PENDING = false;
}
