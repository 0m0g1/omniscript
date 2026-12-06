// n64/n64_main.os  Public API of the core (mirrors the ps1* functions emu.os already calls for PS1).
//   n64Boot(path)            reset + load ROM + HLE boot. false = could not load.
//   n64Frame()               run one video frame (1,562,500 CPU cycles) and refresh the picture. Does nothing but redraw while stopped.
//   n64Width() / n64Height() / n64Pixels()   the picture: RGBA bytes, like ps1Pixels (copy it the way psGrab does)
//   n64SetButton(bit, down)  bit = index in the N64 button mask: 15 A, 14 B, 13 Z, 12 Start, 11 D-Up, 10 D-Down, 9 D-Left, 8 D-Right, 5 L, 4 R, 3 C-Up, 2 C-Down, 1 C-Left, 0 C-Right
//   n64SetStick(x, y)        analog stick, -80..80
//   n64Halted()              true once an n64Todo stopped the core
//   n64Frames() / n64PcStr() / n64PrintPC() / n64SetDebug(on)   debugging, same idea as the ps1 ones

function n64Boot(path: char*) => bool {
    n64Reset();
    RSP_NGFX = 0; RSP_NAUD = 0; RSP_NOTH = 0;           // task counters survive n64Reset, so clear them here
    MI_N_SP = 0; MI_N_SI = 0; MI_N_AI = 0; MI_N_VI = 0; MI_N_PI = 0; MI_N_DP = 0;
    N64_NINT = 0; N64_NINT_TIMER = 0; N64_NINT_MI = 0; N64_NINT_LASTMI = 0; N64_NINT_LASTEPC = 0;
    if (!n64LoadRomFile(path)) { return false; }
    n64HleBoot();
    if (N64_DEBUG) { Console.println("n64: ROM loaded, HLE boot done"); }
    return true;
}

// Diagnostic: one line every 60 frames (first 20 seconds). Shows where the CPU is and what the interrupt controller / RSP / timer look like.
function n64Diag() => void {
    if (!N64_DEBUG) { return; }
    let t: Str.String;
    t.append("n64 diag frame "); t.appendInt(N64_FRAMES);
    t.append(" PC="); n64Hex(&t, N64_PC, 16);
    t.append(" MI_INTR="); n64Hex(&t, MI_INTR, 2);
    t.append(" MI_MASK="); n64Hex(&t, MI_MASK, 2);
    t.append(" SP_STAT="); n64Hex(&t, SP_STATUS, 4);
    t.append(" C0_SR="); n64Hex(&t, N64_C0[C0_STATUS], 8);
    t.append(" CAUSE="); n64Hex(&t, N64_C0[C0_CAUSE], 8);
    t.append(" COUNT="); n64Hex(&t, N64_C0[C0_COUNT], 8);
    t.append(" CMP="); n64Hex(&t, N64_C0[C0_COMPARE], 8);
    t.append(" VI_ORG="); n64Hex(&t, N64_VI[1], 8);
    t.append(" tasks gfx/aud/other="); t.appendInt(RSP_NGFX); t.append("/"); t.appendInt(RSP_NAUD); t.append("/"); t.appendInt(RSP_NOTH);
    t.append(" | ints taken="); t.appendInt(N64_NINT as int);
    t.append(" timer="); t.appendInt(N64_NINT_TIMER as int);
    t.append(" mi="); t.appendInt(N64_NINT_MI as int);
    t.append(" lastMI="); n64Hex(&t, N64_NINT_LASTMI, 2);
    t.append(" lastEPC="); n64Hex(&t, N64_NINT_LASTEPC, 16);
    t.append(" | raised sp/si/ai/vi/pi/dp=");
    t.appendInt(MI_N_SP); t.append("/"); t.appendInt(MI_N_SI); t.append("/"); t.appendInt(MI_N_AI); t.append("/");
    t.appendInt(MI_N_VI); t.append("/"); t.appendInt(MI_N_PI); t.append("/"); t.appendInt(MI_N_DP);
    Console.println(t.cstr());
}

