// n64/n64_bus.os  Physical memory map. busReadN / busWriteN take a PHYSICAL address (n64Translate already ran).
//   0x00000000 RDRAM (8 MB) | 0x03F00000 RDRAM regs (stub) | 0x04000000 RSP DMEM | 0x04001000 RSP IMEM | 0x04040000 SP regs | 0x04080000 SP_PC
//   0x04100000 DPC regs (stub: HLE does not use RDP command lists) | 0x04300000 MI | 0x04400000 VI | 0x04500000 AI | 0x04600000 PI
//   0x04700000 RI (stub) | 0x04800000 SI | 0x08000000 save (SRAM/Flash) | 0x10000000 cartridge ROM | 0x1FC007C0 PIF RAM
// Registers only support 32 bit access; 8/16 bit reads are derived from the word, 8/16 bit writes to them stop with a TODO.

function busRead32(p: i64) => i64 {
    if (p < 8388608) { return n64Be32(N64_RDRAM, p as int); }
    if (p < 0x04000000) { return 0; }                                   // unused RDRAM space + RDRAM registers
    if (p < 0x04001000) { return n64Be32(N64_DMEM, (p & 4095) as int); }
    if (p < 0x04002000) { return n64Be32(N64_IMEM, (p & 4095) as int); }
    if (p < 0x04040000) { return 0; }
    if (p < 0x04100000) { return spRead((p - 0x04040000) as int); }
    if (p < 0x04300000) { return 0; }                                   // DPC / DPS: TODO(if you ever execute RDP command lists from RDRAM)
    if (p < 0x04400000) { return miRead((p & 255) as int); }
    if (p < 0x04500000) { return viRead((p & 255) as int); }
    if (p < 0x04600000) { return aiRead((p & 255) as int); }
    if (p < 0x04700000) { return piRead((p & 255) as int); }
    if (p < 0x04800000) { return 0; }                                   // RI
    if (p < 0x04900000) { return siRead((p & 255) as int); }
    if (p < 0x08000000) { return 0; }
    if (p < 0x10000000) { return saveRead32(p); }
    if (p < 0x1FC00000) {
        let o: int = (p - 0x10000000) as int;
        if (o + 4 <= N64_ROMLEN) { return n64Be32(N64_ROM, o); }
        return 0;
    }
    if (p >= 0x1FC007C0 && p < 0x1FC00800) { return n64Be32(N64_PIFRAM, (p - 0x1FC007C0) as int); }
    return 0;
}


function busRead8(p: i64) => i64 {
    if (p < 8388608) { return N64_RDRAM[p as int]; }
    if (p >= 0x04000000 && p < 0x04001000) { return N64_DMEM[(p & 4095) as int]; }
    if (p >= 0x04001000 && p < 0x04002000) { return N64_IMEM[(p & 4095) as int]; }
    if (p >= 0x10000000 && p < 0x1FC00000) {
        let o: int = (p - 0x10000000) as int;
        if (o < N64_ROMLEN) { return N64_ROM[o]; }
        return 0;
    }
    if (p >= 0x1FC007C0 && p < 0x1FC00800) { return N64_PIFRAM[(p - 0x1FC007C0) as int]; }
    let w: i64 = busRead32((p >> 2) << 2);
    let sh: int = (3 - (p & 3) as int) * 8;
    return (w >> sh) & 255;
}

function busRead16(p: i64) => i64 {
    if (p < 8388607) { return n64Be16(N64_RDRAM, p as int); }
    if (p >= 0x10000000 && p < 0x1FC00000) {
        let o: int = (p - 0x10000000) as int;
        if (o + 2 <= N64_ROMLEN) { return n64Be16(N64_ROM, o); }
        return 0;
    }
    let w: i64 = busRead32((p >> 2) << 2);
    if ((p & 2) == 0) { return (w >> 16) & 65535; }
    return w & 65535;
}

function busRead64(p: i64) => i64 {
    let hi: i64 = busRead32(p);
    let lo: i64 = busRead32(p + 4);
    return (hi << 32) | (lo & N64_M32);
}

function busWrite32(p: i64, v: i64) => void {
    if (p < 8388608) { n64Put32(N64_RDRAM, p as int, v); return; }
    if (p < 0x04000000) { return; }                                     // RDRAM registers: ignored (IPL3 skipped)
    if (p < 0x04001000) { n64Put32(N64_DMEM, (p & 4095) as int, v); return; }
    if (p < 0x04002000) { n64Put32(N64_IMEM, (p & 4095) as int, v); return; }
    if (p < 0x04040000) { return; }
    if (p < 0x04100000) { spWrite((p - 0x04040000) as int, v & N64_M32); return; }
    if (p < 0x04300000) { return; }                                     // DPC / DPS
    if (p < 0x04400000) { miWrite((p & 255) as int, v & N64_M32); return; }
    if (p < 0x04500000) { viWrite((p & 255) as int, v & N64_M32); return; }
    if (p < 0x04600000) { aiWrite((p & 255) as int, v & N64_M32); return; }
    if (p < 0x04700000) { piWrite((p & 255) as int, v & N64_M32); return; }
    if (p < 0x04800000) { return; }                                     // RI
    if (p < 0x04900000) { siWrite((p & 255) as int, v & N64_M32); return; }
    if (p < 0x08000000) { return; }
    if (p < 0x10000000) { saveWrite32(p, v); return; }
    if (p >= 0x1FC007C0 && p < 0x1FC00800) { n64Put32(N64_PIFRAM, (p - 0x1FC007C0) as int, v); return; }
    // writes to cartridge ROM are ignored
}

function busWrite16(p: i64, v: i64) => void {
    if (p < 8388607) { n64Put16(N64_RDRAM, p as int, v); return; }
    if (p >= 0x04000000 && p < 0x04001000) { n64Put16(N64_DMEM, (p & 4095) as int, v); return; }
    if (p >= 0x04001000 && p < 0x04002000) { n64Put16(N64_IMEM, (p & 4095) as int, v); return; }
    if (p >= 0x10000000 && p < 0x1FC00000) { return; }
    n64TodoHex("16 bit write to a hardware register / unmapped address", p);
}

function busWrite8(p: i64, v: i64) => void {
    if (p < 8388608) { N64_RDRAM[p as int] = (v & 255) as u8; return; }
    if (p >= 0x04000000 && p < 0x04001000) { N64_DMEM[(p & 4095) as int] = (v & 255) as u8; return; }
    if (p >= 0x04001000 && p < 0x04002000) { N64_IMEM[(p & 4095) as int] = (v & 255) as u8; return; }
    if (p >= 0x1FC007C0 && p < 0x1FC00800) { N64_PIFRAM[(p - 0x1FC007C0) as int] = (v & 255) as u8; return; }
    if (p >= 0x10000000 && p < 0x1FC00000) { return; }
    n64TodoHex("8 bit write to a hardware register / unmapped address", p);
}

function busWrite64(p: i64, v: i64) => void {
    busWrite32(p, (v >> 32) & N64_M32);
    busWrite32(p + 4, v & N64_M32);
}
