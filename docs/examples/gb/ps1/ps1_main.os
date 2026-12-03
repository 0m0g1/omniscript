// ps1/ps1_main.os  reset, stepping, frame loop and the public API for emu.os.
// Timing: CPI = 2 cycles per instruction, devices are advanced in batches of >= 64 cycles.
// One frame = 33868800 / 60 = 564480 cycles = 282240 instructions.

const CPI: i64 = 2;
const FRAME_STEPS: i64 = 282240;
const VBL_STEPS: i64 = 254016;       // VBLANK starts at ~90% of the frame (line 240 of 263), the last 10% is the blanking period
let CYCACC: i64 = 0;

function irqReset() => void {
    ISTAT = 0;
    IMASK = 0;
}

function ps1Reset() => void {
    for (let i: int = 0; i < 2097152; i = i + 1) { RAM[i] = 0 as u8; }
    for (let i: int = 0; i < 1024; i = i + 1) { SCR[i] = 0 as u8; }
    for (let i: int = 0; i < 524288; i = i + 1) { VRAM[i] = 0 as u16; }
    if (!HAVE_BIOS) { biosStub(); }
    EXE_PENDING = false;
    gteInit();
    cpuReset();
    irqReset();
    gpuReset();
    dmaReset();
    timerReset();
    cdromReset();
    spuReset();
    mdecReset();
    padReset();
    CYCACC = 0;
    FRAMES = 0;
    FZ_N = 0;
    FZ_CMDS = 0 - 1;
    FZ_DMA3 = 0 - 1;
    FZ_MB = 0 - 1;
    FZ_DONE = false;
}

function ps1Devices(cyc: i64) => void {
    timerAdv(cyc);
    cdromStep(cyc);
    padStep(cyc);
    dmaMdecPoll();
    spuStep(cyc);
}

function ps1Step(n: i64) => void {
    let i: i64 = 0;
    while (i < n) {
        if (EXE_PENDING && PC == SHELL_PC) { exeApply(); }     // BIOS is ready: side-load the EXE
        cpuStep();
        CYCACC = CYCACC + CPI;
        if (CYCACC >= 64) {
            ps1Devices(CYCACC);
            CYCACC = 0;
        }
        i = i + 1;
    }
}

// runs n CPU instructions (no frame / vblank handling)
function ps1Run(n: i64) => void {
    ps1Step(n);
}

// DEBUG log switches (all false = silent). LOG_STATUS: 'ps1 frame' line once a second; LOG_GP: GP0/GP1 trace; LOG_HB: 'HB' line. All of these also need the emulator debug toggle (QDBG).
let LOG_STATUS: bool = false;
let LOG_GP: bool = false;
let LOG_HB: bool = true;
let LOG_STUCK: bool = false;      // 'STUCK PC' dump when the PC stays put for STUCK_LIMIT frames

// one line of state, printed once a second while QDBG is on
function ps1Status() => void {
    Console.print("ps1 frame ");
    printHex(FRAMES as i64);
    Console.print("  PC ");
    printHex(PCUR);
    Console.print("  I_STAT ");
    printHex(ISTAT);
    Console.print("  I_MASK ");
    printHex(IMASK);
    Console.print("  SR ");
    printHex(SR);
    Console.print("  steps ");
    printHex(CPUSTEPS);
    Console.print("\n");
}

// debug: for a few rows of the display area print "row first-non-white last-non-white count" (hex).
// Triangle 1 at row 100 should give first 70 (0x70), last D0 (0xD0), count about 61 (0x61) hex digits shown as 8 hex digits.
function ps1RowDump() => void {
    Console.println("--- VRAM row dump (row first last count, hex) ---");
    for (let k: int = 0; k < 5; k = k + 1) {
        let y: int = 20 + k * 45;
        let first: int = 0 - 1;
        let last: int = 0 - 1;
        let cnt: int = 0;
        for (let x: int = 0; x < 320; x = x + 1) {
            if ((VRAM[(y << 10) + x] & 0x7FFF) != 0x7FFF) {
                if (first < 0) { first = x; }
                last = x;
                cnt = cnt + 1;
            }
        }
        printHex(y as i64);
        Console.print(" ");
        printHex(first as i64);
        Console.print(" ");
        printHex(last as i64);
        Console.print(" ");
        printHex(cnt as i64);
        Console.print("\n");
    }
}

