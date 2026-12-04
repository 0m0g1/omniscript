// wm.os - window manager: window table, z-order, focus, drag, close, minimise, desktop, taskbar, START menu.
// The WM never knows what apps do: it only calls appInit / appDraw / appKey / appMouse / appClose (apps.os).
// Window table = parallel global arrays indexed by slot (0..15). ZORDER[0] = bottom, ZORDER[Z_COUNT-1] = top (focus).
// Window rect (WIN_X/Y/W/H) includes the title bar; client area = below TITLE_H, inside a 1 px border.
// Mouse events arrive from main.os: kind 0 = down, 1 = up, 2 = move.
// HOW TO EXPAND: resize handle (drag the bottom-right corner), double-click title = maximise, desktop icons,
//   wallpaper from SET_WALL (app_set.os is included before this file), dirty rectangles instead of full recompose.

const MENU_W: int = 150;
const MENU_ITEM_H: int = 24;
const START_X: int = 4;
const START_W: int = 64;
const TB_BTN_X0: int = 76;
const TB_BTN_W: int = 100;
const TB_BTN_STEP: int = 104;

let WIN_USED: int[16];
let WIN_APP: int[16];
let WIN_X: int[16];
let WIN_Y: int[16];
let WIN_W: int[16];
let WIN_H: int[16];
let WIN_MIN: int[16];
let ZORDER: int[16];
let Z_COUNT: int = 0;
let DRAG_WIN: int = -1;
let DRAG_DX: int = 0;
let DRAG_DY: int = 0;
let MENU_OPEN: int = 0;

function wmInit() => void {
    let i: int = 0;
    while (i < 16) {
        WIN_USED[i] = 0;
        WIN_MIN[i] = 0;
        ZORDER[i] = 0;
        i = i + 1;
    }
    Z_COUNT = 0;
    DRAG_WIN = 0 - 1;
    MENU_OPEN = 0;
    WIN_OPEN = 0;
}

function wmFindApp(app: int) => int {
    let i: int = 0;
    while (i < 16) {
        if (WIN_USED[i] != 0 && WIN_APP[i] == app) {
            return i;
        }
        i = i + 1;
    }
    return 0 - 1;
}

function wmFreeSlot() => int {
    let i: int = 0;
    while (i < 16) {
        if (WIN_USED[i] == 0) {
            return i;
        }
        i = i + 1;
    }
    return 0 - 1;
}

// Top-most window that is not minimised (the focused one), or -1.
function wmFocusSlot() => int {
    let k: int = Z_COUNT - 1;
    while (k >= 0) {
        let s: int = ZORDER[k];
        if (WIN_MIN[s] == 0) {
            return s;
        }
        k = k - 1;
    }
    return 0 - 1;
}

function wmRaise(slot: int) => void {
    let k: int = 0;
    while (k < Z_COUNT && ZORDER[k] != slot) {
        k = k + 1;
    }
    if (k >= Z_COUNT) {
        return;
    }
    while (k < Z_COUNT - 1) {
        ZORDER[k] = ZORDER[k + 1];
        k = k + 1;
    }
    ZORDER[Z_COUNT - 1] = slot;
}

// Minimise = hide it and send it to the bottom of the z-order so focus moves to the next window.
function wmMinimize(slot: int) => void {
    WIN_MIN[slot] = 1;
    let k: int = 0;
    while (k < Z_COUNT && ZORDER[k] != slot) {
        k = k + 1;
    }
    if (k >= Z_COUNT) {
        return;
    }
    while (k > 0) {
        ZORDER[k] = ZORDER[k - 1];
        k = k - 1;
    }
    ZORDER[0] = slot;
}

function wmClose(slot: int) => void {
    appClose(WIN_APP[slot], slot);
    WIN_USED[slot] = 0;
    WIN_MIN[slot] = 0;
    let k: int = 0;
    while (k < Z_COUNT && ZORDER[k] != slot) {
        k = k + 1;
    }
    while (k < Z_COUNT - 1) {
        ZORDER[k] = ZORDER[k + 1];
        k = k + 1;
    }
    if (Z_COUNT > 0) {
        Z_COUNT = Z_COUNT - 1;
    }
    WIN_OPEN = Z_COUNT;
    if (DRAG_WIN == slot) {
        DRAG_WIN = 0 - 1;
    }
    DIRTY = 1;
}

