// n64/n64_pi.os  Peripheral Interface (base 0x04600000): cartridge <-> RDRAM DMA.
// Regs: 00 DRAM_ADDR | 04 CART_ADDR | 08 RD_LEN (RDRAM -> cart, used for saves) | 0C WR_LEN (cart -> RDRAM, the usual one) | 10 STATUS | 14.. timing regs (stored only)
// DMA completes instantly here and raises the PI interrupt at once (real hardware takes time; if a game breaks on that, delay the raise by a few thousand cycles).

let PI_DRAM: i64 = 0;
let PI_CART: i64 = 0;
let PI_REGS: i64[16];

function piDmaFromCart(len: int) => void {
    let dram: int = (PI_DRAM & 16777215) as int;
    let cart: i64 = PI_CART & N64_M32;
    if (cart >= 268435456 && cart < 536870912) {                // 0x10000000 .. 0x1FFFFFFF: ROM
        let ro: int = (cart - 268435456) as int;
        for (let i: int = 0; i < len; i = i + 1) {
            let d: int = dram + i;
            if (d >= 0 && d < N64_RDRAM_SIZE) {
                if (ro + i < N64_ROMLEN) { N64_RDRAM[d] = N64_ROM[ro + i]; } else { N64_RDRAM[d] = 0 as u8; }
            }
        }
    } else if (cart >= 134217728 && cart < 268435456) {         // 0x08000000 .. 0x0FFFFFFF: SRAM / FlashRAM
        saveDmaToRam(dram, (cart - 134217728) as int, len);
    } else {
        n64TodoHex("PI DMA from an unknown cart address", cart);
    }
}

function piDmaToCart(len: int) => void {
    let cart: i64 = PI_CART & N64_M32;
    if (cart >= 134217728 && cart < 268435456) {
        saveDmaFromRam((PI_DRAM & 16777215) as int, (cart - 134217728) as int, len);
    } else {
        n64TodoHex("PI DMA to a non-save cart address", cart);
    }
}

function piRead(off: int) => i64 {
    if (off == 0) { return PI_DRAM; }
    if (off == 4) { return PI_CART; }
    if (off == 16) { return 0; }                        // STATUS: not busy
    if (off >= 20 && off < 64) { return PI_REGS[off >> 2]; }
    return 0;
}

function piWrite(off: int, v: i64) => void {
    if (off == 0) { PI_DRAM = v & 16777214; }
    else if (off == 4) { PI_CART = v & 4294967294; }
    else if (off == 8) { piDmaToCart(((v & 16777215) + 1) as int); miRaise(MI_PI); }
    else if (off == 12) { piDmaFromCart(((v & 16777215) + 1) as int); miRaise(MI_PI); }
    else if (off == 16) { if ((v & 2) != 0) { miClear(MI_PI); } }
    else if (off >= 20 && off < 64) { PI_REGS[off >> 2] = v & 255; }
}