// debug: checksum of all VRAM, used to find out which phase of a frame damages it
let VSUM_LAST: i64 = 0;
let VSUM_REPORTS: int = 0;

function vramSum() => i64 {
    let s: i64 = 0;
    for (let i: int = 0; i < 524288; i = i + 1) {
        s = (s * 33 + (VRAM[i] as i64) + 1) & M32;
    }
    return s;
}

let VCOPY: u16[524288];

// prints where gpuFrame changed VRAM: first / last changed halfword index, count, old / new value of the first one,
// and the first 8 bytes of FB (to compare with the new value: FB bytes B0 B1 become the halfword B0 | B1 << 8)
function vramDiff() => void {
    let first: int = 0 - 1;
    let last: int = 0 - 1;
    let cnt: int = 0;
    for (let i: int = 0; i < 524288; i = i + 1) {
        if (VRAM[i] != VCOPY[i]) {
            if (first < 0) { first = i; }
            last = i;
            cnt = cnt + 1;
        }
    }
    Console.print("VRAM diff: first ");
    printHex(first as i64);
    Console.print(" last ");
    printHex(last as i64);
    Console.print(" count ");
    printHex(cnt as i64);
    Console.print(" old ");
    printHex(VCOPY[first] as i64);
    Console.print(" new ");
    printHex(VRAM[first] as i64);
    Console.print(" FB[0..7] ");
    for (let k: int = 0; k < 8; k = k + 1) {
        printHex(FB[k] as i64);
        Console.print(" ");
    }
    Console.print("\n");
}

function vramReport(what: char*, frame: int) => void {
    if (VSUM_REPORTS < 10) {
        VSUM_REPORTS = VSUM_REPORTS + 1;
        Console.print("VRAM changed ");
        Console.print(what);
        Console.print(" at frame ");
        printHex(frame as i64);
        Console.print("\n");
    }
}

// debug: raw instruction words of a RAM range, 4 per line: "CODE addr w0 w1 w2 w3"
function dbgDump(from: i64, to: i64) => void {
    let a: i64 = from;
    while (a < to) {
        Console.print("CODE ");
        printHex(a);
        for (let k: int = 0; k < 4; k = k + 1) {
            Console.print(" ");
            printHex(fetch(a));
            a = a + 4;
        }
        Console.print("\n");
    }
}

// debug: CPU registers, 4 per line, plus PC / NPC / HI / LO / EPC / CAUSE / SR
function dbgRegs() => void {
    for (let i: int = 0; i < 32; i = i + 4) {
        for (let k: int = 0; k < 4; k = k + 1) {
            Console.print("r");
            busPrintInt((i + k) as i64);
            Console.print("=");
            printHex(R[i + k]);
            Console.print(" ");
        }
        Console.print("\n");
    }
    Console.print("PC=");    printHex(PC);
    Console.print(" NPC=");   printHex(NPC);
    Console.print(" HI=");    printHex(HI);
    Console.print(" LO=");    printHex(LO);
    Console.print(" EPC=");   printHex(EPC);
    Console.print(" CAUSE="); printHex(CAUSE);
    Console.print(" SR=");    printHex(SR);
    Console.print("\n");
}

// Stuck-PC detector: when PCUR is identical at the end of STUCK_LIMIT consecutive frames, dump the machine state once.
const STUCK_LIMIT: int = 20;
let STUCK_PC: i64 = 1;            // odd, never a real PC
let STUCK_N: int = 0;
let STUCK_DONE: bool = false;

