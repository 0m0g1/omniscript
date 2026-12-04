// emu_host.os - Emulator window contract + GB/GBC/GBA/PS1 sections. STUB (M8, M11, M12).
// apps.os calls emuHostDraw / emuHostKey for APP_GB, so this file is compiled and checked on every build.
//
// CONTRACT (what every emulator must provide):
//   emuInit(kind, romPtr, romLen) -> 1 ok / 0 fail      emuFrame()  run one video frame
//   emuFramebuffer() -> u32* (0x00RRGGBB pixels)        emuWidth(), emuHeight()
//   emuKey(button, down)                                 buttons are the EMU_KEY_* consts below
//
// HOW TO EXPAND (M8, Game Boy):
//  1. FIRST probe that gb.os compiles under --target uefi (does it touch the stdlib?). If it does, report a minimal repro.
//  2. include gb.os in main.os BEFORE this file. Hold the machine in a global (`let GBM: Mod.GameBoy;`).
//  3. emuInit: copy the ROM (loaded via uefi.os in M6) into the core, return 1.
//  4. emuFrame: run N cycles (one video frame); emuFramebuffer returns the core's 160x144 u32 buffer.
//  5. emuHostDraw: gfxBlit(fb, 160, 144, x + 8, y + 8, 2) is already below; just make emuFramebuffer return a real pointer.
//  6. emuHostKey: map arrows/Z/X/Enter/Shift to emuKey(). Until M10 (PS/2) only key-down arrives, so press = tap.

const EMU_NONE: int = 0;
const EMU_GB: int = 1;
const EMU_GBC: int = 2;
const EMU_GBA: int = 3;
const EMU_PS1: int = 4;

const EMU_KEY_UP: int = 1;
const EMU_KEY_DOWN: int = 2;
const EMU_KEY_LEFT: int = 3;
const EMU_KEY_RIGHT: int = 4;
const EMU_KEY_A: int = 5;
const EMU_KEY_B: int = 6;
const EMU_KEY_START: int = 7;
const EMU_KEY_SELECT: int = 8;

let EMU_KIND: int = 0;
let EMU_LAST_KEY: int = 0;

function emuInit(kind: int, romPtr: u64, romLen: int) => int {
    EMU_KIND = kind;
    return 0;       // M8: load the ROM into the core
}

function emuFrame() => void {
    // M8: run one video frame of emulation
}

function emuFramebuffer() => u32* {
    return nullptr; // M8: return the core's pixel buffer
}

function emuWidth() => int {
    return 160;
}

function emuHeight() => int {
    return 144;
}

function emuKey(button: int, down: int) => void {
    EMU_LAST_KEY = button;
}

function emuHostKey(uni: int, scan: int) => void {
    if (uni == 0 && scan == KEY_UP) { emuKey(EMU_KEY_UP, 1); }
    if (uni == 0 && scan == KEY_DOWN) { emuKey(EMU_KEY_DOWN, 1); }
    if (uni == 0 && scan == KEY_LEFT) { emuKey(EMU_KEY_LEFT, 1); }
    if (uni == 0 && scan == KEY_RIGHT) { emuKey(EMU_KEY_RIGHT, 1); }
    if (uni == 13) { emuKey(EMU_KEY_START, 1); }
}

function emuHostDraw(x: int, y: int, w: int, h: int) => void {
    stubDraw(x, y, w, h, "WRAP GB.OS HERE (M8): LOAD ROM, EMUFRAME,", "THEN GFXBLIT THE 160X144 FRAME.");
    drawText(x + 12, y + 104, "FRAME SIZE:", C_BLACK, 1);
    let ew: int = drawDec(x + 12 + 12 * 6, y + 104, emuWidth(), C_BLACK, 1);
    drawText(x + 12 + 12 * 6 + ew, y + 104, "X", C_BLACK, 1);
    drawDec(x + 12 + 12 * 6 + ew + 8, y + 104, emuHeight(), C_BLACK, 1);
    if (emuInit(EMU_GB, 0 as u64, 0) != 0) {
        emuFrame();
        let fbp: u32* = emuFramebuffer();
        if ((fbp as u64) != 0) {
            gfxBlit(fbp, emuWidth(), emuHeight(), x + 8, y + 8, 2);
        }
    }
}
