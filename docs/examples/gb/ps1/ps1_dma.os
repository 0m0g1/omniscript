// ps1/ps1_dma.os  DMA controller. Transfers run instantly when started (CHCR.24 + trigger rules), then DICR / IRQ3 are updated.
// Channels: 0 MDECin, 1 MDECout, 2 GPU, 3 CDROM, 4 SPU, 5 PIO, 6 OTC (ordering table clear).
// Must come AFTER ps1_gpu.os, ps1_spu.os, ps1_cdrom.os.
// Registers: 0x1F801080 + 0x10*n: +0 MADR, +4 BCR, +8 CHCR; 0x1F8010F0 DPCR; 0x1F8010F4 DICR.
// DICR: bit 15 force IRQ, 16..22 channel enables, 23 master enable, 24..30 channel flags (write 1 to clear), 31 master flag (computed).

let DMAM: i64[7];
let DMAB: i64[7];
let DMAC: i64[7];
let DMADPCR: i64 = 0x07654321;
let DMADICR: i64 = 0;
let DMAMSTR: bool = false;
let DMA3N: int = 0;               // CD DMA transfers started (debug)
let DMA3LAST: i64 = 0;            // word count of the last one
let DMA_IRQN: int = 0;           // DMA interrupts raised (freeze report)
let DMA_RUN0: int = 0;           // MDEC-in transfers run
let DMA_RUN1: int = 0;           // MDEC-out transfers run
let DMA_UNST: int = 0;           // pending MDEC-out transfers force-completed
let DMA1PEND: bool = false;      // MDEC-out transfer armed: drains incrementally as the decoder produces data (dma1Step)
let DMA1REM: i64 = 0;            // words remaining in the currently armed DMA1 transfer


// Always-on ring of the last 64 DMA / MDEC events (freeze report). t: 1 transfer start (a=channel b=madr d=words)
// 2 MDEC-out armed but decoder empty | 3 pending MDEC-out started by the poll | 4 pending MDEC-out force-completed (UNSTUCK)
// 5 DMA IRQ3 raised (a=DICR) | 6 DICR written (a=value) | 7 transfer end (a=channel b=madr). nmb/st = MDEC macroblocks / state, fr = frame.
let DE_T: int[256];
let DE_A: int[256];
let DE_B: int[256];
let DE_D: int[256];
let DE_M: int[256];
let DE_S: int[256];
let DE_F: int[256];
let DE_N: int = 0;
let DE_FR: int = 0;

function deEv(t: int, a: int, b: int, d: int) => void {
    let i: int = DE_N & 255;
    DE_T[i] = t;
    DE_A[i] = a;
    DE_B[i] = b;
    DE_D[i] = d;
    DE_M[i] = MDEC_NMB as int;
    DE_S[i] = MDEC_ST as int;
    DE_F[i] = DE_FR;
    DE_N = DE_N + 1;
}

function deDump() => void {
    Console.print("DMA/MDEC event ring (oldest first; total events "); printHex(DE_N as i64); Console.print(")\n");
    let n: int = DE_N;
    if (n > 256) { n = 256; }
    for (let k: int = 0; k < n; k = k + 1) {
        let i: int = (DE_N - n + k) & 255;
        Console.print("de t="); printHex(DE_T[i] as i64);
        Console.print(" a="); printHex(DE_A[i] as i64);
        Console.print(" b="); printHex(DE_B[i] as i64);
        Console.print(" d="); printHex(DE_D[i] as i64);
        Console.print(" nmb="); printHex(DE_M[i] as i64);
        Console.print(" st="); printHex(DE_S[i] as i64);
        Console.print(" fr="); printHex(DE_F[i] as i64);
        Console.print("\n");
    }
}

function dmaReset() => void {
    for (let i: int = 0; i < 7; i = i + 1) {
        DMAM[i] = 0;
        DMAB[i] = 0;
        DMAC[i] = 0;
    }
    DMADPCR = 0x07654321;
    DMADICR = 0;
    DMAMSTR = false;
    DMA1PEND = false;
    DMA1REM = 0;
}

function dmaIrqUpdate() => void {
    let en: i64 = (DMADICR >> 16) & 127;
    let fl: i64 = (DMADICR >> 24) & 127;
    let m: bool = false;
    if ((DMADICR & 32768) != 0) { m = true; }
    if ((DMADICR & 8388608) != 0 && (en & fl) != 0) { m = true; }
    if (m && !DMAMSTR) { DMA_IRQN = DMA_IRQN + 1; deEv(5, (DMADICR & 0x7FFFFFFF) as int, 0, 0); irqRaise(3); }
    DMAMSTR = m;
}