// Default total window size (title bar included) per app.
function wmAppW(app: int) => int {
    let w: int = 400;
    switch (app) {
        case APP_ABOUT:
            w = 380;
            break;
        case APP_TERM:
            w = 396;
            break;
        default:
            break;
    }
    return w;
}

function wmAppH(app: int) => int {
    let h: int = 220;
    switch (app) {
        case APP_ABOUT:
            h = 200;
            break;
        case APP_TERM:
            h = 265;
            break;
        default:
            break;
    }
    return h;
}

// Open an app (single instance: if it is already open it is restored and focused).
function wmOpen(app: int) => void {
    if (app <= 0 || app > APP_COUNT) {
        return;
    }
    let ex: int = wmFindApp(app);
    if (ex >= 0) {
        WIN_MIN[ex] = 0;
        wmRaise(ex);
        MENU_OPEN = 0;
        DIRTY = 1;
        return;
    }
    let s: int = wmFreeSlot();
    if (s < 0) {
        return;
    }
    let w: int = wmAppW(app);
    let h: int = wmAppH(app);
    let off: int = (Z_COUNT % 6) * 28;
    let x: int = 60 + off;
    let y: int = 40 + off;
    if (x + w > GF_W) { x = GF_W - w; }
    if (x < 0) { x = 0; }
    if (y + h > GF_H - TASKBAR_H) { y = GF_H - TASKBAR_H - h; }
    if (y < 0) { y = 0; }
    WIN_USED[s] = 1;
    WIN_APP[s] = app;
    WIN_X[s] = x;
    WIN_Y[s] = y;
    WIN_W[s] = w;
    WIN_H[s] = h;
    WIN_MIN[s] = 0;
    ZORDER[Z_COUNT] = s;
    Z_COUNT = Z_COUNT + 1;
    WIN_OPEN = Z_COUNT;
    MENU_OPEN = 0;
    appInit(app, s);
    DIRTY = 1;
}

// Top-most visible window under (x, y), or -1.
function wmHit(x: int, y: int) => int {
    let k: int = Z_COUNT - 1;
    while (k >= 0) {
        let s: int = ZORDER[k];
        if (WIN_MIN[s] == 0 && x >= WIN_X[s] && x < WIN_X[s] + WIN_W[s] && y >= WIN_Y[s] && y < WIN_Y[s] + WIN_H[s]) {
            return s;
        }
        k = k - 1;
    }
    return 0 - 1;
}

// Slot of the n-th open window in slot order (the order of the taskbar buttons), or -1.
function wmNthWindow(n: int) => int {
    let c: int = 0;
    let i: int = 0;
    while (i < 16) {
        if (WIN_USED[i] != 0) {
            if (c == n) {
                return i;
            }
            c = c + 1;
        }
        i = i + 1;
    }
    return 0 - 1;
}

function wmMenuH() => int {
    return APP_COUNT * MENU_ITEM_H + 4;
}

function wmMenuY() => int {
    return GF_H - TASKBAR_H - wmMenuH();
}

// ---------------------------------------------------------------- drawing

function wmDrawWindow(s: int, active: int) => void {
    let x: int = WIN_X[s];
    let y: int = WIN_Y[s];
    let w: int = WIN_W[s];
    let h: int = WIN_H[s];
    gfxClipReset();
    fillRect(x + 4, y + 4, w, h, 0x00101018);
    fillRect(x, y, w, h, C_GREY);
    let tc: int = C_TITLE_OFF;
    if (active != 0) { tc = C_TITLE_ACT; }
    fillRect(x, y, w, TITLE_H, tc);
    drawText(x + 8, y + 8, appName(WIN_APP[s]), C_WHITE, 1);
    fillRect(x + w - 44, y + 3, 18, 18, C_DGREY);
    drawText(x + w - 44 + 6, y + 8, "_", C_WHITE, 1);
    fillRect(x + w - 22, y + 3, 18, 18, C_CLOSE);
    drawText(x + w - 22 + 6, y + 8, "X", C_WHITE, 1);
    let cx: int = x + 1;
    let cy: int = y + TITLE_H;
    let cw: int = w - 2;
    let ch: int = h - TITLE_H - 1;
    gfxClipSet(cx, cy, cw, ch);
    appDraw(WIN_APP[s], s, cx, cy, cw, ch);
    gfxClipReset();
    strokeRect(x, y, w, h, C_BLACK);
}

