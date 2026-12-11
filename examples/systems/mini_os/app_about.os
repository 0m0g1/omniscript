// app_about.os - About window + appName() (app titles; used by app_term.os, wm.os).
// Included BEFORE app_term.os because the terminal calls appName().
// HOW TO EXPAND: add a case for every new app id in appName(); add lines to aboutDraw to show more system info.

function appName(id: int) => char* {
    let s: char* = "?";
    switch (id) {
        case APP_ABOUT:
            s = "ABOUT";
            break;
        case APP_TERM:
            s = "TERMINAL";
            break;
        case APP_FILES:
            s = "FILES";
            break;
        case APP_EDIT:
            s = "EDITOR";
            break;
        case APP_MON:
            s = "MONITOR";
            break;
        case APP_SET:
            s = "SETTINGS";
            break;
        case APP_GB:
            s = "GAME BOY";
            break;
        default:
            break;
    }
    return s;
}

function aboutDraw(x: int, y: int, w: int, h: int) => void {
    fillRect(x, y, w, h, C_GREY);
    drawText(x + 12, y + 12, "OMNISCRIPT OS M5", C_BLACK, 2);
    drawText(x + 12, y + 40, "A FREESTANDING UEFI OS WRITTEN ONLY", C_BLACK, 1);
    drawText(x + 12, y + 54, "IN OMNISCRIPT. NO LIBC, NO RUNTIME.", C_BLACK, 1);

    drawText(x + 12, y + 80, "RESOLUTION:", C_BLACK, 1);
    let wdt: int = drawDec(x + 12 + 12 * 6, y + 80, GF_W, C_BLACK, 1);
    drawText(x + 12 + 12 * 6 + wdt, y + 80, "X", C_BLACK, 1);
    drawDec(x + 12 + 12 * 6 + wdt + 8, y + 80, GF_H, C_BLACK, 1);

    let pm: char* = "KEYBOARD (ARROWS + TAB = CLICK)";
    if (HAS_REL != 0) { pm = "RELATIVE MOUSE"; }
    if (HAS_ABS != 0) { pm = "ABSOLUTE POINTER (TABLET)"; }
    drawText(x + 12, y + 96, "POINTER:", C_BLACK, 1);
    drawText(x + 12 + 9 * 6, y + 96, pm, C_BLACK, 1);

    drawText(x + 12, y + 112, "UPTIME (S):", C_BLACK, 1);
    drawDec(x + 12 + 12 * 6, y + 112, TICKS / 100, C_BLACK, 1);

    drawText(x + 12, y + 128, "WINDOWS OPEN:", C_BLACK, 1);
    drawDec(x + 12 + 14 * 6, y + 128, WIN_OPEN, C_BLACK, 1);

    drawText(x + 12, y + 160, "CLICK START FOR MORE APPS.", C_DGREY, 1);
}