// True when pc is a self branch with a nop delay slot (b / j to itself), either on the branch or on its delay slot: the classic idle thread.
function n64SelfLoopAt(pc: i64) => bool {
    if (pc < -2147483648 || pc >= -1073741824 || (pc & 3) != 0) { return false; }
    let a: int = (pc & 536870911) as int;
    if (a + 8 >= N64_RDRAM_SIZE) { return false; }
    if (n64Be32(N64_RDRAM, a + 4) != 0) { return false; }
    let w: i64 = n64Be32(N64_RDRAM, a);
    if (w == 268500991) { return true; }                               // beq zero, zero, -1  (0x1000FFFF)
    if (w == (134217728 | ((pc >> 2) & 67108863))) { return true; }    // j pc
    return false;
}
function n64SelfLoop(pc: i64) => bool {
    if (n64SelfLoopAt(pc)) { return true; }
    return n64SelfLoopAt(pc - 4);
}

// Set to false to switch the idle-loop skip off completely (if the game ever stops progressing).
let N64_IDLESKIP: bool = true;

function n64Frame() => void {
    if (N64_DEBUG && (N64_FRAMES % 60) == 0 && N64_FRAMES <= 1200) { n64Diag(); }
    N64_FCYC = 0;
    if (!N64_HALT) {
        // Idle-loop skip: the CPU runs in chunks of 60 steps. When a chunk ends on the same PC as the one before, with no store and no
        // interrupt in between, the CPU is spinning (OoT idle thread), and nothing can change before the next interrupt source:
        // the timer (COUNT == COMPARE) or the frame end (AI / VI). The rest of the frame is then skipped (if the timer stays quiet), COUNT advancing as it would.
        let lastPc: i64 = 1;
        let lastNst: i64 = -1;
        let lastNint: i64 = -1;
        let idleN: int = 0;
        let lastSum: i64 = 0;
        while (N64_FCYC < N64_FRAMECYC && !N64_HALT) {
            for (let i: int = 0; i < 60 && !N64_HALT; i = i + 1) { cpuStep(); }
            let sum: i64 = 0;                                       // register fingerprint: a countdown / delay loop changes a register every pass, a real idle loop does not
            for (let r: int = 1; r < 32; r = r + 1) { sum = sum ^ (N64_GPR[r] + (r as i64)); }
            if (N64_PC == lastPc && N64_NST == lastNst && N64_NINT == lastNint && sum == lastSum) { idleN = idleN + 1; } else { idleN = 0; }
            lastPc = N64_PC; lastNst = N64_NST; lastNint = N64_NINT; lastSum = sum;
            if (N64_IDLESKIP && idleN >= 2 && (N64_C0[C0_STATUS] & 7) == 1 && n64SelfLoop(N64_PC)) {      // only with interrupts enabled (the OoT idle thread); a boot-time poll loop is never skipped
                let rem: i64 = (N64_FRAMECYC as i64) - (N64_FCYC as i64);
                let toCmp: i64 = ((N64_C0[C0_COMPARE] - N64_C0[C0_COUNT]) & N64_M32) * 2;
                if (toCmp > rem + 16) {                         // no timer interrupt before the frame ends: skip to the end
                    N64_C0[C0_COUNT] = (N64_C0[C0_COUNT] + (rem >> 1)) & N64_M32;
                    N64_FCYC = N64_FRAMECYC;
                }
                idleN = 0;
            }
        }
    }
    aiFrame();
    viFrame();
    N64_FRAMES = N64_FRAMES + 1;
}

function n64Width() => int { return N64_FBW; }
function n64Height() => int { return N64_FBH; }
function n64Pixels() => u8* { return N64_FB; }
function n64Halted() => bool { return N64_HALT; }
function n64Frames() => int { return N64_FRAMES; }
function n64SetDebug(on: bool) => void { N64_DEBUG = on; }
function n64SetSkipGfx(on: bool) => void { N64_SKIPGFX = on; }     // frame skip: graphics tasks are finished without drawing (never two in a row)

function n64SetButton(bit: int, down: bool) => void {
    if (down) { N64_BTN = N64_BTN | (1 << bit); } else { N64_BTN = N64_BTN & (~(1 << bit)); }
}

function n64SetStick(x: int, y: int) => void {
    N64_STICK_X = x;
    N64_STICK_Y = y;
}

let N64_PCBUF: u8[20];
function n64PcStr() => char* {
    for (let i: int = 0; i < 16; i = i + 1) {
        let nib: int = ((N64_PC >> ((15 - i) * 4)) & 15) as int;
        N64_PCBUF[i] = n64HexCh(nib) as u8;
    }
    N64_PCBUF[16] = 0 as u8;
    return (&N64_PCBUF[0]) as char*;
}

function n64PrintPC() => void { Console.println(n64PcStr()); }