function ps1StuckCheck() => void {
    if (PCUR == STUCK_PC) { STUCK_N = STUCK_N + 1; } else { STUCK_PC = PCUR; STUCK_N = 0; STUCK_DONE = false; }
    if (LOG_STUCK && STUCK_N == STUCK_LIMIT && !STUCK_DONE) {
        STUCK_DONE = true;
        Console.print("\n=== STUCK PC ");
        printHex(PCUR);
        Console.print(" for ");
        busPrintInt(STUCK_N as i64);
        Console.print(" frames ===\n");
        ps1Status();
        busDumpHang();
        dbgRegs();
        Console.print("code around PC:\n");
        busDumpWords(PCUR - 32, 24);
        Console.print("=== END STUCK ===\n");
    }
}

let WAITN: int = 0;               // consecutive frame ends with PCUR inside the movie wait loop
let WAITDONE: bool = false;
let HBLOG: int = 0;               // heartbeat lines printed
let LOOPLOG: int = 0;             // progress samples of the 800A38xx loop (registers it counts with)

function mdecWaitDump() => void {
    Console.print("\n=== MDEC WAIT DUMP ===\n");
    ps1Status();
    busDumpHang();
    dbgRegs();
    Console.print("MDEC st="); printHex(MDEC_ST as i64);
    Console.print(" cmd="); printHex(MDEC_CMD);
    Console.print(" ctrl="); printHex(MDEC_CTRL);
    Console.print(" hp/hn="); printHex(MDEC_HP as i64); Console.print("/"); printHex(MDEC_HN as i64);
    Console.print(" macroblocks="); printHex(MDEC_NMB as i64);
    Console.print("\n");
    Console.print("code around PC:\n");
    busDumpWords(PCUR - 64, 40);
    Console.print("code 800A3830..800A3980:\n");
    busDumpWords(0x800A3830, 84);
    Console.print("=== END MDEC WAIT DUMP ===\n");
}

// Automatic freeze report (needs only the emulator debug toggle): when no MDEC command, CD DMA or macroblock happened for
// 120 frames, print the machine state ONCE. Nothing to switch on.
let FZ_N: int = 0;
let FZ_CMDS: int = 0 - 1;
let FZ_DMA3: int = 0 - 1;
let FZ_MB: int = 0 - 1;
let FZ_DONE: bool = false;

