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

function n64Frame() => void {
    if (N64_DEBUG && (N64_FRAMES % 60) == 0 && N64_FRAMES <= 1200) { n64Diag(); }
    N64_FCYC = 0;
    if (!N64_HALT) {
        while (N64_FCYC < N64_FRAMECYC && !N64_HALT) { cpuStep(); }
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
