// n64/n64_state.os  Save states (one flat buffer, like ps1StatePtr / ps1SaveState) and the battery-save blob.
// State = magic + ROM checksum + every piece of core state (CPU, COP0/1, TLB, MI, SP, VI, AI, PI, SI, RDP, display-list segments, save memory) + RDRAM (8 MB) + DMEM/IMEM/PIF RAM.
// ONE function (n64StateBody) both writes and reads: stV(x) stores x when saving and returns the value read when loading, so the two directions can never drift apart.
// When you add state to any file, add it to n64StateBody too (and bump N64_STATE_MAGIC so old files are refused instead of misread).
// Input state (N64_BTN, stick) is deliberately NOT saved.
// TODO: the RDRAM block is 8 MB per state; run-length encode zeros if the files get annoying.

const N64_STATE_CAP: int = 8650752;
const N64_STATE_MAGIC: i64 = 1313412100;     // bump when the layout changes
let N64_ST: u8[8650752];
let N64_STP: int = 0;
let N64_STOK: bool = true;
let N64_STSAVING: bool = true;

function stPut(v: i64) => void {
    if (N64_STP + 8 > N64_STATE_CAP) { N64_STOK = false; return; }
    for (let i: int = 0; i < 8; i = i + 1) { N64_ST[N64_STP + i] = ((v >> (i * 8)) & 255) as u8; }
    N64_STP = N64_STP + 8;
}

function stGet() => i64 {
    if (N64_STP + 8 > N64_STATE_CAP) { N64_STOK = false; return 0; }
    let v: i64 = 0;
    for (let i: int = 0; i < 8; i = i + 1) {
        let b: i64 = N64_ST[N64_STP + i];
        v = v | (b << (i * 8));
    }
    N64_STP = N64_STP + 8;
    return v;
}

function stV(v: i64) => i64 {
    if (N64_STSAVING) { stPut(v); return v; }
    return stGet();
}

function stBool(b: bool) => bool {
    let v: i64 = 0;
    if (b) { v = 1; }
    return stV(v) != 0;
}

function stBytes(p: u8*, n: int) => void {
    if (N64_STP + n > N64_STATE_CAP) { N64_STOK = false; return; }
    if (N64_STSAVING) {
        for (let i: int = 0; i < n; i = i + 1) { N64_ST[N64_STP + i] = p[i]; }
    } else {
        for (let i: int = 0; i < n; i = i + 1) { p[i] = N64_ST[N64_STP + i]; }
    }
    N64_STP = N64_STP + n;
}

function stI64(a: i64*, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { a[i] = stV(a[i]); }
}

function n64StateBody() => void {
    // CPU
    stI64(N64_GPR, 32);
    stI64(N64_C0, 32);
    stI64(N64_FPR, 32);
    N64_HI = stV(N64_HI); N64_LO = stV(N64_LO);
    N64_PC = stV(N64_PC); N64_NPC = stV(N64_NPC); N64_CURPC = stV(N64_CURPC);
    N64_CYC = stV(N64_CYC); N64_FCR31 = stV(N64_FCR31);
    N64_LLBIT = stBool(N64_LLBIT); N64_NEXTDELAY = stBool(N64_NEXTDELAY); N64_INDELAY = stBool(N64_INDELAY);
    stI64(TLB_MASK, 32); stI64(TLB_HI, 32); stI64(TLB_LO0, 32); stI64(TLB_LO1, 32);
    // interrupt + bus devices
    MI_MODE = stV(MI_MODE); MI_INTR = stV(MI_INTR); MI_MASK = stV(MI_MASK);
    SP_MEMADDR = stV(SP_MEMADDR); SP_DRAMADDR = stV(SP_DRAMADDR); SP_RDLEN = stV(SP_RDLEN); SP_WRLEN = stV(SP_WRLEN);
    SP_STATUS = stV(SP_STATUS); SP_SEMA = stV(SP_SEMA); SP_PCREG = stV(SP_PCREG);
    stI64(N64_VI, 16);
    AI_ADDR = stV(AI_ADDR); AI_LEN = stV(AI_LEN); AI_CTRL = stV(AI_CTRL); AI_DACRATE = stV(AI_DACRATE); AI_BITRATE = stV(AI_BITRATE);
    stI64(AI_QADDR, 2); stI64(AI_QLEN, 2);
    AI_QN = stV(AI_QN as i64) as int;
    PI_DRAM = stV(PI_DRAM); PI_CART = stV(PI_CART); stI64(PI_REGS, 16);
    SI_DRAM = stV(SI_DRAM);
    // graphics (HLE)
    stI64(RDP_W0, 64); stI64(RDP_W1, 64);
    RDP_CI_ADDR = stV(RDP_CI_ADDR);
    RDP_CI_SIZE = stV(RDP_CI_SIZE as i64) as int;
    RDP_CI_WIDTH = stV(RDP_CI_WIDTH as i64) as int;
    RDP_FILL = stV(RDP_FILL);
    RDP_CYCLE = stV(RDP_CYCLE as i64) as int;
    RDP_SX0 = stV(RDP_SX0 as i64) as int; RDP_SY0 = stV(RDP_SY0 as i64) as int;
    RDP_SX1 = stV(RDP_SX1 as i64) as int; RDP_SY1 = stV(RDP_SY1 as i64) as int;
    stBytes(RDP_TMEM, 4096);
    stI64(GFX_SEG, 16);
    GFX_UC = stV(GFX_UC as i64) as int;
    // cartridge save memory
    N64_SAVE_TYPE = stV(N64_SAVE_TYPE as i64) as int;
    stBytes(N64_EEPROM, 2048);
    stBytes(N64_SRAM, 32768);
    stBytes(N64_FLASH, 131072);
    // memories
    stBytes(N64_DMEM, 4096);
    stBytes(N64_IMEM, 4096);
    stBytes(N64_PIFRAM, 64);
    stBytes(N64_RDRAM, N64_RDRAM_SIZE);
    // TODO: add any new core state here
}