function freezeDump() => void {
    Console.print("\n=== FREEZE REPORT ===\n");
    ps1Status();
    dbgRegs();
    Console.print("MDEC st="); printHex(MDEC_ST as i64);
    Console.print(" cmd="); printHex(MDEC_CMD);
    Console.print(" ctrl="); printHex(MDEC_CTRL);
    Console.print(" rem="); printHex(MDEC_REM as i64);
    Console.print(" hp/hn="); printHex(MDEC_HP as i64); Console.print("/"); printHex(MDEC_HN as i64);
    Console.print(" op/on="); printHex(MDEC_OP as i64); Console.print("/"); printHex(MDEC_ON as i64);
    Console.print(" stat="); printHex(mdecStat());
    Console.print("\n");
    Console.print("DMA irqs="); printHex(DMA_IRQN as i64);
    Console.print(" runs0="); printHex(DMA_RUN0 as i64);
    Console.print(" runs1="); printHex(DMA_RUN1 as i64);
    Console.print(" unstuck="); printHex(DMA_UNST as i64);
    Console.print(" pend1="); if (DMA1PEND) { Console.print("1"); } else { Console.print("0"); }
    Console.print(" DPCR="); printHex(DMADPCR);
    Console.print(" DICR="); printHex(DMADICR);
    Console.print(" mstr="); if (DMAMSTR) { Console.print("1"); } else { Console.print("0"); }
    Console.print("\n");
    for (let n: int = 0; n < 4; n = n + 1) {
        Console.print("ch"); printHex(n as i64);
        Console.print(" madr="); printHex(DMAM[n]);
        Console.print(" bcr="); printHex(DMAB[n]);
        Console.print(" chcr="); printHex(DMAC[n]);
        Console.print("\n");
    }
    Console.print("IRQ istat="); printHex(ISTAT);
    Console.print(" imask="); printHex(IMASK);
    Console.print(" CD flag="); printHex(CD_IRQFLAG as i64);
    Console.print(" en="); printHex(CD_IRQEN as i64);
    Console.print(" mode="); printHex(CD_MODE as i64);
    Console.print(" rdy="); if (CD_SECRDY) { Console.print("1"); } else { Console.print("0"); }
    Console.print(" dpos/dlen="); printHex(CD_DPOS as i64); Console.print("/"); printHex(CD_DLEN as i64);
    Console.print(" lost="); printHex(CD_LOST as i64);
    Console.print(" q="); printHex(CDQ_N as i64);
    Console.print("\n");
    Console.print("RAM 8009C550="); printHex(ram32r(0x9C550));
    Console.print(" 8009C6D4="); printHex(ram32r(0x9C6D4));
    Console.print(" 8009C6C8="); printHex(ram32r(0x9C6C8));
    Console.print(" 80075D00="); printHex(ram32r(0x75D00));
    Console.print("\n");
    let tb: i64 = (ram32r(0x9C6D4) + ram32r(0x9C550) * 32) & 0x1FFFFC;
    Console.print("table entry (phys "); printHex(tb); Console.print("):\n");
    for (let k: i64 = 0; k < 8; k = k + 1) { printHex(ram32r(tb + k * 4)); Console.print(" "); }
    Console.print("\n");
    Console.print("table base 16 words:\n");
    let tbase: i64 = ram32r(0x9C6D4) & 0x1FFFFC;
    for (let k: i64 = 0; k < 16; k = k + 1) { printHex(ram32r(tbase + k * 4)); Console.print(" "); }
    Console.print("\n");
    cdLostDump();
    mcDump();
    deDump();
    cdEvDump();
    Console.print("code around PC:\n");
    busDumpWords(PCUR - 64, 32);
    Console.print("code 80035DB0:\n");
    busDumpWords(0x80035DB0, 24);
    Console.print("code 80040BA0:\n");
    busDumpWords(0x80040BA0, 40);
    Console.print("=== END FREEZE REPORT ===\n");
}

function ps1FreezeCheck() => void {
    // Wait until the game enters the FMV (3rd+ MDEC command and FMV LBA) before arming the freeze detector
    if (QDBG == 0 || !MDEC_SEEN || FZ_DONE || MDEC_NCMD < 3 || (CD_LBA as i64) < 0x4828B) { return; }
    if (MDEC_NCMD == FZ_CMDS && DMA3N == FZ_DMA3 && MDEC_NMB == FZ_MB) { FZ_N = FZ_N + 1; }
    else {
        FZ_CMDS = MDEC_NCMD;
        FZ_DMA3 = DMA3N;
        FZ_MB = MDEC_NMB;
        FZ_N = 0;
    }
    if (FZ_N >= 120) { FZ_DONE = true; freezeDump(); }
}

