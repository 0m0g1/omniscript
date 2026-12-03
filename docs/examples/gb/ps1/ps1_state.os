// ps1/ps1_state.os  full-machine save states (textually pasted into ps1.os after ps1_main.os).
// One description of every field (stAll) is used for saving AND loading: stIo(x) writes x while saving and returns the stored value while loading.
// NOT in a state: BIOS ROM, the CD image (the game is already inserted when a state is loaded), the memory card (the .sav file is the truth,
// so an old state never rolls back an in-game save), the pad buttons currently held, debug counters.
// Size is about 3.9 MB, so the state has its own buffer.

const ST_CAP: int = 4300000;
const ST_MAGIC: i64 = 0x31535350;       // "PSS1"
const ST_VER: i64 = 1;

let PSBUF: u8[4300000];
let ST_W: bool = false;                  // true = saving, false = loading
let ST_P: int = 0;                       // position in PSBUF
let ST_N: int = 0;                       // bytes available while loading
let ST_ERR: bool = false;

function ps1StatePtr() => u8* { return &PSBUF[0]; }
function ps1StateCap() => int { return ST_CAP; }

function stIo(v: i64) => i64 {
    if (ST_W) {
        if (ST_P + 8 > ST_CAP) { ST_ERR = true; return v; }
        for (let k: int = 0; k < 8; k = k + 1) { PSBUF[ST_P + k] = ((v >> (k * 8)) & 255) as u8; }
        ST_P = ST_P + 8;
        return v;
    }
    if (ST_P + 8 > ST_N) { ST_ERR = true; return 0; }
    let r: i64 = 0;
    for (let k: int = 0; k < 8; k = k + 1) { r = r | ((PSBUF[ST_P + k] as i64) << (k * 8)); }
    ST_P = ST_P + 8;
    return r;
}

function stIob(b: bool) => bool {
    let v: i64 = 0;
    if (b) { v = 1; }
    return stIo(v) != 0;
}

