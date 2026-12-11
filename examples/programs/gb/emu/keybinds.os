// [emu] examples/programs/gb/emu/keybinds.os: key bindings, settings.txt save / load. Included by emu.os (textual paste, order matters).
// ---- key bindings (GLFW key codes), one set per profile, saved in settings.txt ----
// Actions 0-9 are the buttons: 0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select 7 Start 8 L 9 R (L / R: GBA only).
// 10 fast-forward (hold) 11 save state 12 load state 13 pause 14 reset 15 mute 16 colour palette.
// 17 Triangle 18 Square 19 L2 20 R2 (PlayStation only; appended so old settings.txt files keep working).
// 21 C-Up 22 C-Down 23 C-Left 24 C-Right 25 Z trigger 26 D-pad Up 27 D-pad Down 28 D-pad Left 29 D-pad Right (Nintendo 64 only).
// N64: actions 0-3 (Right Left Up Down) drive the ANALOG STICK, 4 = A, 5 = B, 6 and 25 = Z, 7 = Start, 8 = L, 9 = R. The N64 D-pad has its own keys (26-29).
// settings.txt order: binds 0..20 | auto-resume | binds 21..29 (so files from before the N64 core stay valid).
const NBASE: int = 21;
let NACT: int = 30;
let BIND: int[32];
let SNUM: int[48];
let KN: u8[4];

function defaultBinds() => void {
    BIND[0] = 262; BIND[1] = 263; BIND[2] = 265; BIND[3] = 264;
    BIND[4] = 90;  BIND[5] = 88;  BIND[6] = 259; BIND[7] = 257;
    BIND[8] = 65;  BIND[9] = 83;
    BIND[10] = 258; BIND[11] = 294; BIND[12] = 297;
    BIND[13] = 80; BIND[14] = 82; BIND[15] = 77; BIND[16] = 67;
    BIND[17] = 87;  BIND[18] = 68;  BIND[19] = 81;  BIND[20] = 69;     // W triangle, D square, Q L2, E R2
    BIND[21] = 73;  BIND[22] = 75;  BIND[23] = 74;  BIND[24] = 76;     // N64 C buttons: I up, K down, J left, L right
    BIND[25] = 32;                                                     // N64 Z trigger: Space
    BIND[26] = 84;  BIND[27] = 71;  BIND[28] = 70;  BIND[29] = 72;     // N64 D-pad: T up, G down, F left, H right
}

function defaultSettings() => void {
    G_PAL = 0;
    G_MUTE = 0;
    G_PAD = 1;
    G_SORT = 0;
    G_FILT = -1;
    G_RESUME = 1;
    defaultBinds();
}

function actionName(i: int) => char* {
    let n: char* = "Right / stick";
    if (i == 1) { n = "Left / stick"; }
    if (i == 2) { n = "Up / stick"; }
    if (i == 3) { n = "Down / stick"; }
    if (i == 4) { n = "A / Cross"; }
    if (i == 5) { n = "B / Circle"; }
    if (i == 6) { n = "Select"; }
    if (i == 7) { n = "Start"; }
    if (i == 8) { n = "L / L1"; }
    if (i == 9) { n = "R / R1"; }
    if (i == 10) { n = "Fast-forward (hold)"; }
    if (i == 11) { n = "Save state"; }
    if (i == 12) { n = "Load state"; }
    if (i == 13) { n = "Pause"; }
    if (i == 14) { n = "Reset"; }
    if (i == 15) { n = "Mute"; }
    if (i == 16) { n = "Colour palette"; }
    if (i == 17) { n = "Triangle (PS1)"; }
    if (i == 18) { n = "Square (PS1)"; }
    if (i == 19) { n = "L2 (PS1)"; }
    if (i == 20) { n = "R2 (PS1)"; }
    if (i == 21) { n = "C-Up (N64)"; }
    if (i == 22) { n = "C-Down (N64)"; }
    if (i == 23) { n = "C-Left (N64)"; }
    if (i == 24) { n = "C-Right (N64)"; }
    if (i == 25) { n = "Z trigger (N64)"; }
    if (i == 26) { n = "D-pad Up (N64)"; }
    if (i == 27) { n = "D-pad Down (N64)"; }
    if (i == 28) { n = "D-pad Left (N64)"; }
    if (i == 29) { n = "D-pad Right (N64)"; }
    return n;
}

