// app_edit.os - Text editor (M7). Gap buffer in a global u8 array.
// Opened from Files (Enter / click on a text file) or the START menu (new buffer, saves to \NOTE.TXT).
// Keys: type to insert, ENTER newline, BKSP / DEL delete, arrows move, HOME / END line start/end, CTRL+S or F5 save.
// Display is uppercase (5x7 font has no lowercase); the file keeps the real case. CR bytes are dropped on load.
// HOW TO EXPAND: PGUP/PGDN (scan 9/10), selection + copy/paste, "save as" prompt, undo, multiple files.

const ED_CAP: int = 65536;
let ED_BUF: u8[65536];
let ED_GS: int = 0;          // gap start = cursor
let ED_GE: int = 65536;      // gap end
let ED_TOP: int = 0;         // first visible screen row
let ED_MOD: int = 0;         // 1 = unsaved changes
let ED_MSG: int = 0;         // 0 none, 1 saved, 2 save failed, 3 full
let ED_LINE: u8[256];

function edLen() => int {
    return ED_GS + (ED_CAP - ED_GE);
}

function edAt(i: int) => int {
    if (i < ED_GS) { return ED_BUF[i] as int; }
    return ED_BUF[i + (ED_GE - ED_GS)] as int;
}

function edMoveTo(pos: int) => void {
    let p: int = pos;
    if (p < 0) { p = 0; }
    if (p > edLen()) { p = edLen(); }
    while (ED_GS > p) {
        ED_GS = ED_GS - 1;
        ED_GE = ED_GE - 1;
        ED_BUF[ED_GE] = ED_BUF[ED_GS];
    }
    while (ED_GS < p) {
        ED_BUF[ED_GS] = ED_BUF[ED_GE];
        ED_GS = ED_GS + 1;
        ED_GE = ED_GE + 1;
    }
}

function edInsert(c: int) => void {
    if (ED_GS >= ED_GE) {
        ED_MSG = 3;
        return;
    }
    ED_BUF[ED_GS] = c as u8;
    ED_GS = ED_GS + 1;
    ED_MOD = 1;
}

function edLineStart(pos: int) => int {
    let i: int = pos;
    while (i > 0 && edAt(i - 1) != 10) { i = i - 1; }
    return i;
}

function edLineEnd(pos: int) => int {
    let n: int = edLen();
    let i: int = pos;
    while (i < n && edAt(i) != 10) { i = i + 1; }
    return i;
}

function edLoad() => void {
    ED_GS = 0;
    ED_GE = ED_CAP;
    let p: u8* = U_FBUF as u8*;
    let i: int = 0;
    while (i < U_FLEN && ED_GS < ED_GE) {
        let c: int = p[i] as int;
        if (c != 13) {
            ED_BUF[ED_GS] = c as u8;
            ED_GS = ED_GS + 1;
        }
        i = i + 1;
    }
    edMoveTo(0);
    ED_TOP = 0;
    ED_MOD = 0;
    ED_MSG = 0;
}

function edSave() => void {
    let ok: int = uefiEditSave(addrU8(ED_BUF), ED_GS, addrU8(ED_BUF) + (ED_GE as u64), ED_CAP - ED_GE);
    if (ok != 0) {
        ED_MOD = 0;
        ED_MSG = 1;
    } else {
        ED_MSG = 2;
    }
}

