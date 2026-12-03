// ps1/ps1_bus.os  physical memory map + I/O routing. Include AFTER every device file (irq, gpu, timers, spu, pad, cdrom, dma).
// Address translation: phys = addr & 0x1FFFFFFF (KUSEG / KSEG0 / KSEG1 all map to the same physical space).
// RAM 0x00000000..0x007FFFFF (2 MB mirrored x4), expansion 1 0x1F000000, scratchpad 0x1F800000, I/O 0x1F801000..,
// expansion 2 0x1F802000, BIOS 0x1FC00000..0x1FC7FFFF, cache control 0xFFFE0130 (phys 0x1FFE0130).
// While SR.IsC (bit 16) is set every store is swallowed (the BIOS uses this to flush the I-cache).

const KSEGM: i64 = 536870911;            // 0x1FFFFFFF
let CACHE_CTL: i64 = 0;

// ===================== ORIGINAL HELPERS (must stay above their callers) =====================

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

// ===================== DIAGNOSTICS =====================
// Flip these to false once the hang is found.
let DIAG: bool       = true;
let DIAG_IRQ: bool   = false;
let DIAG_CD: bool    = false;
let DIAG_TIMER: bool = false;

// Spin detector: same (addr, value, width, direction) repeated N times in a row.
let DIAG_SPIN_LIMIT: int  = 400;
let DIAG_SPIN_A:     i64  = 0;
let DIAG_SPIN_V:     i64  = 0;
let DIAG_SPIN_W:     int  = 0;
let DIAG_SPIN_RW:    int  = 0;    // 0 = read, 1 = write
let DIAG_SPIN_N:     int  = 0;
let DIAG_SPIN_HIT:   bool = false;

// Decimal int, no newline. Console.print only takes char*, so go through Str.String.
function busPrintInt(v: i64) => void {
    let s: Str.String;
    s.appendInt(v as int);
    Console.print(s.cstr());
    s.free();
}

function busDumpHang() => void {
    Console.print("\n=== HANG ===\n");
    Console.print("last io: ");
    if (DIAG_SPIN_RW == 0) { Console.print("R"); } else { Console.print("W"); }
    Console.print(" addr=");  printHex(DIAG_SPIN_A);
    Console.print(" v=");     printHex(DIAG_SPIN_V);
    Console.print(" w=");     busPrintInt(DIAG_SPIN_W as i64);
    Console.print(" times="); busPrintInt(DIAG_SPIN_N as i64);
    Console.print("\n");

    Console.print("SR     = "); printHex(SR as i64);   Console.print("\n");
    Console.print("ISTAT  = "); printHex(ISTAT);       Console.print("\n");
    Console.print("IMASK  = "); printHex(IMASK);       Console.print("\n");
    Console.print("CACHE  = "); printHex(CACHE_CTL);   Console.print("\n");

    Console.print("CD_IDX=");   busPrintInt(CD_IDX as i64);
    Console.print(" FLAG=");    printHex(CD_IRQFLAG as i64);
    Console.print(" EN=");      printHex(CD_IRQEN as i64);
    Console.print(" QN=");      busPrintInt(CDQ_N as i64);
    Console.print(" Q_T0=");    busPrintInt(CDQ_T[0]);
    Console.print(" Q_INT0=");  busPrintInt(CDQ_INT[0] as i64);
    Console.print(" Q_LEN0=");  busPrintInt(CDQ_LEN[0] as i64);
    Console.print("\n");
    Console.print("RDY=");      busPrintInt((CD_SECRDY  ? 1 : 0) as i64);
    Console.print(" READING="); busPrintInt((CD_READING ? 1 : 0) as i64);
    Console.print(" MODE=");    printHex(CD_MODE as i64);
    Console.print(" LBA=");     busPrintInt(CD_LBA as i64);
    Console.print(" RTIMER=");  busPrintInt(CD_RTIMER);
    Console.print(" RESP=");
    let hx: char* = "0123456789ABCDEF";
    for (let i: int = 0; i < CD_RLEN; i = i + 1) {
        let b: int = CD_RESP[i];
        let sb: Str.String;
        sb.appendChar(hx[(b >> 4) & 15]);
        sb.appendChar(hx[b & 15]);
        sb.append(" ");
        Console.print(sb.cstr());
        sb.free();
    }
    Console.print("\n");

    Console.print("PAD: SIO_STAT="); printHex(SIO_STAT as i64);
    Console.print(" SIO_CTRL=");     printHex(SIO_CTRL as i64);
    Console.print(" ACKT=");         printHex(PAD_ACKT as i64);
    Console.print(" DEV=");          printHex(SIO_DEV as i64);
    Console.print("\n");
    Console.print("=== END HANG ===\n");
}

