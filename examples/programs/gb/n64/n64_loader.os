// n64/n64_loader.os  ROM loading and the HLE boot (replaces the PIF ROM + IPL3 boot code).
// What the real boot does, and what we do instead:
//   PIF ROM: copies ROM[0..0xFFF] into RSP DMEM and jumps to 0xA4000040 (IPL3). -> we copy it (so DMEM looks right) and skip IPL3.
//   IPL3: initialises RDRAM, copies 1 MB of ROM from 0x1000 to the entry point in the header (ROM word at 0x08) and jumps there. -> we do exactly that copy.
// TODO: CIC detection (6101/6102/6103/6105/6106): checksum ROM[0x40..0xFFF] and pick the seed (0x3F 6102 default, 0x78 6103, 0x91 6105, 0x85 6106);
//   6103 / 6106 headers need entry - 0x100000 / - 0x200000; 6105 games read a challenge from PIF RAM at 0x1FC007C4 (some check it).

function n64Reset() => void {
    for (let i: int = 0; i < N64_RDRAM_SIZE; i = i + 1) { N64_RDRAM[i] = 0 as u8; }
    for (let i: int = 0; i < 4096; i = i + 1) { N64_DMEM[i] = 0 as u8; N64_IMEM[i] = 0 as u8; }
    for (let i: int = 0; i < 64; i = i + 1) { N64_PIFRAM[i] = 0 as u8; }
    for (let i: int = 0; i < 32; i = i + 1) { N64_GPR[i] = 0; N64_C0[i] = 0; N64_FPR[i] = 0; }
    for (let i: int = 0; i < 64; i = i + 1) { N64_NOTED[i] = 0 as u8; RDP_W0[i] = 0; RDP_W1[i] = 0; }
    for (let i: int = 0; i < 16; i = i + 1) { N64_VI[i] = 0; GFX_SEG[i] = 0; PI_REGS[i] = 0; }
    N64_HI = 0; N64_LO = 0; N64_PC = 0; N64_NPC = 0; N64_CURPC = 0;
    N64_LLBIT = false; N64_NEXTDELAY = false; N64_INDELAY = false;
    N64_CYC = 0; N64_FCYC = 0; N64_FRAMES = 0; N64_HALT = false; N64_FAULT = 0;
    for (let i: int = 0; i < 32; i = i + 1) { TLB_MASK[i] = 0; TLB_HI[i] = 0; TLB_LO0[i] = 0; TLB_LO1[i] = 0; }
    let one: i64 = 1;
    N64_SIGN = one << 63;
    N64_FCR31 = 0;
    MI_MODE = 0; MI_INTR = 0; MI_MASK = 0;
    SP_STATUS = 1; SP_MEMADDR = 0; SP_DRAMADDR = 0; SP_RDLEN = 0; SP_WRLEN = 0; SP_SEMA = 0; SP_PCREG = 0;
    AI_QN = 0; AI_ADDR = 0; AI_LEN = 0;
    PI_DRAM = 0; PI_CART = 0; SI_DRAM = 0;
    N64_BTN = 0; N64_STICK_X = 0; N64_STICK_Y = 0;
    for (let i: int = 0; i < 2048; i = i + 1) { N64_EEPROM[i] = 0 as u8; }
    for (let i: int = 0; i < 32768; i = i + 1) { N64_SRAM[i] = 0 as u8; }
    for (let i: int = 0; i < 131072; i = i + 1) { N64_FLASH[i] = 0 as u8; }
    N64_SAVE_TYPE = 0; N64_SAVE_DIRTY = false;
    RDP_CI_ADDR = 0; RDP_CI_SIZE = 2; RDP_CI_WIDTH = 320; RDP_FILL = 0; RDP_CYCLE = 0;
    RDP_SX0 = 0; RDP_SY0 = 0; RDP_SX1 = 320; RDP_SY1 = 240;
    GFX_SP = 0; GFX_UC = 1;
    for (let i: int = 0; i < 1228800; i = i + 1) { N64_FB[i] = 0 as u8; }
    N64_FBW = 320; N64_FBH = 240;
}