function stAll() => void {
    // ---- CPU / COP0
    for (let i: int = 0; i < 32; i = i + 1) { R[i] = stIo(R[i]); }
    for (let i: int = 0; i < 32; i = i + 1) { COP0R[i] = stIo(COP0R[i]); }
    HI = stIo(HI); LO = stIo(LO);
    PC = stIo(PC); NPC = stIo(NPC); PCUR = stIo(PCUR);
    BRANCHED = stIob(BRANCHED); INDELAY = stIob(INDELAY);
    LDR = stIo(LDR as i64) as int; LDV = stIo(LDV);
    PLR = stIo(PLR as i64) as int; PLV = stIo(PLV);
    SR = stIo(SR); CAUSE = stIo(CAUSE); EPC = stIo(EPC); BADV = stIo(BADV);
    FRAMES = stIo(FRAMES as i64) as int;
    CPUSTEPS = stIo(CPUSTEPS);
    CYCACC = stIo(CYCACC);
    for (let i: int = 0; i < 16; i = i + 1) { MEMCTL[i] = stIo(MEMCTL[i]); }
    RAMSIZE = stIo(RAMSIZE);
    // ---- interrupt controller
    ISTAT = stIo(ISTAT); IMASK = stIo(IMASK);
    // ---- GTE
    for (let i: int = 0; i < 32; i = i + 1) { GD[i] = stIo(GD[i]); }
    for (let i: int = 0; i < 32; i = i + 1) { GC[i] = stIo(GC[i]); }
    GFLAG = stIo(GFLAG);
    // ---- GPU
    for (let i: int = 0; i < 16; i = i + 1) { GPFIFO[i] = stIo(GPFIFO[i]); }
    GPN = stIo(GPN as i64) as int; GPNEED = stIo(GPNEED as i64) as int; GPMODE = stIo(GPMODE as i64) as int;
    XFX = stIo(XFX as i64) as int; XFY = stIo(XFY as i64) as int; XFW = stIo(XFW as i64) as int; XFC = stIo(XFC as i64) as int; XFREM = stIo(XFREM as i64) as int;
    RDX = stIo(RDX as i64) as int; RDY = stIo(RDY as i64) as int; RDW = stIo(RDW as i64) as int; RDC = stIo(RDC as i64) as int; RDREM = stIo(RDREM as i64) as int;
    GPREADV = stIo(GPREADV);
    DA_X1 = stIo(DA_X1 as i64) as int; DA_Y1 = stIo(DA_Y1 as i64) as int; DA_X2 = stIo(DA_X2 as i64) as int; DA_Y2 = stIo(DA_Y2 as i64) as int;
    OFFX = stIo(OFFX as i64) as int; OFFY = stIo(OFFY as i64) as int;
    TPX = stIo(TPX as i64) as int; TPY = stIo(TPY as i64) as int; TPD = stIo(TPD as i64) as int; SEMI = stIo(SEMI as i64) as int;
    DITHER = stIo(DITHER as i64) as int; DRAWDISP = stIo(DRAWDISP as i64) as int; TEXDIS = stIo(TEXDIS as i64) as int;
    TWMX = stIo(TWMX as i64) as int; TWMY = stIo(TWMY as i64) as int; TWOX = stIo(TWOX as i64) as int; TWOY = stIo(TWOY as i64) as int;
    SETMASK = stIo(SETMASK as i64) as int; CHKMASK = stIo(CHKMASK as i64) as int;
    CLUTX = stIo(CLUTX as i64) as int; CLUTY = stIo(CLUTY as i64) as int;
    DSPX = stIo(DSPX as i64) as int; DSPY = stIo(DSPY as i64) as int;
    HRES1 = stIo(HRES1 as i64) as int; HRES2 = stIo(HRES2 as i64) as int; VRES = stIo(VRES as i64) as int; VMODE = stIo(VMODE as i64) as int;
    DEPTH24 = stIo(DEPTH24 as i64) as int; VINTER = stIo(VINTER as i64) as int; DSPOFF = stIo(DSPOFF as i64) as int;
    GPIRQ = stIo(GPIRQ as i64) as int; DMADIR = stIo(DMADIR as i64) as int;
    PLN = stIo(PLN as i64) as int; PLPX = stIo(PLPX as i64) as int; PLPY = stIo(PLPY as i64) as int;
    PLPR = stIo(PLPR as i64) as int; PLPG = stIo(PLPG as i64) as int; PLPB = stIo(PLPB as i64) as int;
    PLCR = stIo(PLCR as i64) as int; PLCG = stIo(PLCG as i64) as int; PLCB = stIo(PLCB as i64) as int;
    PLCOL = stIob(PLCOL); PLGOUR = stIob(PLGOUR); PLSEMI = stIob(PLSEMI); PLPOLY = stIob(PLPOLY);
    // ---- timers
    for (let i: int = 0; i < 3; i = i + 1) {
        TIMER_REL[i] = stIo(TIMER_REL[i]); TIMER_VAL[i] = stIo(TIMER_VAL[i]); TIMER_MODE[i] = stIo(TIMER_MODE[i]);
        TIMER_TARGET[i] = stIo(TIMER_TARGET[i]); TIMER_IRQ_HELD[i] = stIo(TIMER_IRQ_HELD[i]); TIMER_FRAC[i] = stIo(TIMER_FRAC[i]);
    }
    TLPH = stIo(TLPH); TLLN = stIo(TLLN);
    // ---- DMA
    for (let i: int = 0; i < 7; i = i + 1) { DMAM[i] = stIo(DMAM[i]); DMAB[i] = stIo(DMAB[i]); DMAC[i] = stIo(DMAC[i]); }
    DMADPCR = stIo(DMADPCR); DMADICR = stIo(DMADICR);
    DMAMSTR = stIob(DMAMSTR); DMA1PEND = stIob(DMA1PEND);
    DMA1REM = stIo(DMA1REM); DMA1WAIT = stIo(DMA1WAIT as i64) as int;
    // ---- SPU registers and voices
    for (let i: int = 0; i < 256; i = i + 1) { SPU_REG[i] = stIo(SPU_REG[i] as i64) as u16; }
    SPU_TADDR = stIo(SPU_TADDR); SPU_ACC = stIo(SPU_ACC);
    SPU_IRQ_FLAG = stIob(SPU_IRQ_FLAG); XA_MUTE = stIob(XA_MUTE);
    for (let v: int = 0; v < 24; v = v + 1) {
        V_PH[v] = stIo(V_PH[v]); V_LVL[v] = stIo(V_LVL[v]); V_CNT[v] = stIo(V_CNT[v]); V_ADDR[v] = stIo(V_ADDR[v]); V_REP[v] = stIo(V_REP[v]);
        V_IDX[v] = stIo(V_IDX[v]); V_CNTR[v] = stIo(V_CNTR[v]); V_FLAGS[v] = stIo(V_FLAGS[v]); V_OLD[v] = stIo(V_OLD[v]); V_OLDER[v] = stIo(V_OLDER[v]);
    }
    for (let i: int = 0; i < 672; i = i + 1) { V_BUF[i] = stIo(V_BUF[i] as i64) as i16; }
    // ---- CD-ROM
    CD_IDX = stIo(CD_IDX as i64) as int; CD_IRQEN = stIo(CD_IRQEN as i64) as int; CD_IRQFLAG = stIo(CD_IRQFLAG as i64) as int;
    for (let i: int = 0; i < 16; i = i + 1) { CD_PARAM[i] = (stIo(CD_PARAM[i] as i64) & 255) as u8; }
    for (let i: int = 0; i < 16; i = i + 1) { CD_RESP[i] = (stIo(CD_RESP[i] as i64) & 255) as u8; }
    CD_PCNT = stIo(CD_PCNT as i64) as int; CD_RLEN = stIo(CD_RLEN as i64) as int; CD_RPOS = stIo(CD_RPOS as i64) as int;
    CD_DPOS = stIo(CD_DPOS as i64) as int; CD_DLEN = stIo(CD_DLEN as i64) as int;
    CD_SECRDY = stIob(CD_SECRDY); CD_READING = stIob(CD_READING);
    CD_REQ = stIo(CD_REQ as i64) as int; CD_FIFOLEN = stIo(CD_FIFOLEN as i64) as int; CD_MODE = stIo(CD_MODE as i64) as int;
    CD_RTIMER = stIo(CD_RTIMER); CD_LBA = stIo(CD_LBA as i64) as int; CD_BUSY = stIo(CD_BUSY as i64) as int;
    CD_XAF_FILE = stIo(CD_XAF_FILE as i64) as int; CD_XAF_CHAN = stIo(CD_XAF_CHAN as i64) as int;
    for (let i: int = 0; i < 4; i = i + 1) { CDQ_T[i] = stIo(CDQ_T[i]); CDQ_INT[i] = stIo(CDQ_INT[i] as i64) as int; CDQ_LEN[i] = stIo(CDQ_LEN[i] as i64) as int; }
    for (let i: int = 0; i < 64; i = i + 1) { CDQ_B[i] = (stIo(CDQ_B[i] as i64) & 255) as u8; }
    CDQ_N = stIo(CDQ_N as i64) as int; CDQ_LAST = stIo(CDQ_LAST as i64) as int;
    // ---- MDEC
    MDEC_ST = stIo(MDEC_ST as i64) as int; MDEC_CMD = stIo(MDEC_CMD); MDEC_CTRL = stIo(MDEC_CTRL);
    MDEC_REM = stIo(MDEC_REM as i64) as int; MDEC_QIDX = stIo(MDEC_QIDX as i64) as int; MDEC_QCOL = stIob(MDEC_QCOL);
    MDEC_HP = stIo(MDEC_HP as i64) as int; MDEC_HN = stIo(MDEC_HN as i64) as int;
    MDEC_ON = stIo(MDEC_ON as i64) as int; MDEC_OP = stIo(MDEC_OP as i64) as int;
    MDEC_IN_DMA = stIob(MDEC_IN_DMA); MDEC_TAIL = stIob(MDEC_TAIL);
    for (let i: int = 0; i < 64; i = i + 1) {
        MDEC_QL[i] = stIo(MDEC_QL[i]); MDEC_QC[i] = stIo(MDEC_QC[i]); MDEC_SCR[i] = stIo(MDEC_SCR[i]); MDEC_SC[i] = stIo(MDEC_SC[i]);
    }
    // ---- pad / SIO0 (the memory card contents are not part of a state)
    SIO_STAT = stIo(SIO_STAT); SIO_MODE = stIo(SIO_MODE); SIO_CTRL = stIo(SIO_CTRL); SIO_BAUD = stIo(SIO_BAUD);
    PAD_IDX = stIo(PAD_IDX as i64) as int; PAD_RXV = stIo(PAD_RXV); PAD_ACKT = stIo(PAD_ACKT); PAD_DSRT = stIo(PAD_DSRT);
    SIO_DEV = stIo(SIO_DEV as i64) as int; MC_I = stIo(MC_I as i64) as int; MC_FLAG = stIo(MC_FLAG);
    MC_CMD = stIo(MC_CMD); MC_ADDR = stIo(MC_ADDR); MC_CHK = stIo(MC_CHK); MC_WCHK = stIo(MC_WCHK); MC_PREV = stIo(MC_PREV);
    MC_BAD = stIob(MC_BAD); MC_RX = stIo(MC_RX); MC_ACK = stIob(MC_ACK);
    for (let i: int = 0; i < 128; i = i + 1) { MCW[i] = (stIo(MCW[i] as i64) & 255) as u8; }
}