function busSpinNote(rw: int, a: i64, v: i64, w: int) => void {
    if (!DIAG) { return; }
    if (a == DIAG_SPIN_A && v == DIAG_SPIN_V && w == DIAG_SPIN_W && rw == DIAG_SPIN_RW) {
        DIAG_SPIN_N = DIAG_SPIN_N + 1;
        if (DIAG_SPIN_N == DIAG_SPIN_LIMIT && !DIAG_SPIN_HIT) {
            DIAG_SPIN_HIT = true;
            busDumpHang();
        }
    } else {
        if (DIAG_SPIN_N >= DIAG_SPIN_LIMIT) { DIAG_SPIN_HIT = false; }
        DIAG_SPIN_A  = a;
        DIAG_SPIN_V  = v;
        DIAG_SPIN_W  = w;
        DIAG_SPIN_RW = rw;
        DIAG_SPIN_N  = 1;
    }
}

// ===================== IRQ =====================

function irqRead(a: i64) => i64 {
    let v: i64;
    if ((a & 4) == 0) { v = ISTAT; } else { v = IMASK; }
    if (DIAG_IRQ) {
        Console.print("IRQR "); printHex(a);
        Console.print(" -> ");  printHex(v);
        Console.print("  (ISTAT="); printHex(ISTAT);
        Console.print(" IMASK=");   printHex(IMASK);
        Console.print(" SR=");      printHex(SR as i64);
        Console.print(")\n");
    }
    busSpinNote(0, a, v, 32);
    return v;
}

function irqWrite(a: i64, v: i64, w: int) => void {
    let isMask: bool = (a & 4) != 0;
    let off: int     = (a & 3) as int;

    if (DIAG_IRQ) {
        Console.print("IRQW "); printHex(a);
        Console.print(" <- ");  printHex(v);
        Console.print(" w=");   busPrintInt(w as i64);
        Console.print("  (old ISTAT="); printHex(ISTAT);
        Console.print(" IMASK=");       printHex(IMASK);
        Console.print(")\n");
    }
    busSpinNote(1, a, v, w);

    let sh: int = off * 8;

    if (isMask) {
        if (w == 32) {
            IMASK = v & 0x7FF;
        } else if (w == 16) {
            if (off == 0) { IMASK = (IMASK & 0xFFFF0000) | (v & 0x7FF); }
            // off == 2: bits 16-31 unused in IMASK
        } else {
            let mi: int   = IMASK as int;
            let nm: int   = (mi & ~(0xFF << sh)) | (((v as int) & 0xFF) << sh);
            IMASK = (nm & 0x7FF) as i64;
        }
    } else {
        if (w == 32) {
            ISTAT = ISTAT & v;
        } else if (w == 16) {
            if (off == 0) { ISTAT = (ISTAT & 0xFFFF0000) | ((ISTAT & 0xFFFF) & v); }
            // off == 2: bits 16-31 unused in ISTAT
        } else {
            let si: int   = ISTAT as int;
            let oldb: int = (si >> sh) & 0xFF;
            let newb: int = oldb & ((v as int) & 0xFF);
            let news: int = (si & ~(0xFF << sh)) | (newb << sh);
            ISTAT = news as i64;
        }
    }

    if (DIAG_IRQ) {
        Console.print("       after: ISTAT="); printHex(ISTAT);
        Console.print(" IMASK=");             printHex(IMASK);
        Console.print("\n");
    }
}

// ===================== GPU STATE TRACKING (debug, shown in the HB line printed by ps1_main.os) =====================
let GP_DISP: i64 = 0 - 1;     // last GP1 03h argument (bit 0: 0 = display on, 1 = off)
let GP_MODE: i64 = 0 - 1;     // last GP1 08h argument (display mode)
let GP_XFER: int = 0;         // GP0 image-transfer commands seen (0x80..0x9F, 0xA0, 0xC0); data words may false-match
let GPLOG_N: int = 0;

