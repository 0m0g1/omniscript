// app_files.os - File manager (M6). Also holds stubDraw(), the shared "NOT IMPLEMENTED YET" painter
// used by every stub app (this is the first stub file in the include order).
// Keys: UP/DOWN select, ENTER open (dir = enter, file = load into memory), BACKSPACE = parent dir.
// Mouse: click a row to select it, click the selected row again to open it. apps.os routes keys and clicks here.
// Text files (no 0 byte in the first 512 bytes, under 60 KB) open in the editor (M7).
// HOW TO EXPAND: .gb ROMs in emu_host (M8).

function stubDraw(x: int, y: int, w: int, h: int, l1: char*, l2: char*) => void {
    fillRect(x, y, w, h, C_GREY);
    drawText(x + 12, y + 14, "NOT IMPLEMENTED YET", C_RED, 2);
    drawText(x + 12, y + 46, "NEXT STEP:", C_BLACK, 1);
    drawText(x + 12, y + 62, l1, C_BLACK, 1);
    drawText(x + 12, y + 76, l2, C_BLACK, 1);
    drawText(x + 12, y + h - 18, "SEE HOW TO EXPAND AT THE TOP OF THIS FILE", C_DGREY, 1);
}

let FL_INIT: int = 0;
let FL_SEL: int = 0;
let FL_TOP: int = 0;
let FL_ROWS: int = 1;       // visible rows (set by filesDraw, used by filesClick)
let FL_MSG: int = 0;        // 0 none, 1 loaded, 2 error
let FL_PREV: u8[64];        // printable preview of the loaded file

function filesPreview() => void {
    let p: u8* = U_FBUF as u8*;
    let i: int = 0;
    while (i < 48 && i < U_FLEN) {
        let c: int = p[i] as int;
        if (c >= 97 && c <= 122) { c = c - 32; }
        if (c < 32 || c > 126) { c = 46; }
        FL_PREV[i] = c as u8;
        i = i + 1;
    }
    FL_PREV[i] = 0 as u8;
}

// 1 = the loaded file looks like text
function filesIsText() => int {
    if (U_FLEN > 61440) { return 0; }
    let p: u8* = U_FBUF as u8*;
    let i: int = 0;
    while (i < U_FLEN && i < 512) {
        if ((p[i] as int) == 0) { return 0; }
        i = i + 1;
    }
    return 1;
}

function filesOpenSel() => void {
    let r: int = uefiFileEnter(FL_SEL);
    if (r == 1) {
        FL_SEL = 0;
        FL_TOP = 0;
    } else if (r == 2) {
        FL_MSG = 1;
        filesPreview();
        if (filesIsText() != 0) {
            uefiEditStage();
            REQ_OPEN = APP_EDIT;
        }
    } else {
        FL_MSG = 2;
    }
}

function filesKey(uni: int, scan: int) => void {
    if (FL_INIT == 0) { return; }
    if (uni == 0 && scan == KEY_UP && FL_SEL > 0) {
        FL_SEL = FL_SEL - 1;
    } else if (uni == 0 && scan == KEY_DOWN && FL_SEL < FILE_COUNT - 1) {
        FL_SEL = FL_SEL + 1;
    } else if (uni == 8) {
        uefiFileUp();
        FL_SEL = 0;
        FL_TOP = 0;
    } else if (uni == 13) {
        filesOpenSel();
    }
    DIRTY = 1;
}

// lx, ly = client-area position of a button-down. Rows start at 22 and are 12 px tall (see filesDraw).
function filesClick(lx: int, ly: int) => void {
    if (FL_INIT == 0 || ly < 20) { return; }
    let i: int = (ly - 20) / 12;
    if (i >= FL_ROWS) { return; }
    let e: int = FL_TOP + i;
    if (e >= FILE_COUNT) { return; }
    if (e == FL_SEL) {
        filesOpenSel();
    } else {
        FL_SEL = e;
    }
    DIRTY = 1;
}

function filesDraw(x: int, y: int, w: int, h: int) => void {
    if (FL_INIT == 0) {
        FL_INIT = 1;
        uefiFileList();
    }
    fillRect(x, y, w, h, C_GREY);
    drawText(x + 8, y + 6, U_PATH_DISP as char*, C_BLACK, 1);
    if (U_FS_ERR == 1) {
        drawText(x + 8, y + 24, "NO FILE SYSTEM FOUND (SEE SERIAL LOG)", C_RED, 1);
        return;
    }
    let rows: int = (h - 60) / 12;
    if (rows < 1) { rows = 1; }
    FL_ROWS = rows;
    if (FL_SEL < FL_TOP) { FL_TOP = FL_SEL; }
    if (FL_SEL >= FL_TOP + rows) { FL_TOP = FL_SEL - rows + 1; }
    let i: int = 0;
    while (i < rows && FL_TOP + i < FILE_COUNT) {
        let e: int = FL_TOP + i;
        let ry: int = y + 22 + i * 12;
        let col: int = C_BLACK;
        if (e == FL_SEL) {
            fillRect(x + 4, ry - 2, w - 8, 11, C_DGREY);
            col = C_RED;
        }
        if (FILE_DIR[e] != 0) {
            drawText(x + 8, ry, "<DIR>", col, 1);
        } else {
            drawDec(x + 8, ry, FILE_SIZE[e], col, 1);
        }
        drawText(x + 80, ry, (addrU8(FILE_DISP) + (e as u64) * 64) as char*, col, 1);
        i = i + 1;
    }
    if (FILE_COUNT == 0) {
        drawText(x + 8, y + 22, "(EMPTY)", C_DGREY, 1);
    }
    let fy: int = y + h - 34;
    if (FL_MSG == 1) {
        drawText(x + 8, fy, "LOADED BYTES:", C_BLACK, 1);
        drawDec(x + 8 + 14 * 6, fy, U_FLEN, C_BLACK, 1);
        drawText(x + 8, fy + 10, FL_PREV as char*, C_DGREY, 1);
    }
    if (FL_MSG == 2) {
        drawText(x + 8, fy, "OPEN FAILED, ERR:", C_RED, 1);
        drawDec(x + 8 + 18 * 6, fy, U_FS_ERR, C_RED, 1);
    }
    drawText(x + 8, y + h - 12, "CLICK/UP/DOWN SELECT  CLICK AGAIN/ENTER OPEN  BKSP UP", C_DGREY, 1);
}
