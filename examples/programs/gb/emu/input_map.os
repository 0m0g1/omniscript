// [emu] examples/programs/gb/emu/input_map.os: texture clear, native pad bit mapping. Included by emu.os (textual paste, order matters).
function clearTex(pen: C.Pen2D*) => void {
    for (let j: int = 0; j < 48; j = j + 1) {
        if (TEXI[j] != 0) { pen.freeImage(TEXI[j]); }
        TEXI[j] = 0;
        TEXS[j] = -1;
    }
}

// Universal button ids: 0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select 7 Start 8 L 9 R, PS1 only: 17 Triangle 18 Square 19 L2 20 R2. Returns the core's joypad index, -1 if none.
function nativeBit(kind: int, u: int) => int {
    let b: int = -1;
    if (kind == 4) {
        // bits of the N64 button mask (n64/n64_si_pif.os): 15 A 14 B 13 Z 12 Start 11-8 D-pad U D L R, 5 L, 4 R, 3-0 C-U C-D C-L C-R.
        // Actions 0-3 are the analog stick (handled separately, bits 16-19 of the key word), so they have no button bit here.
        if (u == 4) { b = 15; }
        if (u == 5) { b = 14; }
        if (u == 6) { b = 13; }              // Select key / on-screen button = Z
        if (u == 7) { b = 12; }
        if (u == 8) { b = 5; }
        if (u == 9) { b = 4; }
        if (u == 21) { b = 3; }
        if (u == 22) { b = 2; }
        if (u == 23) { b = 1; }
        if (u == 24) { b = 0; }
        if (u == 25) { b = 13; }
        if (u == 26) { b = 11; }
        if (u == 27) { b = 10; }
        if (u == 28) { b = 9; }
        if (u == 29) { b = 8; }
    } else if (kind == 3) {
        if (u == 0) { b = 5; }
        if (u == 1) { b = 7; }
        if (u == 2) { b = 4; }
        if (u == 3) { b = 6; }
        if (u == 4) { b = 14; }              // A = cross
        if (u == 5) { b = 13; }              // B = circle
        if (u == 6) { b = 0; }
        if (u == 7) { b = 3; }
        if (u == 8) { b = 10; }              // L1
        if (u == 9) { b = 11; }              // R1
        if (u == 17) { b = 12; }             // Triangle
        if (u == 18) { b = 15; }             // Square
        if (u == 19) { b = 8; }              // L2
        if (u == 20) { b = 9; }              // R2
    } else if (kind == 2) {
        if (u == 0) { b = 4; }
        if (u == 1) { b = 5; }
        if (u == 2) { b = 6; }
        if (u == 3) { b = 7; }
        if (u == 4) { b = 0; }
        if (u == 5) { b = 1; }
        if (u == 6) { b = 2; }
        if (u == 7) { b = 3; }
        if (u == 8) { b = 9; }
        if (u == 9) { b = 8; }
    } else {
        if (u < 8) { b = u; }
    }
    return b;
}

function padHit(n: UI.Node*) => bool {
    return n.active || (n.hover && G_MOUSE);
}

function padBit(kind: int, u: int, n: UI.Node*) => int {
    let m: int = 0;
    if (n.active || (n.hover && G_MOUSE)) {
        let b: int = nativeBit(kind, u);
        if (b >= 0) { m = 1 << b; }
    }
    return m;
}
