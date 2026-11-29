// ps1/ps1_main.os  machine reset, device scheduling, frame loop and the public API. Include last.
// Timing is approximate: every instruction counts as 2 CPU cycles, devices are advanced in batches.
// Public API:  ps1Init(biosPath)  ps1Reset()  ps1LoadExe(path)  ps1SetButton(b, down)  ps1Frame()
// Video output: FB (RGBA), FBW x FBH, updated once per ps1Frame().

const CYC_PER_INSTR: i64 = 2;
const DEV_BATCH: i64 = 128;              // cycles between device updates
const FRAME_NTSC: i64 = 564480;          // 33868800 / 60
const FRAME_PAL: i64 = 677376;           // 33868800 / 50

let DEV_ACC: i64 = 0;

function irqReset() => void {
    ISTAT = 0;
    IMASK = 0;
}

function memClear() => void {
    for (let i: int = 0; i < 2097152; i = i + 1) { RAM[i] = 0 as u8; }
    for (let i: int = 0; i < 1024; i = i + 1) { SCR[i] = 0 as u8; }
    for (let i: int = 0; i < 524288; i = i + 1) { VRAM[i] = 0 as u16; }
    for (let i: int = 0; i < 262144; i = i + 1) { SPU_RAM[i] = 0 as u16; }
    for (let i: int = 0; i < 1228800; i = i + 1) { FB[i] = 0 as u8; }
    for (let i: int = 0; i < 16; i = i + 1) { MEMCTL[i] = 0; }
    RAMSIZE = 2952;
}

// Resets the whole machine. The BIOS ROM is kept.
function ps1Reset() => void {
    memClear();
    cpuReset();
    irqReset();
    gpuReset();
    dmaReset();
    timerReset();
    cdromReset();
    spuReset();
    padReset();
    gteInit();
    DEV_ACC = 0;
    FRAMES = 0;
    EXE_PENDING = false;
}

// Call once at start-up. Returns true with a real BIOS, false when the stub is used.
function ps1Init(biosPath: char*) => bool {
    let ok: bool = biosLoad(biosPath);
    ps1Reset();
    return ok;
}

// Resets, then loads a PS-X EXE. With a BIOS it starts when the BIOS reaches SHELL_PC.
function ps1LoadExe(path: char*) => bool {
    ps1Reset();
    if (!exeRead(path)) { return false; }
    if (HAVE_BIOS) {
        EXE_PENDING = true;
    } else {
        stubKernel();
        SR = 0x40000000;                 // COP2 usable, interrupts off, vectors in RAM
        R[29] = 2149580544;              // default stack 0x801FFF00 (the header may override it)
        R[30] = R[29];
        exeApply();
    }
    return true;
}

function ps1Devices(cyc: i64) => void {
    timerAdv(cyc);
    cdromStep(cyc);
    padStep(cyc);
    spuStep(cyc);
}

// Runs the machine for about `cycles` CPU cycles. DMA needs no ticking (transfers finish inside dmaWrite).
function ps1Run(cycles: i64) => void {
    let n: i64 = cycles / CYC_PER_INSTR;
    for (let i: i64 = 0; i < n; i = i + 1) {
        cpuStep();
        if (EXE_PENDING && PC == SHELL_PC) { exeApply(); }
        DEV_ACC = DEV_ACC + CYC_PER_INSTR;
        if (DEV_ACC >= DEV_BATCH) {
            ps1Devices(DEV_ACC);
            DEV_ACC = 0;
        }
    }
}

// One video frame: active lines, then VBLANK (IRQ0). 240 of 263 lines NTSC, 288 of 314 PAL.
function ps1Frame() => void {
    let total: i64 = FRAME_NTSC;
    let active: i64 = (FRAME_NTSC * 240) / 263;
    if (VMODE != 0) {
        total = FRAME_PAL;
        active = (FRAME_PAL * 288) / 314;
    }
    ps1Run(active);
    gpuFrame();                          // picture as it stands when blanking starts
    irqRaise(0);
    cpuIrqCheck();
    timerVBlank();
    ps1Run(total - active);
    FRAMES = FRAMES + 1;
}

function ps1SetButton(b: int, pressed: bool) => void {
    padSetButton(b, pressed);
}
