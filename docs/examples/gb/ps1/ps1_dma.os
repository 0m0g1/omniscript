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

function dmaReset() => void {
    for (let i: int = 0; i < 7; i = i + 1) {
        DMAM[i] = 0;
        DMAB[i] = 0;
        DMAC[i] = 0;
    }
    DMADPCR = 0x07654321;
    DMADICR = 0;
    DMAMSTR = false;
}

function dmaIrqUpdate() => void {
    let en: i64 = (DMADICR >> 16) & 127;
    let fl: i64 = (DMADICR >> 24) & 127;
    let m: bool = false;
    if ((DMADICR & 32768) != 0) { m = true; }
    if ((DMADICR & 8388608) != 0 && (en & fl) != 0) { m = true; }
    if (m && !DMAMSTR) { irqRaise(3); }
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
        ram32w(addr, 0);                                   // MDEC output: no decoder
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
    let chcr: i64 = DMAC[n];
    let sync: i64 = (chcr >> 9) & 3;
    let step: i64 = 4;
    if ((chcr & 2) != 0) { step = 0 - 4; }
    let fromRam: bool = (chcr & 1) != 0;
    let addr: i64 = DMAM[n] & 0x1FFFFC;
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
        for (let i: i64 = 0; i < words; i = i + 1) {
            dmaWord(n, fromRam, addr);
            addr = (addr + step) & 0x1FFFFC;
        }
    }
    DMAM[n] = addr;
    dmaDone(n);
}

function dmaWrite(a: i64, v: i64) => void {
    if (a == 0x1F8010F0) {
        DMADPCR = v;
        return;
    }
    if (a == 0x1F8010F4) {
        let fl: i64 = (DMADICR >> 24) & 127;
        let ack: i64 = (v >> 24) & 127;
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
            if (sync != 0 || (DMAC[n] & 0x10000000) != 0 || n == 6) { dmaRun(n); }
        }
    }
}