function gpLog1(v: i64) => void {
    let c: i64 = (v >> 24) & 255;
    if (c == 3) { GP_DISP = v & 0xFFFFFF; }
    if (c == 8) { GP_MODE = v & 0xFFFFFF; }
    if (MDEC_DIAG && MDEC_SEEN && (c == 3 || c == 8) && GPLOG_N < 30) {
        GPLOG_N = GPLOG_N + 1;
        Console.print("GP1 "); printHex(v); Console.print("\n");
    }
}

function gpLog0(v: i64) => void {
    let c: i64 = (v >> 24) & 255;
    if (c == 0xA0 || c == 0xC0 || (c >= 0x80 && c <= 0x9F)) { GP_XFER = GP_XFER + 1; }
}

// ===================== I/O =====================

// 32 bit read of an I/O register (a is word aligned)
function ioRead32(a: i64) => i64 {
    if (a >= 0x1F801000 && a < 0x1F801040) { return MEMCTL[((a >> 2) & 15) as int]; }
    if (a >= 0x1F801040 && a < 0x1F801060) { return sioRead32(a); }
    if (a == 0x1F801060) { return RAMSIZE; }
    if (a >= 0x1F801070 && a < 0x1F801078) { return irqRead(a); }
    if (a >= 0x1F801080 && a < 0x1F801100) { return dmaRead(a); }
    if (a >= 0x1F801100 && a < 0x1F801130) { return timerRead(((a >> 4) & 3) as int, ((a >> 2) & 3) as int); }
    if (a >= 0x1F801800 && a < 0x1F801804) {
        let v: i64 = cdromRead(a);
        if (DIAG_CD) {
            Console.print("CDR ");  printHex(a);
            Console.print(" -> ");  printHex(v);
            Console.print(" idx="); busPrintInt(CD_IDX as i64);
            Console.print(" fl=");  printHex(CD_IRQFLAG as i64);
            Console.print(" rp=");  busPrintInt(CD_RPOS as i64);
            Console.print("/");     busPrintInt(CD_RLEN as i64);
            Console.print(" dp=");  busPrintInt(CD_DPOS as i64);
            Console.print("/");     busPrintInt(CD_DLEN as i64);
            Console.print("\n");
        }
        busSpinNote(0, a, v, 32);
        return v;
    }
    if (a == 0x1F801810) { return gpuReadData(); }
    if (a == 0x1F801814) { return gpuStat(); }
    if (a == 0x1F801820) { return mdecReadWord(); }
    if (a == 0x1F801824) { return mdecStat(); }
    if (a >= 0x1F801C00 && a < 0x1F801E00) { return spuRead(a) | (spuRead(a + 2) << 16); }
    busMiss(a, false);
    return 0;
}