// Returns the number of bytes now in n64StatePtr(), or 0 on failure.
function n64SaveState() => int {
    N64_STSAVING = true;
    N64_STP = 0;
    N64_STOK = true;
    stPut(N64_STATE_MAGIC);
    stPut(n64Be32(N64_ROM, 16));                 // ROM header checksum 1: ties the state to its game
    n64StateBody();
    if (!N64_STOK) { return 0; }
    return N64_STP;
}

// n bytes were read into n64StatePtr(). false = not a state of this core version / this game.
function n64LoadState(n: int) => bool {
    if (n < 64 || n > N64_STATE_CAP) { return false; }
    N64_STSAVING = false;
    N64_STP = 0;
    N64_STOK = true;
    if (stGet() != N64_STATE_MAGIC) { return false; }
    if (stGet() != n64Be32(N64_ROM, 16)) { return false; }
    n64StateBody();
    if (!N64_STOK) { return false; }
    N64_HALT = false;
    N64_FCYC = 0;
    viScanout();
    return true;
}

function n64StatePtr() => u8* { return N64_ST; }
function n64StateCap() => int { return N64_STATE_CAP; }

// ---- battery save blob: [type:4][EEPROM 2048][SRAM 32768][FlashRAM 131072] ----
const N64_SAVE_BLOB: int = 165892;

function n64SaveBlobSize() => int { return N64_SAVE_BLOB; }

function n64SaveExport(dst: u8*) => int {
    n64Put32(dst, 0, N64_SAVE_TYPE as i64);
    for (let i: int = 0; i < 2048; i = i + 1) { dst[4 + i] = N64_EEPROM[i]; }
    for (let i: int = 0; i < 32768; i = i + 1) { dst[2052 + i] = N64_SRAM[i]; }
    for (let i: int = 0; i < 131072; i = i + 1) { dst[34820 + i] = N64_FLASH[i]; }
    return N64_SAVE_BLOB;
}

// Call AFTER n64Boot (the boot resets the save memory).
function n64SaveImport(src: u8*, n: int) => bool {
    if (n != N64_SAVE_BLOB) { return false; }
    let t: int = n64Be32(src, 0) as int;
    if (t < 0 || t > 4) { t = 0; }
    N64_SAVE_TYPE = t;
    for (let i: int = 0; i < 2048; i = i + 1) { N64_EEPROM[i] = src[4 + i]; }
    for (let i: int = 0; i < 32768; i = i + 1) { N64_SRAM[i] = src[2052 + i]; }
    for (let i: int = 0; i < 131072; i = i + 1) { N64_FLASH[i] = src[34820 + i]; }
    N64_SAVE_DIRTY = false;
    return true;
}

function n64SaveDirty() => bool { return N64_SAVE_DIRTY; }
function n64SaveClean() => void { N64_SAVE_DIRTY = false; }
