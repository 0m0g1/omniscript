// ps1/ps1_bus.os  physical memory map + I/O routing. Include AFTER every device file (irq, gpu, timers, spu, pad, cdrom, dma).
// Address translation: phys = addr & 0x1FFFFFFF (KUSEG / KSEG0 / KSEG1 all map to the same physical space).
// RAM 0x00000000..0x007FFFFF (2 MB mirrored x4), expansion 1 0x1F000000, scratchpad 0x1F800000, I/O 0x1F801000..,
// expansion 2 0x1F802000, BIOS 0x1FC00000..0x1FC7FFFF, cache control 0xFFFE0130 (phys 0x1FFE0130).
// While SR.IsC (bit 16) is set every store is swallowed (the BIOS uses this to flush the I-cache).

const KSEGM: i64 = 536870911;            // 0x1FFFFFFF
let CACHE_CTL: i64 = 0;

function ttyPut(c: i64) => void {
    let s: Str.String;
    s.appendChar((c & 255) as char);
    Console.print(s.cstr());
    s.free();
}

function busMiss(a: i64, wr: bool) => void {
    if (QDBG != 0) {
        if (wr) { Console.print("bus write miss "); } else { Console.print("bus read miss "); }
        printHex(a);
        Console.print("\n");
    }
}

function irqRead(a: i64) => i64 {
    if ((a & 4) == 0) { return ISTAT; }
    return IMASK;
}

function irqWrite(a: i64, v: i64) => void {
    if ((a & 4) == 0) { ISTAT = ISTAT & v; }
    else { IMASK = v & 0x7FF; }
}

// 32 bit read of an I/O register (a is word aligned)
function ioRead32(a: i64) => i64 {
    if (a >= 0x1F801000 && a < 0x1F801040) { return MEMCTL[((a >> 2) & 15) as int]; }
    if (a >= 0x1F801040 && a < 0x1F801060) { return sioRead32(a); }
    if (a == 0x1F801060) { return RAMSIZE; }
    if (a >= 0x1F801070 && a < 0x1F801078) { return irqRead(a); }
    if (a >= 0x1F801080 && a < 0x1F801100) { return dmaRead(a); }
    if (a >= 0x1F801100 && a < 0x1F801130) { return timerRead(((a >> 4) & 3) as int, ((a >> 2) & 3) as int); }
    if (a >= 0x1F801800 && a < 0x1F801804) { return cdromRead(a); }
    if (a == 0x1F801810) { return gpuReadData(); }
    if (a == 0x1F801814) { return gpuStat(); }
    if (a == 0x1F801820) { return 0; }
    if (a == 0x1F801824) { return MDEC_STAT; }
    if (a >= 0x1F801C00 && a < 0x1F801E00) { return spuRead(a) | (spuRead(a + 2) << 16); }
    busMiss(a, false);
    return 0;
}

// w = access width in bits (8 / 16 / 32); v is already masked to that width
function ioWrite(a: i64, v: i64, w: int) => void {
    if (a >= 0x1F801000 && a < 0x1F801040) { MEMCTL[((a >> 2) & 15) as int] = v; return; }
    if (a >= 0x1F801040 && a < 0x1F801060) { sioWrite(a, v, w); return; }
    if (a == 0x1F801060) { RAMSIZE = v; return; }
    if (a >= 0x1F801070 && a < 0x1F801078) { irqWrite(a, v); return; }
    if (a >= 0x1F801080 && a < 0x1F801100) { dmaWrite(a, v); return; }
    if (a >= 0x1F801100 && a < 0x1F801130) { timerWrite(((a >> 4) & 3) as int, ((a >> 2) & 3) as int, v); return; }
    if (a >= 0x1F801800 && a < 0x1F801804) { cdromWrite(a, v); return; }
    if (a == 0x1F801810) { gp0Write(v); return; }
    if (a == 0x1F801814) { gp1Write(v); return; }
    if (a == 0x1F801820 || a == 0x1F801824) { return; }          // MDEC: not emulated
    if (a >= 0x1F801C00 && a < 0x1F801E00) {
        if (w == 32) {
            spuWrite(a, v & 0xFFFF);
            spuWrite(a + 2, (v >> 16) & 0xFFFF);
        } else { spuWrite(a, v); }
        return;
    }
    if (a == 0x1F802023) {                                        // DUART channel A TX (dev units): TTY
        if (QDBG != 0) { ttyPut(v); }
        return;
    }
    if (a == 0x1F802041) {                                        // POST code
        if (QDBG != 0) { Console.print("POST "); printHex(v); Console.print("\n"); }
        return;
    }
    if (a >= 0x1F802000 && a < 0x1F804000) { return; }
    busMiss(a, true);
}

function busRead8(addr: i64) => i64 {
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) { return RAM[(a & 0x1FFFFF) as int] as i64; }
    if (a >= 0x1FC00000 && a < 0x1FC80000) { return BIOS[(a - 0x1FC00000) as int] as i64; }
    if (a >= 0x1F800000 && a < 0x1F800400) { return SCR[(a - 0x1F800000) as int] as i64; }
    if (a >= 0x1F801800 && a < 0x1F801804) { return cdromRead(a); }
    if (a >= 0x1F000000 && a < 0x1F800000) { return 255; }
    if (a >= 0x1F802000 && a < 0x1F804000) { return 255; }
    if (a >= 0x1F801C00 && a < 0x1F801E00) { return (spuRead(a - (a & 1)) >> ((a & 1) * 8)) & 255; }
    if (a >= 0x1F801000 && a < 0x1F801830) { return (ioRead32(a - (a & 3)) >> ((a & 3) * 8)) & 255; }
    if (a >= 0x1FFE0000) { return (CACHE_CTL >> ((a & 3) * 8)) & 255; }
    busMiss(a, false);
    return 255;
}