function editKey(uni: int, scan: int) => void {
    ED_MSG = 0;
    if (uni == 0) {
        if (scan == KEY_LEFT) {
            edMoveTo(ED_GS - 1);
        } else if (scan == KEY_RIGHT) {
            edMoveTo(ED_GS + 1);
        } else if (scan == KEY_UP) {
            let ls: int = edLineStart(ED_GS);
            if (ls > 0) {
                let col: int = ED_GS - ls;
                let pls: int = edLineStart(ls - 1);
                let t: int = pls + col;
                if (t > ls - 1) { t = ls - 1; }
                edMoveTo(t);
            }
        } else if (scan == KEY_DOWN) {
            let ls2: int = edLineStart(ED_GS);
            let le: int = edLineEnd(ED_GS);
            if (le < edLen()) {
                let col2: int = ED_GS - ls2;
                let nle: int = edLineEnd(le + 1);
                let t2: int = le + 1 + col2;
                if (t2 > nle) { t2 = nle; }
                edMoveTo(t2);
            }
        } else if (scan == 5) {
            edMoveTo(edLineStart(ED_GS));            // HOME
        } else if (scan == 6) {
            edMoveTo(edLineEnd(ED_GS));              // END
        } else if (scan == 8) {
            if (ED_GE < ED_CAP) {                    // DEL
                ED_GE = ED_GE + 1;
                ED_MOD = 1;
            }
        } else if (scan == 15) {
            edSave();                                // F5
        } else {
            serialWrite(COM1, "edit: unhandled scan=");  // tells us what a key really sends
            serialWriteDec(COM1, scan as u64);
            serialWriteln(COM1, "");
        }
    } else if (uni == 19) {
        edSave();                                    // CTRL+S (firmware sends 0x13)
    } else if (uni == 8) {
        if (ED_GS > 0) {
            ED_GS = ED_GS - 1;
            ED_MOD = 1;
        }
    } else if (uni == 13) {
        edInsert(10);
    } else if (uni == 9) {
        edInsert(32); edInsert(32); edInsert(32); edInsert(32);
    } else if (uni >= 32 && uni <= 126) {
        edInsert(uni);
    } else {
        serialWrite(COM1, "edit: unhandled uni=");
        serialWriteDec(COM1, uni as u64);
        serialWriteln(COM1, "");
    }
    DIRTY = 1;
}

function editDraw(x: int, y: int, w: int, h: int) => void {
    if (U_EDIT_REQ != 0) {
        U_EDIT_REQ = 0;
        edLoad();
    }
    if (U_EDIT_HAS == 0) { uefiEditDefaultPath(); }
    fillRect(x, y, w, h, C_GREY);
    let cols: int = (w - 8) / 6;
    if (cols > 250) { cols = 250; }
    if (cols < 1) { cols = 1; }
    let rows: int = (h - 22) / 10;
    if (rows < 1) { rows = 1; }
    let n: int = edLen();

    // pass 1: screen row of the cursor, then scroll so it is visible
    let row: int = 0;
    let col: int = 0;
    let i: int = 0;
    while (i < ED_GS) {
        if (edAt(i) == 10 || col >= cols) {
            row = row + 1;
            col = 0;
        }
        if (edAt(i) != 10) { col = col + 1; }
        i = i + 1;
    }
    if (col >= cols) { row = row + 1; col = 0; }
    if (row < ED_TOP) { ED_TOP = row; }
    if (row >= ED_TOP + rows) { ED_TOP = row - rows + 1; }
    let crow: int = row;
    let ccol: int = col;

    // pass 2: draw visible rows
    row = 0;
    let len: int = 0;
    i = 0;
    while (i <= n && row < ED_TOP + rows) {
        let c: int = 10;
        if (i < n) { c = edAt(i); }
        if (c >= 97 && c <= 122) { c = c - 32; }
        if (c != 10 && (c < 32 || c > 126)) { c = 32; }
        if (c == 10 || len >= cols || i == n) {
            if (row >= ED_TOP) {
                ED_LINE[len] = 0 as u8;
                drawText(x + 4, y + 4 + (row - ED_TOP) * 10, ED_LINE as char*, C_BLACK, 1);
            }
            row = row + 1;
            len = 0;
            if (c != 10 && i < n) {
                ED_LINE[0] = c as u8;         // wrapped: this char starts the next row
                len = 1;
            }
        } else {
            ED_LINE[len] = c as u8;
            len = len + 1;
        }
        i = i + 1;
    }
    fillRect(x + 4 + ccol * 6, y + 3 + (crow - ED_TOP) * 10, 2, 9, C_RED);

    // status bar
    let sy: int = y + h - 14;
    fillRect(x, sy - 2, w, 16, C_DGREY);
    drawText(x + 4, sy, U_EDIT_NAME as char*, C_BLACK, 1);
    if (ED_MOD != 0) { drawText(x + 4 + 6 * 40, sy, "*", C_RED, 1); }
    drawDec(x + 4 + 6 * 43, sy, n, C_BLACK, 1);
    if (ED_MSG == 1) { drawText(x + 4 + 6 * 52, sy, "SAVED", C_BLACK, 1); }
    if (ED_MSG == 2) { drawText(x + 4 + 6 * 52, sy, "SAVE FAILED", C_RED, 1); }
    if (ED_MSG == 3) { drawText(x + 4 + 6 * 52, sy, "BUFFER FULL", C_RED, 1); }
    drawText(x + w - 6 * 12, sy, "CTRL+S SAVE", C_BLACK, 1);
}