function dmaRead(a: i64) => i64 {
    if (a == 0x1F8010F0) { return DMADPCR; }
    if (a == 0x1F8010F4) {
        if (DMAMSTR) { return DMADICR | B31; }
        return DMADICR;
    }
    let n: int = ((a >> 4) & 7) as int;
    if (n > 6) { return 0; }
    let r: i64 = (a >> 2) & 3;
    if (r == 0) { return DMAM[n]; }
    if (r == 1) { return DMAB[n]; }
    if (r == 2) { return DMAC[n]; }
    return 0;
}

function dmaWords(n: int) => i64 {
    let bcr: i64 = DMAB[n];
    let sync: i64 = (DMAC[n] >> 9) & 3;
    let size: i64 = bcr & 0xFFFF;
    if (sync == 1) { return size * ((bcr >> 16) & 0xFFFF); }
    if (size == 0) { size = 65536; }
    return size;
}

function dmaWord(n: int, fromRam: bool, addr: i64) => void {
    if (n == 2) {
        if (fromRam) { gp0Write(ram32r(addr)); } else { ram32w(addr, gpuReadData()); }
    } else if (n == 3) {
        ram32w(addr, cdromDmaWord());
    } else if (n == 4) {
        if (fromRam) { spuDmaWrite(ram32r(addr)); } else { ram32w(addr, spuDmaRead()); }
    } else if (n == 1) {
        ram32w(addr, mdecReadWord());                      // MDEC output
    } else if (n == 0) {
        if (fromRam) { mdecWriteWord(ram32r(addr)); }      // MDEC input
    }
}

function dmaDone(n: int) => void {
    DMAC[n] = DMAC[n] & CLR_CHCR;
    if (((DMADICR >> (16 + n)) & 1) != 0) {
        let one: i64 = 1;
        DMADICR = DMADICR | (one << (24 + n));
    }
    dmaIrqUpdate();
}

function dmaRun(n: int) => void {
    if (n == 0) { DMA_RUN0 = DMA_RUN0 + 1; }
    if (n == 1) { DMA_RUN1 = DMA_RUN1 + 1; }
    let chcr: i64 = DMAC[n];
    let sync: i64 = (chcr >> 9) & 3;
    let step: i64 = 4;
    if ((chcr & 2) != 0) { step = 0 - 4; }
    let fromRam: bool = (chcr & 1) != 0;
    let addr: i64 = DMAM[n] & 0x1FFFFC;
    if (n != 6 && sync != 2) { deEv(1, n, addr as int, dmaWords(n) as int); } else { deEv(1, n, addr as int, 0); }
    if (n == 6) {
        // OTC: fill the ordering table backwards, each entry points at the previous word, the first one is 0xFFFFFF
        let cnt: i64 = DMAB[n] & 0xFFFF;
        if (cnt == 0) { cnt = 65536; }
        for (let i: i64 = 0; i < cnt; i = i + 1) {
            if (i == cnt - 1) { ram32w(addr, 0xFFFFFF); }
            else { ram32w(addr, (addr - 4) & 0xFFFFFF); }
            addr = (addr - 4) & 0x1FFFFC;
        }
    } else if (sync == 2) {
        // linked list (GPU): header = count << 24 | next address; 0xFFFFFF (bit 23) ends the list
        let guard: int = 0;
        let go: bool = true;
        while (go && guard < 1000000) {
            let hdr: i64 = ram32r(addr);
            let cnt: i64 = (hdr >> 24) & 255;
            for (let i: i64 = 1; i <= cnt; i = i + 1) { gp0Write(ram32r(addr + i * 4)); }
            if ((hdr & 0x800000) != 0) { go = false; }
            else { addr = hdr & 0x1FFFFC; }
            guard = guard + 1;
        }
        addr = 0xFFFFFF;
    } else {
        let words: i64 = dmaWords(n);
        if (n == 0) { MDEC_IN_DMA = true; MDEC_TAIL = false; }
        if (n == 1) { MDEC_D1W = MDEC_D1W + (words as int); }
        if (n == 3) { DMA3N = DMA3N + 1; DMA3LAST = words; cdEv(9, DMAM[3] as int, words as int, CD_DPOS); }
        if (n == 3) { dbgLine("DMA3 addr/words", addr, words); }
        for (let i: i64 = 0; i < words; i = i + 1) {
            dmaWord(n, fromRam, addr);
            addr = (addr + step) & 0x1FFFFC;
        }
        if (n == 0) { MDEC_IN_DMA = false; MDEC_TAIL = false; }
    }
    DMAM[n] = addr;
    deEv(7, n, addr as int, 0);
    dmaDone(n);
}

let DMA1WAIT: int = 0;
let DMA1_UNST_FRAMES: int = 1;   // frames a starved MDEC-out DMA waits before force-complete (was 5; must be < CD hold timeout of 2.6 frames)