function busRead16(addr: i64) => i64 {
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) {
        let o: int = (a & 0x1FFFFE) as int;
        return (RAM[o] as i64) | ((RAM[o + 1] as i64) << 8);
    }
    if (a >= 0x1FC00000 && a < 0x1FC80000) {
        let o: int = ((a - 0x1FC00000) & 0x7FFFE) as int;
        return (BIOS[o] as i64) | ((BIOS[o + 1] as i64) << 8);
    }
    if (a >= 0x1F800000 && a < 0x1F800400) {
        let o: int = ((a - 0x1F800000) & 0x3FE) as int;
        return (SCR[o] as i64) | ((SCR[o + 1] as i64) << 8);
    }
    if (a >= 0x1F801C00 && a < 0x1F801E00) { return spuRead(a); }
    if (a >= 0x1F000000 && a < 0x1F800000) { return 65535; }
    if (a >= 0x1F802000 && a < 0x1F804000) { return 65535; }
    if (a >= 0x1F801000 && a < 0x1F801830) { return (ioRead32(a - (a & 3)) >> ((a & 2) * 8)) & 65535; }
    if (a >= 0x1FFE0000) { return (CACHE_CTL >> ((a & 2) * 8)) & 65535; }
    busMiss(a, false);
    return 65535;
}

function busRead32(addr: i64) => i64 {
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) {
        let o: int = (a & 0x1FFFFC) as int;
        return mk32(RAM[o], RAM[o + 1], RAM[o + 2], RAM[o + 3]);
    }
    if (a >= 0x1FC00000 && a < 0x1FC80000) {
        let o: int = ((a - 0x1FC00000) & 0x7FFFC) as int;
        return mk32(BIOS[o], BIOS[o + 1], BIOS[o + 2], BIOS[o + 3]);
    }
    if (a >= 0x1F800000 && a < 0x1F800400) {
        let o: int = ((a - 0x1F800000) & 0x3FC) as int;
        return mk32(SCR[o], SCR[o + 1], SCR[o + 2], SCR[o + 3]);
    }
    if (a >= 0x1F801000 && a < 0x1F801830) { return ioRead32(a & 0x1FFFFFFC); }
    if (a >= 0x1F000000 && a < 0x1F800000) { return M32; }
    if (a >= 0x1F802000 && a < 0x1F804000) { return M32; }
    if (a >= 0x1FFE0000) { return CACHE_CTL; }
    busMiss(a, false);
    return M32;
}

function busWrite8(addr: i64, v: i64) => void {
    if ((SR & 65536) != 0) { return; }
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) { RAM[(a & 0x1FFFFF) as int] = (v & 255) as u8; return; }
    if (a >= 0x1F800000 && a < 0x1F800400) { SCR[(a - 0x1F800000) as int] = (v & 255) as u8; return; }
    if (a >= 0x1F801000 && a < 0x1F804000) { ioWrite(a, v & 255, 8); return; }
    if (a >= 0x1FFE0000) { return; }
    busMiss(a, true);
}

function busWrite16(addr: i64, v: i64) => void {
    if ((SR & 65536) != 0) { return; }
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) {
        let o: int = (a & 0x1FFFFE) as int;
        RAM[o] = (v & 255) as u8;
        RAM[o + 1] = ((v >> 8) & 255) as u8;
        return;
    }
    if (a >= 0x1F800000 && a < 0x1F800400) {
        let o: int = ((a - 0x1F800000) & 0x3FE) as int;
        SCR[o] = (v & 255) as u8;
        SCR[o + 1] = ((v >> 8) & 255) as u8;
        return;
    }
    if (a >= 0x1F801000 && a < 0x1F804000) { ioWrite(a, v & 65535, 16); return; }
    if (a >= 0x1FFE0000) { return; }
    busMiss(a, true);
}

function busWrite32(addr: i64, v: i64) => void {
    let a: i64 = addr & KSEGM;
    if (a == 0x1FFE0130) { CACHE_CTL = v; return; }
    if ((SR & 65536) != 0) { return; }
    if (a < 0x800000) {
        let o: int = (a & 0x1FFFFC) as int;
        RAM[o] = (v & 255) as u8;
        RAM[o + 1] = ((v >> 8) & 255) as u8;
        RAM[o + 2] = ((v >> 16) & 255) as u8;
        RAM[o + 3] = ((v >> 24) & 255) as u8;
        return;
    }
    if (a >= 0x1F800000 && a < 0x1F800400) {
        let o: int = ((a - 0x1F800000) & 0x3FC) as int;
        SCR[o] = (v & 255) as u8;
        SCR[o + 1] = ((v >> 8) & 255) as u8;
        SCR[o + 2] = ((v >> 16) & 255) as u8;
        SCR[o + 3] = ((v >> 24) & 255) as u8;
        return;
    }
    if (a >= 0x1F801000 && a < 0x1F804000) { ioWrite(a, v & M32, 32); return; }
    if (a >= 0x1FFE0000) { return; }
    busMiss(a, true);
}