function wmDrawTaskbar() => void {
    gfxClipReset();
    let ty: int = GF_H - TASKBAR_H;
    fillRect(0, ty, GF_W, TASKBAR_H, C_BAR);
    fillRect(0, ty, GF_W, 1, C_WHITE);
    let sc: int = C_TITLE_OFF;
    let stc: int = C_WHITE;
    if (MENU_OPEN != 0) {
        sc = C_HILITE;
        stc = C_BLACK;
    }
    fillRect(START_X, ty + 4, START_W, 24, sc);
    strokeRect(START_X, ty + 4, START_W, 24, C_WHITE);
    drawText(START_X + 14, ty + 12, "START", stc, 1);

    let focus: int = wmFocusSlot();
    let n: int = 0;
    let s: int = 0;
    while (s < 16) {
        if (WIN_USED[s] != 0) {
            let bx: int = TB_BTN_X0 + n * TB_BTN_STEP;
            if (bx + TB_BTN_W < GF_W - 110) {
                let bc: int = C_TITLE_OFF;
                let tcol: int = C_WHITE;
                if (s == focus) {
                    bc = C_HILITE;
                    tcol = C_BLACK;
                }
                fillRect(bx, ty + 4, TB_BTN_W, 24, bc);
                strokeRect(bx, ty + 4, TB_BTN_W, 24, C_WHITE);
                drawText(bx + 8, ty + 12, appName(WIN_APP[s]), tcol, 1);
            }
            n = n + 1;
        }
        s = s + 1;
    }

    // clock = seconds since boot (real time comes with uefiTimeNow, M9)
    drawText(GF_W - 100, ty + 12, "UP ", C_WHITE, 1);
    let dw: int = drawDec(GF_W - 100 + 18, ty + 12, TICKS / 100, C_WHITE, 1);
    drawText(GF_W - 100 + 18 + dw, ty + 12, "S", C_WHITE, 1);
}

function wmDrawMenu() => void {
    gfxClipReset();
    let my: int = wmMenuY();
    let mh: int = wmMenuH();
    fillRect(START_X, my, MENU_W, mh, C_MENU);
    strokeRect(START_X, my, MENU_W, mh, C_BLACK);
    let i: int = 0;
    while (i < APP_COUNT) {
        let iy: int = my + 2 + i * MENU_ITEM_H;
        if (CUR_X >= START_X && CUR_X < START_X + MENU_W && CUR_Y >= iy && CUR_Y < iy + MENU_ITEM_H) {
            fillRect(START_X + 2, iy, MENU_W - 4, MENU_ITEM_H, C_HILITE);
        }
        drawText(START_X + 12, iy + 8, appName(i + 1), C_BLACK, 1);
        i = i + 1;
    }
}

// Recompose the whole screen into the backbuffer (main.os then calls gfxPresent).
function wmCompose() => void {
    gfxClipReset();
    fillRect(0, 0, GF_W, GF_H, SET_WALL);
    drawText(16, 16, "OMNISCRIPT OS", C_WHITE, 3);
    drawText(16, 48, "CLICK START. DRAG TITLE BARS.", C_GREY, 1);
    let focus: int = wmFocusSlot();
    let k: int = 0;
    while (k < Z_COUNT) {
        let s: int = ZORDER[k];
        if (WIN_MIN[s] == 0) {
            let act: int = 0;
            if (s == focus) { act = 1; }
            wmDrawWindow(s, act);
        }
        k = k + 1;
    }
    wmDrawTaskbar();
    if (MENU_OPEN != 0) {
        wmDrawMenu();
    }
}

// ---------------------------------------------------------------- input