function ps1Frame() => void {
    let dbg: bool = (QDBG != 0);
    if (dbg && FRAMES > 0 && vramSum() != VSUM_LAST) { vramReport("OUTSIDE ps1Frame (after gpuFrame / emu.os)", FRAMES); }
    if (FRAMES == 1790) { DIAG_IRQ = true; }    // debug: trace every I_STAT / I_MASK access for 3 frames
    if (FRAMES == 1793) { DIAG_IRQ = false; }
    ps1Step(VBL_STEPS);
    irqRaise(0);                       // VBLANK starts: the CPU can take it during the blanking period
    let vbPc: i64 = PCUR;
    let vbIs: i64 = ISTAT;
    let vbTk: i64 = IRQ_TAKEN;
    ps1Step(FRAME_STEPS - VBL_STEPS);
    if (FRAMES == 1000 || FRAMES == 1500 || FRAMES == 1800) {
        Console.print("VBLDBG f="); printHex(FRAMES as i64);
        Console.print(" pcAtRaise="); printHex(vbPc);
        Console.print(" istatAtRaise="); printHex(vbIs);
        Console.print(" takenDuringWindow="); printHex(IRQ_TAKEN - vbTk);
        Console.print(" istatAfter="); printHex(ISTAT);
        Console.print(" pcAfter="); printHex(PCUR);
        Console.print("\n");
        irqDbgPrint();
    }
    timerVBlank();
    dmaMdecFrame();
    if (QDBG != 0 && (FRAMES == 99 || FRAMES == 100 || FRAMES == 101 || FRAMES == 102)) { ps1RowDump(); }
    let sB: i64 = 0;
    if (dbg) {
        sB = vramSum();
        if (VSUM_REPORTS < 4) { for (let i: int = 0; i < 524288; i = i + 1) { VCOPY[i] = VRAM[i]; } }
    }
    gpuFrame();
    if (dbg) {
        let sC: i64 = vramSum();
        if (sC != sB) {
            if (VSUM_REPORTS < 4) { vramDiff(); }
            vramReport("BY gpuFrame", FRAMES);
        }
        VSUM_LAST = sC;
    }
    FRAMES = FRAMES + 1;
    if (QDBG != 0 && (FRAMES % 60) == 0) {
        spuDbg();
        Console.print("CDDBG mode="); printHex(CD_MODE as i64);
        Console.print(" reading="); if (CD_READING) { Console.print("1"); } else { Console.print("0"); }
        Console.print(" lba="); printHex(CD_LBA as i64);
        Console.print(" xaSkip="); printHex(CD_XASKIP as i64);
        Console.print(" raw="); if (CD_RAW) { Console.print("1"); } else { Console.print("0"); }
        Console.print(" filtFile="); printHex(CD_XAF_FILE as i64);
        Console.print(" filtChan="); printHex(CD_XAF_CHAN as i64);
        Console.print("\n");
    }
    if (LOG_HB && QDBG != 0 && MDEC_SEEN && HBLOG < 80 && (FRAMES % 60) == 0) {
        HBLOG = HBLOG + 1;
        Console.print("HB f="); printHex(FRAMES as i64);
        Console.print(" pc="); printHex(PCUR);
        Console.print(" cdLBA="); printHex(CD_LBA as i64);
        Console.print(" raw="); if (CD_RAW) { Console.print("1"); } else { Console.print("0"); }
        Console.print(" xaskip="); printHex(CD_XASKIP as i64);
        Console.print(" dma3="); printHex(DMA3N as i64);
        Console.print(" last="); printHex(DMA3LAST);
        Console.print(" mdecCmds="); printHex(MDEC_NCMD as i64);
        Console.print(" mb="); printHex(MDEC_NMB as i64);
        Console.print(" gpDisp="); printHex(GP_DISP);
        Console.print(" gpMode="); printHex(GP_MODE);
        Console.print(" xfers="); printHex(GP_XFER as i64);
        Console.print(" istat="); printHex(ISTAT);
        Console.print("\n");
    }
    if (false && LOOPLOG < 40) {
        LOOPLOG = LOOPLOG + 1;
        Console.print("LOOP f="); printHex(FRAMES as i64);
        Console.print(" pc="); printHex(PCUR);
        Console.print(" r2="); printHex(R[2]);
        Console.print(" r3="); printHex(R[3]);
        Console.print(" r4="); printHex(R[4]);
        Console.print(" r8="); printHex(R[8]);
        Console.print(" r9="); printHex(R[9]);
        Console.print(" r11="); printHex(R[11]);
        Console.print(" r12="); printHex(R[12]);
        Console.print(" r16="); printHex(R[16]);
        Console.print(" r17="); printHex(R[17]);
        Console.print("\n");
    }
    if (QDBG != 0 && !WAITDONE) {
        if (PCUR >= 0x800A3800 && PCUR < 0x800A3A00) { WAITN = WAITN + 1; }
        if (WAITN >= 120) { WAITDONE = true; mdecWaitDump(); }
    }
    if (FRAMES == 1800) {
        let ra: i64 = ram32r(0xC3B0C);
        Console.print("saved ra="); printHex(ra); Console.print("\n");
        Console.print("stack:\n"); busDumpWords(0x800C3AF8, 32);
        Console.print("flag 800A64E0="); printHex(ram32r(0xA64E0)); Console.print("\n");
        Console.print("caller code:\n"); busDumpWords(ra - 64, 40);
        Console.print("\n=== MGS LOOP DUMP ===\n");
        ps1Status();
        busDumpHang();
        dbgRegs();
        Console.print("code 8008E4F0:\n");
        busDumpWords(0x8008E4F0, 48);
        Console.print("code 8008F040:\n");
        busDumpWords(0x8008F040, 32);
        Console.print("=== END MGS LOOP DUMP ===\n");
    }
    ps1StuckCheck();
    ps1FreezeCheck();
    // PC sample every 10 frames, 60 samples after the last CD Init. Separate from DBG_N so it cannot be used up.
    if (DBG_ON && DBG_FR < 600) {
        DBG_FR = DBG_FR + 1;
        if ((DBG_FR % 10) == 0) {
            Console.print("DBG FRAME ");
            ps1Status();
        }
        if (DBG_FR == 600) {                             // once, about 10 s after the last Init
            dbgDump(0x8003CE80, 0x8003D240);
            dbgDump(0x8003EA40, 0x8003ED20);
            dbgDump(0x8003F140, 0x8003F300);
            dbgDump(0x80041E40, 0x80041F00);
        }
    }
    if (LOG_GP && QDBG != 0 && (FRAMES == 100 || FRAMES == 200)) {
        GPTRACE = 150;
        Console.println("--- GP0 / GP1 trace (150 commands) ---");
    }
    if (LOG_STATUS && QDBG != 0 && (FRAMES % 60) == 0) { ps1Status(); }
}

