// ps1/ps1_spu.os  SPU register file + 512 KB sound RAM (no synthesis). Enough for the BIOS and for DMA uploads.
// Register index = (addr - 0x1F801C00) >> 1.  SPUCNT 0x1F801DAA, SPUSTAT 0x1F801DAE, transfer addr 0x1F801DA6, data FIFO 0x1F801DA8.

let SPU_REG: u16[256];
let SPU_RAM: u16[262144];
let SPU_TADDR: i64 = 0;          // halfword index into SPU_RAM

function spuReset() => void {
    for (let i: int = 0; i < 256; i = i + 1) { SPU_REG[i] = 0 as u16; }
    SPU_TADDR = 0;
}

// SPUSTAT: low 6 bits mirror SPUCNT, bit 10 (busy) stays 0 = ready, bits 7..9 = DMA request flags
function spuStat() => i64 {
    let c: i64 = SPU_REG[213] as i64;
    let s: i64 = c & 0x3F;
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

function spuWrite(a: i64, v: i64) => void {
    let vv: i64 = v & 0xFFFF;
    let i: int = (((a - 0x1F801C00) >> 1) & 255) as int;
    SPU_REG[i] = vv as u16;
    if (a == 0x1F801DA6) { SPU_TADDR = vv * 4; }
    else if (a == 0x1F801DA8) {
        SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] = vv as u16;
        SPU_TADDR = SPU_TADDR + 1;
    }
}

// DMA channel 4: one 32-bit word = two halfwords
function spuDmaWrite(w: i64) => void {
    SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] = (w & 0xFFFF) as u16;
    SPU_RAM[((SPU_TADDR + 1) & 0x3FFFF) as int] = ((w >> 16) & 0xFFFF) as u16;
    SPU_TADDR = SPU_TADDR + 2;
}

function spuDmaRead() => i64 {
    let lo: i64 = SPU_RAM[(SPU_TADDR & 0x3FFFF) as int] as i64;
    let hi: i64 = SPU_RAM[((SPU_TADDR + 1) & 0x3FFFF) as int] as i64;
    SPU_TADDR = SPU_TADDR + 2;
    return lo | (hi << 16);
}

function spuStep(cyc: i64) => void {
}