// raw blocks (too big for stIo())
function stBlocks() => void {
    let b: int = ST_P;
    if (ST_W) {
        for (let i: int = 0; i < 2097152; i = i + 1) { PSBUF[b + i] = RAM[i]; }
    } else {
        for (let i: int = 0; i < 2097152; i = i + 1) { RAM[i] = PSBUF[b + i]; }
    }
    b = b + 2097152;
    if (ST_W) {
        for (let i: int = 0; i < 1024; i = i + 1) { PSBUF[b + i] = SCR[i]; }
    } else {
        for (let i: int = 0; i < 1024; i = i + 1) { SCR[i] = PSBUF[b + i]; }
    }
    b = b + 1024;
    if (ST_W) {
        for (let i: int = 0; i < 2352; i = i + 1) { PSBUF[b + i] = CD_DATA[i]; PSBUF[b + 2352 + i] = CD_FIFO[i]; }
    } else {
        for (let i: int = 0; i < 2352; i = i + 1) { CD_DATA[i] = PSBUF[b + i]; CD_FIFO[i] = PSBUF[b + 2352 + i]; }
    }
    b = b + 4704;
    if (ST_W) {
        for (let i: int = 0; i < 1024; i = i + 1) { PSBUF[b + i] = MDEC_OUT[i]; }
    } else {
        for (let i: int = 0; i < 1024; i = i + 1) { MDEC_OUT[i] = PSBUF[b + i]; }
    }
    b = b + 1024;
    if (ST_W) {
        for (let i: int = 0; i < 524288; i = i + 1) {
            let w: int = VRAM[i];
            PSBUF[b + i * 2] = (w & 255) as u8;
            PSBUF[b + i * 2 + 1] = ((w >> 8) & 255) as u8;
        }
    } else {
        for (let i: int = 0; i < 524288; i = i + 1) {
            VRAM[i] = ((PSBUF[b + i * 2] as int) | ((PSBUF[b + i * 2 + 1] as int) << 8)) as u16;
        }
    }
    b = b + 1048576;
    if (ST_W) {
        for (let i: int = 0; i < 262144; i = i + 1) {
            let w: int = SPU_RAM[i];
            PSBUF[b + i * 2] = (w & 255) as u8;
            PSBUF[b + i * 2 + 1] = ((w >> 8) & 255) as u8;
        }
    } else {
        for (let i: int = 0; i < 262144; i = i + 1) {
            SPU_RAM[i] = ((PSBUF[b + i * 2] as int) | ((PSBUF[b + i * 2 + 1] as int) << 8)) as u16;
        }
    }
    b = b + 524288;
    let hn: int = MDEC_HN;
    if (hn < 0 || hn > 131070) { ST_ERR = true; hn = 0; MDEC_HN = 0; MDEC_HP = 0; }
    if (ST_W) {
        for (let i: int = 0; i < hn; i = i + 1) {
            let w: int = MDEC_IN[i];
            PSBUF[b + i * 2] = (w & 255) as u8;
            PSBUF[b + i * 2 + 1] = ((w >> 8) & 255) as u8;
        }
    } else {
        for (let i: int = 0; i < hn; i = i + 1) {
            MDEC_IN[i] = ((PSBUF[b + i * 2] as int) | ((PSBUF[b + i * 2 + 1] as int) << 8)) as u16;
        }
    }
    b = b + hn * 2;
    ST_P = b;
}