// Appends a readable name for a GLFW key code.
function keyName(code: int, out: Str.String*) => void {
    if (code == 32) {
        out.append("Space");
    } else if (code >= 33 && code <= 96) {
        KN[0] = code as u8;
        KN[1] = 0 as u8;
        out.append((&KN[0]) as char*);
    } else if (code >= 290 && code <= 314) {
        out.append("F");
        out.appendInt(code - 289);
    } else if (code >= 320 && code <= 329) {
        out.append("Num ");
        out.appendInt(code - 320);
    } else if (code == 256) { out.append("Esc");
    } else if (code == 257) { out.append("Enter");
    } else if (code == 258) { out.append("Tab");
    } else if (code == 259) { out.append("Backspace");
    } else if (code == 260) { out.append("Insert");
    } else if (code == 261) { out.append("Delete");
    } else if (code == 262) { out.append("Right arrow");
    } else if (code == 263) { out.append("Left arrow");
    } else if (code == 264) { out.append("Down arrow");
    } else if (code == 265) { out.append("Up arrow");
    } else if (code == 266) { out.append("Page up");
    } else if (code == 267) { out.append("Page down");
    } else if (code == 268) { out.append("Home");
    } else if (code == 269) { out.append("End");
    } else if (code == 340) { out.append("Left Shift");
    } else if (code == 341) { out.append("Left Ctrl");
    } else if (code == 342) { out.append("Left Alt");
    } else if (code == 344) { out.append("Right Shift");
    } else if (code == 345) { out.append("Right Ctrl");
    } else if (code == 346) { out.append("Right Alt");
    } else {
        out.append("Key ");
        out.appendInt(code);
    }
}

// <data>/profiles/<n>/settings.txt, one line: pal|mute|pad|sort|filter+1|bind0|bind1|...
function settingsSave() => void {
    let out: Str.String;
    out.appendInt(G_PAL);
    out.append("|");
    out.appendInt(G_MUTE);
    out.append("|");
    out.appendInt(G_PAD);
    out.append("|");
    out.appendInt(G_SORT);
    out.append("|");
    out.appendInt(G_FILT + 1);
    for (let k: int = 0; k < NBASE; k = k + 1) {
        out.append("|");
        out.appendInt(BIND[k]);
    }
    out.append("|");
    out.appendInt(G_RESUME + 1);
    for (let k: int = NBASE; k < NACT; k = k + 1) {
        out.append("|");
        out.appendInt(BIND[k]);
    }
    out.append("\n");
    let sp: Str.String;
    profDirStr(PROF, &sp);
    sp.append("/settings.txt");
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(out.cstr() as void*, out.len as u64);
        f.close();
    }
}

// Reads settings.txt into the G_* settings and BIND. Missing fields keep their current (default) value.
function settingsLoad() => bool {
    let ok: bool = false;
    let n: int = 0;
    for (let k: int = 0; k < 48; k = k + 1) { SNUM[k] = 0; }
    let sp: Str.String;
    profDirStr(PROF, &sp);
    sp.append("/settings.txt");
    let f: IO.File;
    if (f.open(sp.cstr(), IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 262144) {
            let got: u64 = f.readBytes(LIBBUF as void*, sz as u64);
            n = got as int;
            ok = true;
        }
        f.close();
    }
    if (ok) {
        let pos: int = 0;
        let fld: int = 0;
        let go: bool = true;
        while (go && pos < n) {
            let b: int = LIBBUF[pos];
            pos = pos + 1;
            if (b == 10) {
                go = false;
            } else if (b == 124) {
                if (fld < 47) { fld = fld + 1; }
            } else if (b >= 48 && b <= 57) {
                SNUM[fld] = SNUM[fld] * 10 + (b - 48);
            }
        }
        G_PAL = SNUM[0] % 4;
        G_MUTE = SNUM[1] % 2;
        G_PAD = SNUM[2] % 2;
        G_SORT = SNUM[3] % 3;
        G_FILT = SNUM[4] - 1;
        if (G_FILT > 5) { G_FILT = -1; }
        for (let k: int = 0; k < NBASE; k = k + 1) {
            let v: int = SNUM[5 + k];
            if (v >= 32 && v <= 348) { BIND[k] = v; }
        }
        if (SNUM[5 + NBASE] == 1) { G_RESUME = 0; }
        if (SNUM[5 + NBASE] == 2) { G_RESUME = 1; }
        for (let k: int = NBASE; k < NACT; k = k + 1) {
            let v: int = SNUM[6 + k];                 // after the auto-resume field
            if (v >= 32 && v <= 348) { BIND[k] = v; }
        }
    }
    return ok;
}
