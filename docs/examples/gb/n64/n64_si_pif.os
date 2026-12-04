// n64/n64_si_pif.os  Serial Interface (base 0x04800000) + PIF joybus HLE. The PIF is never emulated: we only parse the command block the game DMAs in.
// SI regs: 00 DRAM_ADDR | 04 PIF_ADDR_RD64B (start PIF -> RDRAM DMA) | 10 PIF_ADDR_WR64B (start RDRAM -> PIF DMA) | 18 STATUS (write = ack interrupt)
// PIF RAM block (64 bytes): per channel `tx rx cmd tx-data...  rx-data...`; tx = 0 skip channel, 0xFE end of list, 0xFF padding. Channels 0-3 controllers, 4 = EEPROM.
// Buttons (N64_BTN bit index): 15 A, 14 B, 13 Z, 12 Start, 11 D-Up, 10 D-Down, 9 D-Left, 8 D-Right, 5 L, 4 R, 3 C-Up, 2 C-Down, 1 C-Left, 0 C-Right.
// DONE: controller 1 (status + buttons + stick), EEPROM status/read/write, "no device" for the other channels.
// SESSION 3: Controller Pak commands 0x02 (read 32 bytes) / 0x03 (write 32 bytes) answered as "NO PAK INSERTED":
//   info status byte = 0 (bit 0 = pak present, bit 1 = pak pulled, bit 2 = address CRC error), read data = 0, and the
//   data CRC is returned INVERTED. libultra (__osContRamRead/Write) sees the CRC mismatch, re-reads the status, finds no pak
//   and returns PFS_ERR_NOPACK, so osPfsInit / osMotorInit (OoT probes the Rumble Pak) give up cleanly.
// TODO: real Controller Pak (32 KB memory pak) and Rumble Pak (set N64_PAK = 1 / 2 and implement), CIC challenge bytes, reset (0xFF) on other channels.

let N64_BTN: int = 0;
let N64_STICK_X: int = 0;                    // -80..80
let N64_STICK_Y: int = 0;
let SI_DRAM: i64 = 0;
let N64_PAK: int = 0;                        // 0 = none (only mode implemented)
let PIF_NPAK: int = 0;                       // pak commands seen (diag)

// Controller Pak data CRC (poly 0x85) over 32 bytes of PIF RAM starting at off.
function pifDataCrc(off: int) => int {
    let crc: int = 0;
    for (let i: int = 0; i <= 32; i = i + 1) {
        let b: int = 0;
        if (i < 32) { b = N64_PIFRAM[off + i] as int; }
        for (let bit: int = 7; bit >= 0; bit = bit - 1) {
            let top: bool = (crc & 128) != 0;
            crc = ((crc << 1) | ((b >> bit) & 1)) & 255;
            if (top) { crc = crc ^ 133; }
        }
    }
    return crc;
}