function wmKey(uni: int, scan: int) => void {
    if (uni == 0 && scan == KEY_ESC && MENU_OPEN != 0) {
        MENU_OPEN = 0;
        DIRTY = 1;
        return;
    }
    let s: int = wmFocusSlot();
    if (s >= 0) {
        appKey(WIN_APP[s], s, uni, scan);
    }
    DIRTY = 1;
}

function wmMouseDown(x: int, y: int) => void {
    let tby: int = GF_H - TASKBAR_H;

    // START button toggles the menu
    if (y >= tby && x >= START_X && x < START_X + START_W) {
        MENU_OPEN = 1 - MENU_OPEN;
        DIRTY = 1;
        return;
    }

    // START menu: pick an app, or click elsewhere to dismiss it
    if (MENU_OPEN != 0) {
        let my: int = wmMenuY();
        if (x >= START_X && x < START_X + MENU_W && y >= my + 2 && y < my + 2 + APP_COUNT * MENU_ITEM_H) {
            let idx: int = (y - my - 2) / MENU_ITEM_H;
            MENU_OPEN = 0;
            wmOpen(idx + 1);
            DIRTY = 1;
            return;
        }
        MENU_OPEN = 0;
        DIRTY = 1;
    }

    // taskbar window buttons
    if (y >= tby) {
        if (x >= TB_BTN_X0) {
            let n: int = (x - TB_BTN_X0) / TB_BTN_STEP;
            let ts: int = wmNthWindow(n);
            if (ts >= 0) {
                if (WIN_MIN[ts] == 0 && ts == wmFocusSlot()) {
                    wmMinimize(ts);
                } else {
                    WIN_MIN[ts] = 0;
                    wmRaise(ts);
                }
                DIRTY = 1;
            }
        }
        return;
    }

    // windows
    let s: int = wmHit(x, y);
    if (s < 0) {
        return;
    }
    wmRaise(s);
    DIRTY = 1;
    let wx: int = WIN_X[s];
    let wy: int = WIN_Y[s];
    let ww: int = WIN_W[s];
    if (y < wy + TITLE_H) {
        if (x >= wx + ww - 22 && x < wx + ww - 4) {
            wmClose(s);
            return;
        }
        if (x >= wx + ww - 44 && x < wx + ww - 26) {
            wmMinimize(s);
            return;
        }
        DRAG_WIN = s;
        DRAG_DX = x - wx;
        DRAG_DY = y - wy;
        return;
    }
    appMouse(WIN_APP[s], s, x - wx - 1, y - wy - TITLE_H, 0);
}

function wmMouseMove(x: int, y: int) => void {
    if (DRAG_WIN >= 0) {
        let s: int = DRAG_WIN;
        let nx: int = x - DRAG_DX;
        let ny: int = y - DRAG_DY;
        let maxY: int = GF_H - TASKBAR_H - TITLE_H;
        if (ny < 0) { ny = 0; }
        if (ny > maxY) { ny = maxY; }
        if (nx < 40 - WIN_W[s]) { nx = 40 - WIN_W[s]; }
        if (nx > GF_W - 40) { nx = GF_W - 40; }
        WIN_X[s] = nx;
        WIN_Y[s] = ny;
        DIRTY = 1;
        return;
    }
    if (MENU_OPEN != 0) {
        DIRTY = 1;      // hover highlight
    }
}

function wmMouseUp(x: int, y: int) => void {
    if (DRAG_WIN >= 0) {
        DRAG_WIN = 0 - 1;
        return;
    }
    let s: int = wmHit(x, y);
    if (s >= 0 && y >= WIN_Y[s] + TITLE_H) {
        appMouse(WIN_APP[s], s, x - WIN_X[s] - 1, y - WIN_Y[s] - TITLE_H, 1);
    }
}

// kind: 0 = button down, 1 = button up, 2 = move
function wmMouse(kind: int, x: int, y: int) => void {
    if (kind == 0) {
        wmMouseDown(x, y);
    }
    if (kind == 1) {
        wmMouseUp(x, y);
    }
    if (kind == 2) {
        wmMouseMove(x, y);
    }
}