function dma1Step() => void {
    if (!DMA1PEND || DMA1REM <= 0) { return; }
    let step: i64 = 4;
    if ((DMAC[1] & 2) != 0) { step = 0 - 4; }
    let addr: i64 = DMAM[1] & 0x1FFFFC;
    while (DMA1REM > 0 && mdecOutReady()) {
        ram32w(addr, mdecReadWord());
        addr = (addr + step) & 0x1FFFFC;
        DMA1REM = DMA1REM - 1;
        MDEC_D1W = MDEC_D1W + 1;
    }
    DMAM[1] = addr;
    if (DMA1REM <= 0) {
        DMA1PEND = false;
        DMA1WAIT = 0;
        deEv(7, 1, addr as int, 0);
        dmaDone(1);
    }
}

function dmaWrite(a: i64, v: i64) => void {
    if (a == 0x1F8010F0) {
        DMADPCR = v;
        return;
    }
    if (a == 0x1F8010F4) {
        let fl: i64 = (DMADICR >> 24) & 127;
        let ack: i64 = (v >> 24) & 127;
        deEv(6, (v & 0x7FFFFFFF) as int, 0, 0);
        fl = fl & (ack ^ 127);
        DMADICR = (v & 0xFFFFFF) | (fl << 24);
        dmaIrqUpdate();
        return;
    }
    let n: int = ((a >> 4) & 7) as int;
    if (n > 6) { return; }
    let r: i64 = (a >> 2) & 3;
    if (r == 0) { DMAM[n] = v & 0xFFFFFF; }
    else if (r == 1) { DMAB[n] = v; }
    else if (r == 2) {
        if (n == 6) { DMAC[n] = (v & 0x51000000) | 2; }
        else { DMAC[n] = v; }
        if ((DMAC[n] & 0x1000000) != 0 && ((DMADPCR >> (n * 4 + 3)) & 1) != 0) {
            let sync: i64 = (DMAC[n] >> 9) & 3;
            if (sync != 0 || (DMAC[n] & 0x10000000) != 0 || n == 6) {
                if (n < 2) { mdecLog("dma start ch", n as i64, DMAB[n]); mdecLog("  madr/chcr", DMAM[n], DMAC[n]); mdecLog("  mdec state", MDEC_ST as i64, 0); }
                if (n == 1) {
                    DMA_RUN1 = DMA_RUN1 + 1;
                    DMA1PEND = true;
                    DMA1REM = dmaWords(1);
                    DMA1WAIT = 0;
                    deEv(1, 1, (DMAM[1] & 0x1FFFFC) as int, DMA1REM as int);
                    if (!mdecOutReady()) { deEv(2, 1, DMAM[1] as int, DMA1REM as int); mdecLog("dma1 pending", 0, 0); }
                    dma1Step();
                } else {
                    if (n == 0) { deEv(1, 0, (DMAM[0] & 0x1FFFFC) as int, dmaWords(0) as int); }
                    dmaRun(n);
                }
            }
        }
    }
}

// called from ps1Devices: drains an armed MDEC-out transfer incrementally as the decoder holds data
function dmaMdecPoll() => void {
    if (DMA1PEND && mdecOutReady()) {
        dma1Step();
    }
}

// once per frame: an MDEC-out transfer that has waited for decoder data for DMA1_UNST_FRAMES frames never gets it (the frame ran dry, the decoder is idle).
// Complete it (the missing words read as 0 = black) so the game does not wait forever for the DMA1 interrupt.
function dmaMdecFrame() => void {
    if ((DE_FR % 60) == 0 && DE_FR < 1800) {
        Console.print("PCSAMPLE fr="); printHex(DE_FR as i64);
        Console.print(" pc="); printHex(PCUR);
        Console.print(" istat="); printHex(ISTAT);
        Console.print(" imask="); printHex(IMASK);
        Console.print("\n");
    }

    DE_FR = DE_FR + 1;
    if (DMA1PEND) {
        DMA1WAIT = DMA1WAIT + 1;
        if (DMA1WAIT >= DMA1_UNST_FRAMES) {
            DMA_UNST = DMA_UNST + 1;
            deEv(4, 1, DMA1REM as int, 0);
            mdecLog("dma1 UNSTUCK (no data came)", MDEC_ST as i64, DMA1REM);
            let step: i64 = 4;
            if ((DMAC[1] & 2) != 0) { step = 0 - 4; }
            let addr: i64 = DMAM[1] & 0x1FFFFC;
            while (DMA1REM > 0) {
                ram32w(addr, mdecReadWord());
                addr = (addr + step) & 0x1FFFFC;
                DMA1REM = DMA1REM - 1;
                MDEC_D1W = MDEC_D1W + 1;
            }
            DMAM[1] = addr;
            DMA1PEND = false;
            DMA1WAIT = 0;
            deEv(7, 1, addr as int, 0);
            dmaDone(1);
        }
    } else {
        DMA1WAIT = 0;
    }
}