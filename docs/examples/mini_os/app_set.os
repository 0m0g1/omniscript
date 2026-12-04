// app_set.os - Settings. REAL (M9 part 2): wallpaper colour swatches.
// Needs TWO small edits elsewhere (see wm_patch.txt and the apps.os note):
//   1. wm.os wmCompose uses SET_WALL instead of C_DESKTOP.
//   2. apps.os appMouse must call setClick(x, y) for APP_SET when kind == 1 (button up).
// HOW TO EXPAND: theme toggle, mouse speed (global copy of MOUSE_MUL read by input.os).

let SET_WALL: int = C_DESKTOP;
let SET_COUNT: int = 6;
let SET_COL: int[6];
let SET_INIT: int = 0;

function setInitColors() => void {
    SET_COL[0] = C_DESKTOP;
    SET_COL[1] = 0x00103020;
    SET_COL[2] = 0x00301828;
    SET_COL[3] = 0x00282828;
    SET_COL[4] = 0x00203860;
    SET_COL[5] = 0x00403010;
    SET_INIT = 1;
}

function setDraw(x: int, y: int, w: int, h: int) => void {
    if (SET_INIT == 0) { setInitColors(); }
    fillRect(x, y, w, h, C_GREY);
    drawText(x + 12, y + 12, "WALLPAPER COLOR", C_BLACK, 1);
    let i: int = 0;
    while (i < SET_COUNT) {
        let sx: int = x + 12 + i * 40;
        fillRect(sx, y + 32, 32, 32, SET_COL[i]);
        let bc: int = C_BLACK;
        if (SET_COL[i] == SET_WALL) { bc = C_WHITE; }
        strokeRect(sx, y + 32, 32, 32, bc);
        i = i + 1;
    }
    drawText(x + 12, y + 80, "CLICK A SWATCH.", C_DGREY, 1);
}

// x, y are CLIENT coordinates (as passed by wm.os appMouse).
function setClick(x: int, y: int) => void {
    if (SET_INIT == 0) { setInitColors(); }
    if (y < 32 || y >= 64) { return; }
    let i: int = (x - 12) / 40;
    let off: int = (x - 12) % 40;
    if (x >= 12 && i >= 0 && i < SET_COUNT && off < 32) {
        SET_WALL = SET_COL[i];
        DIRTY = 1;
    }
}