// w = access width in bits (8 / 16 / 32); v is already masked to that width
function ioWrite(a: i64, v: i64, w: int) => void {
    if (a >= 0x1F801000 && a < 0x1F801040) { MEMCTL[((a >> 2) & 15) as int] = v; return; }
    if (a >= 0x1F801040 && a < 0x1F801060) { sioWrite(a, v, w); return; }
    if (a == 0x1F801060) { RAMSIZE = v; return; }
    if (a >= 0x1F801070 && a < 0x1F801078) { irqWrite(a, v, w); return; }
    if (a >= 0x1F801080 && a < 0x1F801100) { dmaWrite(a, v); return; }
    if (a >= 0x1F801100 && a < 0x1F801130) {
        if (DIAG_TIMER) {
            Console.print("TMRW "); printHex(a);
            Console.print(" <- ");  printHex(v);
            Console.print(" w=");   busPrintInt(w as i64);
            Console.print(" t=");   busPrintInt(((a >> 4) & 3) as i64);
            Console.print(" r=");   busPrintInt(((a >> 2) & 3) as i64);
            Console.print("\n");
        }
        busSpinNote(1, a, v, w);
        timerWrite(((a >> 4) & 3) as int, ((a >> 2) & 3) as int, v);
        return;
    }
    if (a >= 0x1F801800 && a < 0x1F801804) {
        if (DIAG_CD) {
            Console.print("CDW ");  printHex(a);
            Console.print(" <- ");  printHex(v);
            Console.print(" w=");   busPrintInt(w as i64);
            Console.print(" idx="); busPrintInt(CD_IDX as i64);
            Console.print(" fl=");  printHex(CD_IRQFLAG as i64);
            Console.print(" qn=");  busPrintInt(CDQ_N as i64);
            Console.print("\n");
        }
        busSpinNote(1, a, v, w);
        cdromWrite(a, v);
        return;
    }
    if (a == 0x1F801810) { gpLog0(v); gp0Write(v); return; }
    if (a == 0x1F801814) { gpLog1(v); gp1Write(v); return; }
    if (a == 0x1F801820) { mdecWriteWord(v); return; }
    if (a == 0x1F801824) { mdecCtrlWrite(v); return; }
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

// ===================== BUS READ =====================

function busRead8(addr: i64) => i64 {
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) { return RAM[(a & 0x1FFFFF) as int] as i64; }
    if (a >= 0x1FC00000 && a < 0x1FC80000) { return BIOS[(a - 0x1FC00000) as int] as i64; }
    if (a >= 0x1F800000 && a < 0x1F800400) { return SCR[(a - 0x1F800000) as int] as i64; }
    if (a >= 0x1F801800 && a < 0x1F801804) {
        let v: i64 = cdromRead(a);
        if (DIAG_CD) {
            Console.print("CDR8 "); printHex(a);
            Console.print(" -> ");  printHex(v);
            Console.print("\n");
        }
        busSpinNote(0, a, v, 8);
        return v;
    }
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
    if (a >= 0x1F801C00 && a < 0x1F801E00) { return ioRead32(a & 0x1FFFFFFC); }   // 32-bit SPU reads
    if (a >= 0x1F000000 && a < 0x1F800000) { return M32; }
    if (a >= 0x1F802000 && a < 0x1F804000) { return M32; }
    if (a >= 0x1FFE0000) { return CACHE_CTL; }
    busMiss(a, false);
    return M32;
}

// ===================== BUS WRITE =====================

// DEBUG (FF7 freeze, BUG 1): logs CPU writes into the movie slot ring around physical 0x1B8434 (slot status halfword the game polls).
// Compare a run that works (frames before the freeze) with the last lines before the freeze. Set SLOTW_LOG = false to silence.
let SLOTW_LOG: bool = true;
let SLOTW_N: int = 0;
const SLOTW_LO: i64 = 0x1B8334;
const SLOTW_HI: i64 = 0x1B8534;

function slotWatch(a: i64, v: i64, w: int) => void {
    if (!SLOTW_LOG) { return; }
    let p: i64 = a & 0x1FFFFF;
    if (p < SLOTW_LO || p >= SLOTW_HI) { return; }
    if (SLOTW_N >= 600) { return; }
    SLOTW_N = SLOTW_N + 1;
    Console.print("SLOTW a="); printHex(p);
    Console.print(" w="); Console.print(w);
    Console.print(" v="); printHex(v);
    Console.print(" pc="); printHex(PCUR);
    Console.print(" fr="); printHex(DE_FR as i64);
    Console.print("\n");
}

function busWrite8(addr: i64, v: i64) => void {
    if ((SR & 65536) != 0) { return; }
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) { slotWatch(a, v & 255, 8); RAM[(a & 0x1FFFFF) as int] = (v & 255) as u8; return; }
    if (a >= 0x1F800000 && a < 0x1F800400) { SCR[(a - 0x1F800000) as int] = (v & 255) as u8; return; }
    if (a >= 0x1F801000 && a < 0x1F804000) { ioWrite(a, v & 255, 8); return; }
    if (a >= 0x1FFE0000) { return; }
    busMiss(a, true);
}

function busWrite16(addr: i64, v: i64) => void {
    if ((SR & 65536) != 0) { return; }
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) {
        slotWatch(a, v & 65535, 16);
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
    if (a == 0x1FFE0130) {
        if (DIAG_IRQ) { Console.print("CACHEW <- "); printHex(v); Console.print("\n"); }
        CACHE_CTL = v;
        return;
    }
    if ((SR & 65536) != 0) { return; }
    if (a < 0x800000) {
        slotWatch(a, v & M32, 32);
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

// ===================== CODE/RAM PEEK (call from the frame logger when PC stops changing) =====================
// e.g. busDumpWords(pc - 16, 12) shows the raw instruction words around a stuck PC.
function busDumpWords(addr: i64, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        let a: i64 = addr + (i as i64) * 4;
        printHex(a); Console.print(": "); printHex(busRead32(a)); Console.print("\n");
    }
}