// Writes the whole machine into PSBUF. Returns the size in bytes, 0 on failure.
function ps1SaveState() => int {
    ST_W = true;
    ST_P = 0;
    ST_ERR = false;
    stIo(ST_MAGIC);
    stIo(ST_VER);
    stIo(0);                                   // total size, patched below
    stAll();
    if (ST_ERR) { return 0; }
    stBlocks();
    if (ST_ERR || ST_P > ST_CAP) { return 0; }
    let total: int = ST_P;
    ST_P = 16;
    stIo(total as i64);
    return total;
}

// Restores the machine from the first n bytes of PSBUF (the game must already be started). Returns false if the data is not a usable state;
// a state is checked before anything is touched, so a bad file leaves the running game alone.
function ps1LoadState(n: int) => bool {
    if (n < 24 || n > ST_CAP) { return false; }
    ST_W = false;
    ST_P = 0;
    ST_N = n;
    ST_ERR = false;
    if (stIo(0) != ST_MAGIC) { return false; }
    if (stIo(0) != ST_VER) { return false; }
    if (stIo(0) != (n as i64)) { return false; }
    stAll();
    if (!ST_ERR) { stBlocks(); }
    // things that are not stored
    SPU_OUT_N = 0;
    XA_W = 0; XA_RD = 0; XA_ACC = 0; XA_PL1 = 0; XA_PL2 = 0; XA_PR1 = 0; XA_PR2 = 0;
    EXE_PENDING = false;
    if (ST_ERR || ST_P != n) {
        // damaged after the header check: the machine may be half loaded, the caller reports the failure
        return false;
    }
    return true;
}
