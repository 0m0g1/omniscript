// apps.os - app dispatcher. wm.os talks to apps ONLY through these five functions (switch on const app ids;
// fn-pointer tables are avoided on purpose). Every app function is called from here, so a broken app fails the build.
// Apps never call wm.os: to open another app they set REQ_OPEN (see app_term.os), main.os opens it.
// HOW TO EXPAND: new app = add a `case APP_xxx:` to each function it needs (default does nothing).
//   win = the window slot; unused today (single instance per app), index per-app state arrays by it for multi-instance.

function appInit(id: int, win: int) => void {
    switch (id) {
        case APP_TERM:
            termInit(win);
            break;
        default:
            break;
    }
}

function appDraw(id: int, win: int, x: int, y: int, w: int, h: int) => void {
    switch (id) {
        case APP_ABOUT:
            aboutDraw(x, y, w, h);
            break;
        case APP_TERM:
            termDraw(x, y, w, h);
            break;
        case APP_FILES:
            filesDraw(x, y, w, h);
            break;
        case APP_EDIT:
            editDraw(x, y, w, h);
            break;
        case APP_MON:
            monDraw(x, y, w, h);
            break;
        case APP_SET:
            setDraw(x, y, w, h);
            break;
        case APP_GB:
            emuHostDraw(x, y, w, h);
            break;
        default:
            break;
    }
}

function appKey(id: int, win: int, uni: int, scan: int) => void {
    switch (id) {
        case APP_TERM:
            termKey(uni, scan);
            break;
        case APP_FILES:
            filesKey(uni, scan);
            break;
        case APP_EDIT:
            editKey(uni, scan);
            break;
        case APP_GB:
            emuHostKey(uni, scan);
            break;
        default:
            break;
    }
}

// lx, ly = position inside the window's client area; kind: 0 = button down, 1 = button up.
function appMouse(id: int, win: int, lx: int, ly: int, kind: int) => void {
    switch (id) {
        case APP_SET:
            if (kind == 1) {
                setClick(lx, ly);
            }
            break;
        case APP_FILES:
            if (kind == 0) {
                filesClick(lx, ly);
            }
            break;
        default:
            break;
    }
}

function appClose(id: int, win: int) => void {
    switch (id) {
        case APP_TERM:
            termClose();
            break;
        default:
            break;
    }
}