// ---- public API used by emu.os (module PS1) ----

// Resets the machine and loads a BIOS image. Returns false when the file is missing/invalid; the machine is then
// left with the stub ROM (spins at the reset vector) so ps1LoadExe() still works.
function ps1Init(path: char*) => bool {
    ps1Reset();
    return biosLoad(path);
}

// Loads a PS-X EXE after a reset. With a BIOS it is held until the BIOS reaches SHELL_PC; without one the stub kernel is installed
// and the EXE starts immediately.
function ps1LoadExe(path: char*) => bool {
    ps1Reset();                        // keeps a loaded BIOS, clears RAM / devices / CPU
    if (!exeRead(path)) { return false; }
    if (HAVE_BIOS) {
        EXE_PENDING = true;
    } else {
        stubKernel();
        exeApply();
    }
    return true;
}

function ps1SetButton(b: int, pressed: bool) => void {
    if (MDEC_DIAG && pressed && b == 0) { mdecWaitDump(); }      // debug: Select prints the state dump on demand
    padSetButton(b, pressed);
}

function ps1Width() => int {
    return FBW;
}

function ps1Height() => int {
    return FBH;
}

// RGBA, ps1Width() x ps1Height(), valid after ps1Frame()
function ps1Pixels() => u8* {
    return &FB[0];
}

function ps1SetDebug(on: bool) => void {
    if (on) { QDBG = 1; if (LOG_GP) { GPTRACE = 120; } if (LOG_SIO) { SIOTRACE = 40; } Console.println("ps1: debug ON (BIOS text, bus misses, reserved instructions, status every 60 frames)"); }
    else { QDBG = 0; Console.println("ps1: debug off"); }
}

function ps1PrintPC() => void {
    printHex(PCUR);
    Console.print("\n");
}

// for the on-screen debug overlay in emu.os
let PCTXT: u8[16];

function ps1Pc() => i64 {
    return PCUR;
}

// PC as 8 hex digits in a C string (for the overlay)
function ps1PcStr() => char* {
    for (let i: int = 0; i < 8; i = i + 1) {
        PCTXT[i] = HEXD[((PCUR >> ((7 - i) * 4)) & 15) as int] as u8;
    }
    PCTXT[8] = 0 as u8;
    return (&PCTXT[0]) as char*;
}

function ps1Frames() => int {
    return FRAMES;
}