// Reads the file into N64_ROM and converts it to big-endian (.z64) byte order in place.
function n64LoadRomFile(path: char*) => bool {
    let f: IO.File;
    if (!f.open(path, IO.MODE_READ)) { Console.println("n64: cannot open the ROM file"); return false; }
    let sz: i64 = f.size();
    if (sz < 4096 || sz > (N64_ROM_MAX as i64)) {
        f.close();
        Console.println("n64: ROM too small, or bigger than N64_ROM_MAX (n64/n64_mem.os)");
        return false;
    }
    f.readBytes(N64_ROM as void*, sz as u64);
    f.close();
    N64_ROMLEN = sz as int;
    let b0: int = N64_ROM[0];
    let b1: int = N64_ROM[1];
    if (b0 == 0x80 && b1 == 0x37) {
        // .z64: already big-endian
    } else if (b0 == 0x37 && b1 == 0x80) {              // .v64: 16 bit byte-swapped
        for (let i: int = 0; i + 1 < N64_ROMLEN; i = i + 2) {
            let t: u8 = N64_ROM[i];
            N64_ROM[i] = N64_ROM[i + 1];
            N64_ROM[i + 1] = t;
        }
    } else if (b0 == 0x40 && b1 == 0x12) {              // .n64: 32 bit little-endian words
        for (let i: int = 0; i + 3 < N64_ROMLEN; i = i + 4) {
            let t0: u8 = N64_ROM[i];
            let t1: u8 = N64_ROM[i + 1];
            N64_ROM[i] = N64_ROM[i + 3];
            N64_ROM[i + 1] = N64_ROM[i + 2];
            N64_ROM[i + 2] = t1;
            N64_ROM[i + 3] = t0;
        }
    } else {
        Console.println("n64: not an N64 ROM (header magic 80 37 12 40 not found in any byte order)");
        return false;
    }
    return true;
}

// Leaves the CPU where IPL3 would: registers set, boot code copied, PC at the game's entry point.
function n64HleBoot() => void {
    for (let i: int = 0; i < 4096; i = i + 1) { N64_DMEM[i] = N64_ROM[i]; }
    let entry: i64 = n64Be32(N64_ROM, 8);
    let phys: int = (entry & 536870911) as int;
    let n: int = 1048576;
    if (N64_ROMLEN - 4096 < n) { n = N64_ROMLEN - 4096; }
    for (let i: int = 0; i < n; i = i + 1) {
        if (phys + i < N64_RDRAM_SIZE) { N64_RDRAM[phys + i] = N64_ROM[4096 + i]; }
    }
    let seed: i64 = 0x3F;                                // CIC 6102 (TODO detect)
    saveDetect();
    // libultra reads these from the start of RDRAM (osTvType, osRomBase, osResetType, osCicId, osVersion, osMemSize)
    n64Put32(N64_RDRAM, 0x300, 1);                       // NTSC
    n64Put32(N64_RDRAM, 0x304, 0);                       // cartridge boot
    n64Put32(N64_RDRAM, 0x308, 2952790016);              // 0xB0000000
    n64Put32(N64_RDRAM, 0x30C, 0);                       // cold reset
    n64Put32(N64_RDRAM, 0x310, 2);                       // CIC id
    n64Put32(N64_RDRAM, 0x314, 0);
    n64Put32(N64_RDRAM, 0x318, N64_RDRAM_SIZE as i64);
    N64_GPR[11] = n64Sx32(2751463488);                   // t3 = 0xA4000040
    N64_GPR[20] = 1;                                     // s4 = TV type
    N64_GPR[21] = 0;                                     // s5 = reset type
    N64_GPR[22] = seed;                                  // s6 = CIC seed
    N64_GPR[23] = 1;                                     // s7 = version
    N64_GPR[29] = n64Sx32(2751471600);                   // sp = 0xA4001FF0
    N64_GPR[31] = n64Sx32(2751468884);                   // ra = 0xA4001554
    N64_C0[C0_STATUS] = 0x34000000;
    N64_C0[C0_CONFIG] = 0x7006E463;
    N64_C0[C0_PRID] = 0x0B22;
    N64_C0[C0_COUNT] = 0;
    N64_C0[C0_RANDOM] = 31;
    N64_C0[C0_WIRED] = 0;
    N64_C0[C0_COMPARE] = 0;
    N64_PC = n64Sx32(entry);
    N64_NPC = N64_PC + 4;
    MI_MASK = 0;
}
