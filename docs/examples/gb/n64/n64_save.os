// n64/n64_save.os  Cartridge save memory. The ROM header does NOT say which type a game uses, so N64_SAVE_TYPE must be set per game.
//   0 none | 1 EEPROM 4 Kbit (512 B) | 2 EEPROM 16 Kbit (2 KB) | 3 SRAM 256 Kbit (32 KB, on the PI bus at 0x08000000) | 4 FlashRAM 1 Mbit (128 KB)
// DONE: SRAM through PI DMA and direct reads, EEPROM storage (the PIF commands are in n64_si_pif.os).
// TODO: saveDetect (hash of the ROM header/first KB -> type table; or let emu.os pass the type from a settings line), FlashRAM command state machine
//   (status read 0xE1000000, erase, program, 128 KB array), and persisting to disk: copy how emu.os writes GBA saves (IO.File with IO.MODE_WRITE,
//   f.writeBytes: ask for `--doc-show standard/1/IO.os` if the exact name is unsure) and call it from emu.os's flushSave for kind 4.

let N64_SAVE_TYPE: int = 0;
let N64_SRAM: u8[32768];
let N64_EEPROM: u8[2048];
let N64_FLASH: u8[131072];
let N64_SAVE_DIRTY: bool = false;

function saveDetect() => void {
    // TODO: pick N64_SAVE_TYPE from the ROM (e.g. checksum at header 0x10..0x17 -> table). For now set it by hand, e.g. N64_SAVE_TYPE = 1 for most early Nintendo games.
    N64_SAVE_TYPE = 0;
}

// Guess: a DMA to or from the save area means the cart has SRAM (FlashRAM carts need N64_SAVE_TYPE = 4 set by hand; see TODO above).
function saveGuessSram() => void {
    if (N64_SAVE_TYPE != 3 && N64_SAVE_TYPE != 4) {
        N64_SAVE_TYPE = 3;
        n64Note(3, "save type guessed: SRAM (set N64_SAVE_TYPE = 4 in n64/n64_save.os for FlashRAM games)");
    }
}

function saveDmaToRam(dram: int, off: int, len: int) => void {
    saveGuessSram();
    if (N64_SAVE_TYPE == 3) {
        for (let i: int = 0; i < len; i = i + 1) {
            let d: int = dram + i;
            if (d >= 0 && d < N64_RDRAM_SIZE) { N64_RDRAM[d] = N64_SRAM[(off + i) & 32767]; }
        }
    } else if (N64_SAVE_TYPE == 4) {
        n64Todo("FlashRAM read DMA (n64/n64_save.os): implement the flash state machine");
    } else {
        n64Todo("PI DMA from the save area but N64_SAVE_TYPE is 0 (set it in saveDetect, n64/n64_save.os)");
    }
}

function saveDmaFromRam(dram: int, off: int, len: int) => void {
    saveGuessSram();
    if (N64_SAVE_TYPE == 3) {
        for (let i: int = 0; i < len; i = i + 1) {
            let d: int = dram + i;
            if (d >= 0 && d < N64_RDRAM_SIZE) { N64_SRAM[(off + i) & 32767] = N64_RDRAM[d]; }
        }
        N64_SAVE_DIRTY = true;
    } else if (N64_SAVE_TYPE == 4) {
        n64Todo("FlashRAM write DMA (n64/n64_save.os)");
    } else {
        n64Todo("PI DMA to the save area but N64_SAVE_TYPE is 0 (set it in saveDetect, n64/n64_save.os)");
    }
}

function saveRead32(p: i64) => i64 {                    // CPU read of 0x08000000..0x0FFFFFFF
    if (N64_SAVE_TYPE == 3) { return n64Be32(N64_SRAM, ((p - 134217728) & 32764) as int); }
    if (N64_SAVE_TYPE == 4) { return 0; }               // TODO: flash status register
    return 0;
}

function saveWrite32(p: i64, v: i64) => void {
    if (N64_SAVE_TYPE == 3) { n64Put32(N64_SRAM, ((p - 134217728) & 32764) as int, v); N64_SAVE_DIRTY = true; }
    else if (N64_SAVE_TYPE == 4) { n64Todo("FlashRAM command write (n64/n64_save.os saveWrite32)"); }
}