function pifProcess() => void {
    let i: int = 0;
    let ch: int = 0;
    let go: bool = true;
    while (go && i < 62) {
        let t: int = N64_PIFRAM[i];
        if (t == 254) { go = false; }
        else if (t == 0) { ch = ch + 1; i = i + 1; }
        else if (t == 255 || t == 253) { i = i + 1; }
        else {
            let tx: int = t & 63;
            let rx: int = N64_PIFRAM[i + 1] & 63;
            let cmd: int = N64_PIFRAM[i + 2];
            let r: int = i + 2 + tx;                 // first reply byte
            if (ch == 0) {                           // controller 1
                if (cmd == 0 || cmd == 255) {        // info: standard controller, no pak
                    N64_PIFRAM[r] = 5 as u8;
                    N64_PIFRAM[r + 1] = 0 as u8;
                    N64_PIFRAM[r + 2] = 0 as u8;     // no pak inserted (was 2 = "pak pulled")
                } else if (cmd == 1) {               // read buttons + stick
                    N64_PIFRAM[r] = ((N64_BTN >> 8) & 255) as u8;
                    N64_PIFRAM[r + 1] = (N64_BTN & 255) as u8;
                    N64_PIFRAM[r + 2] = (N64_STICK_X & 255) as u8;
                    N64_PIFRAM[r + 3] = (N64_STICK_Y & 255) as u8;
                } else if (cmd == 2) {               // pak read: tx 3 (cmd addrHi addrLo), rx 33 (32 data + crc)
                    PIF_NPAK = PIF_NPAK + 1;
                    if (r + 33 <= 64) {
                        for (let k: int = 0; k < 32; k = k + 1) { N64_PIFRAM[r + k] = 0 as u8; }
                        N64_PIFRAM[r + 32] = ((pifDataCrc(r) ^ 255) & 255) as u8;   // inverted = no pak
                    }
                } else if (cmd == 3) {               // pak write: tx 35 (cmd addr2 data32), rx 1 (crc)
                    PIF_NPAK = PIF_NPAK + 1;
                    if (r < 64 && i + 5 + 32 <= 64) {
                        N64_PIFRAM[r] = ((pifDataCrc(i + 5) ^ 255) & 255) as u8;   // inverted = no pak
                    }
                } else {
                    n64TodoHex("joybus command on controller 1 (n64/n64_si_pif.os):", cmd as i64);
                }
            } else if (ch < 4) {
                N64_PIFRAM[i + 1] = (N64_PIFRAM[i + 1] | 128) as u8;     // no device on this port
            } else if (ch == 4) {                    // EEPROM
                if (N64_SAVE_TYPE == 0 && (cmd == 0 || cmd == 255 || cmd == 4 || cmd == 5)) {
                    N64_SAVE_TYPE = 1;               // guess: a game that talks to the EEPROM has one (4 Kbit; a 16 Kbit game is told apart by hand: N64_SAVE_TYPE = 2)
                    n64Note(4, "save type guessed: EEPROM 4 Kbit (set N64_SAVE_TYPE = 2 in n64/n64_save.os for 16 Kbit games)");
                }
                if (N64_SAVE_TYPE == 1 || N64_SAVE_TYPE == 2) {
                    if (cmd == 0 || cmd == 255) {
                        N64_PIFRAM[r] = 0 as u8;
                        if (N64_SAVE_TYPE == 1) { N64_PIFRAM[r + 1] = 128 as u8; } else { N64_PIFRAM[r + 1] = 192 as u8; }
                        N64_PIFRAM[r + 2] = 0 as u8;
                    } else if (cmd == 4) {           // read one 8 byte block
                        let blk: int = N64_PIFRAM[i + 3] as int;
                        for (let k: int = 0; k < 8; k = k + 1) { N64_PIFRAM[r + k] = N64_EEPROM[(blk * 8 + k) & 2047]; }
                    } else if (cmd == 5) {           // write one 8 byte block
                        let blk: int = N64_PIFRAM[i + 3] as int;
                        for (let k: int = 0; k < 8; k = k + 1) { N64_EEPROM[(blk * 8 + k) & 2047] = N64_PIFRAM[i + 4 + k]; }
                        N64_PIFRAM[r] = 0 as u8;
                        N64_SAVE_DIRTY = true;
                    }
                } else {
                    N64_PIFRAM[i + 1] = (N64_PIFRAM[i + 1] | 128) as u8;
                }
            }
            ch = ch + 1;
            i = i + 2 + tx + rx;
        }
    }
    N64_PIFRAM[63] = 0 as u8;                        // command byte: done
}

function siDmaFromPif() => void {                    // PIF RAM -> RDRAM
    let d: int = (SI_DRAM & 16777215) as int;
    for (let i: int = 0; i < 64; i = i + 1) {
        if (d + i >= 0 && d + i < N64_RDRAM_SIZE) { N64_RDRAM[d + i] = N64_PIFRAM[i]; }
    }
    miRaise(MI_SI);
}

function siDmaToPif() => void {                      // RDRAM -> PIF RAM, then the PIF executes the commands
    let d: int = (SI_DRAM & 16777215) as int;
    for (let i: int = 0; i < 64; i = i + 1) {
        if (d + i >= 0 && d + i < N64_RDRAM_SIZE) { N64_PIFRAM[i] = N64_RDRAM[d + i]; }
    }
    pifProcess();
    miRaise(MI_SI);
}

function siRead(off: int) => i64 {
    if (off == 0) { return SI_DRAM; }
    if (off == 24) { if (miPending()) { return 4096; } return 0; }   // STATUS bit 12 = interrupt pending
    return 0;
}

function siWrite(off: int, v: i64) => void {
    if (off == 0) { SI_DRAM = v & 16777214; }
    else if (off == 4) { siDmaFromPif(); }
    else if (off == 16) { siDmaToPif(); }
    else if (off == 24) { miClear(MI_SI); }
}
