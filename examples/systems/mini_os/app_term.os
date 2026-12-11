// app_term.os - Terminal. Typed line, scrollback, commands: help clear ver echo mem apps open <name>.
// State is per-app globals (single instance). Log = 22 rows x 64 cols of u8 (0 = empty cell).
// Input is stored lower-case (the font draws upper-case anyway) so command matching is simple.
// HOW TO EXPAND: add a command = one more `if (termHas("name") != 0) { ...; handled = 1; }` block in termExec.
//   Arguments start at index len(name)+1 of TERM_LINE. History (up/down) = keep old lines in a second u8 array.
//   Multiple terminals: index every TERM_* array by the window slot passed to termInit.

const TERM_ROWS: int = 22;      // keep in step with the array sizes below (22 * 64 = 1408)
const TERM_COLS: int = 64;

let TERM_LOG: u8[1408];
let TERM_LINE: u8[72];
let TERM_NUM: u8[12];
let TERM_ROW: int = 0;
let TERM_COL: int = 0;
let TERM_LEN: int = 0;

function termNewline() => void {
    TERM_COL = 0;
    TERM_ROW = TERM_ROW + 1;
    if (TERM_ROW >= 22) {
        let i: int = 0;
        while (i < 1344) {
            TERM_LOG[i] = TERM_LOG[i + 64];
            i = i + 1;
        }
        while (i < 1408) {
            TERM_LOG[i] = 0 as u8;
            i = i + 1;
        }
        TERM_ROW = 21;
    }
}

function termPutc(c: int) => void {
    if (c == 10) {
        termNewline();
        return;
    }
    if (TERM_COL >= 64) {
        termNewline();
    }
    TERM_LOG[TERM_ROW * 64 + TERM_COL] = c as u8;
    TERM_COL = TERM_COL + 1;
}

function termPrint(s: char*) => void {
    let i: int = 0;
    while ((s[i] as int) != 0) {
        termPutc(s[i] as int);
        i = i + 1;
    }
}

function termPrintln(s: char*) => void {
    termPrint(s);
    termNewline();
}

function termPutDec(n: int) => void {
    let v: int = n;
    if (v < 0) {
        termPutc(45);
        v = 0 - v;
    }
    if (v == 0) {
        termPutc(48);
        return;
    }
    let k: int = 0;
    while (v > 0) {
        TERM_NUM[k] = (48 + v % 10) as u8;
        v = v / 10;
        k = k + 1;
    }
    while (k > 0) {
        k = k - 1;
        termPutc(TERM_NUM[k] as int);
    }
}

function termClear() => void {
    let i: int = 0;
    while (i < 1408) {
        TERM_LOG[i] = 0 as u8;
        i = i + 1;
    }
    TERM_ROW = 0;
    TERM_COL = 0;
}

function termInit(win: int) => void {
    termClear();
    TERM_LEN = 0;
    TERM_LINE[0] = 0 as u8;
    termPrintln("OMNISCRIPT OS TERMINAL");
    termPrintln("TYPE HELP FOR COMMANDS.");
}

function termClose() => void {
    TERM_LEN = 0;
    TERM_LINE[0] = 0 as u8;
}

// 1 when the line starts with `name` followed by end-of-line or a space.
function termHas(name: char*) => int {
    let i: int = 0;
    while ((name[i] as int) != 0) {
        if ((TERM_LINE[i] as int) != (name[i] as int)) {
            return 0;
        }
        i = i + 1;
    }
    let nx: int = TERM_LINE[i] as int;
    if (nx == 0 || nx == 32) {
        return 1;
    }
    return 0;
}

// 1 when the text from index `start` to the end of the line equals `name`.
function termArgIs(start: int, name: char*) => int {
    let i: int = 0;
    while ((name[i] as int) != 0) {
        if ((TERM_LINE[start + i] as int) != (name[i] as int)) {
            return 0;
        }
        i = i + 1;
    }
    if ((TERM_LINE[start + i] as int) == 0) {
        return 1;
    }
    return 0;
}

function termOpenCmd() => void {
    if (TERM_LEN <= 5) {
        termPrintln("USAGE: OPEN <NAME>   (SEE APPS)");
        return;
    }
    let id: int = 0;
    if (termArgIs(5, "about") != 0) { id = APP_ABOUT; }
    if (termArgIs(5, "terminal") != 0 || termArgIs(5, "term") != 0) { id = APP_TERM; }
    if (termArgIs(5, "files") != 0) { id = APP_FILES; }
    if (termArgIs(5, "editor") != 0 || termArgIs(5, "edit") != 0) { id = APP_EDIT; }
    if (termArgIs(5, "monitor") != 0 || termArgIs(5, "mon") != 0) { id = APP_MON; }
    if (termArgIs(5, "settings") != 0 || termArgIs(5, "set") != 0) { id = APP_SET; }
    if (termArgIs(5, "gb") != 0) { id = APP_GB; }
    if (id == 0) {
        termPrintln("NO SUCH APP. TYPE APPS.");
        return;
    }
    REQ_OPEN = id;
    termPrint("OPENING ");
    termPrintln(appName(id));
}

function termExec() => void {
    termPrint("> ");
    let i: int = 0;
    while (i < TERM_LEN) {
        termPutc(TERM_LINE[i] as int);
        i = i + 1;
    }
    termNewline();
    if (TERM_LEN == 0) {
        return;
    }
    let handled: int = 0;
    if (termHas("help") != 0) {
        termPrintln("HELP CLEAR VER ECHO <TEXT> MEM APPS");
        termPrintln("OPEN <NAME>  (ABOUT TERMINAL FILES EDITOR");
        termPrintln("              MONITOR SETTINGS GB)");
        handled = 1;
    }
    if (termHas("clear") != 0) {
        termClear();
        handled = 1;
    }
    if (termHas("ver") != 0) {
        termPrintln("OMNISCRIPT OS M5 (UEFI X64)");
        handled = 1;
    }
    if (termHas("echo") != 0) {
        let k: int = 5;
        while (k < TERM_LEN) {
            termPutc(TERM_LINE[k] as int);
            k = k + 1;
        }
        termNewline();
        handled = 1;
    }
    if (termHas("mem") != 0) {
        termPrint("POOL: ");
        termPutDec(memUsedKB());
        termPrint("K USED OF ");
        termPutDec(memTotalKB());
        termPrintln("K");
        handled = 1;
    }
    if (termHas("apps") != 0) {
        let a: int = 1;
        while (a <= APP_COUNT) {
            termPutDec(a);
            termPutc(32);
            termPrintln(appName(a));
            a = a + 1;
        }
        handled = 1;
    }
    if (termHas("open") != 0) {
        termOpenCmd();
        handled = 1;
    }
    if (handled == 0) {
        termPrintln("UNKNOWN COMMAND. TYPE HELP.");
    }
}

function termKey(uni: int, scan: int) => void {
    if (uni == 13) {
        termExec();
        TERM_LEN = 0;
        TERM_LINE[0] = 0 as u8;
        return;
    }
    if (uni == 8) {
        if (TERM_LEN > 0) {
            TERM_LEN = TERM_LEN - 1;
            TERM_LINE[TERM_LEN] = 0 as u8;
        }
        return;
    }
    if (uni >= 32 && uni < 127 && TERM_LEN < 60) {
        let c: int = uni;
        if (c >= 65 && c <= 90) { c = c + 32; }
        TERM_LINE[TERM_LEN] = c as u8;
        TERM_LEN = TERM_LEN + 1;
        TERM_LINE[TERM_LEN] = 0 as u8;
    }
}

function termDraw(x: int, y: int, w: int, h: int) => void {
    fillRect(x, y, w, h, C_TERM_BG);
    let r: int = 0;
    while (r < 22) {
        let base: int = r * 64;
        let c: int = 0;
        while (c < 64 && (TERM_LOG[base + c] as int) != 0) {
            drawChar(x + 4 + c * 6, y + 4 + r * 10, TERM_LOG[base + c] as int, C_TERM_FG, 1);
            c = c + 1;
        }
        r = r + 1;
    }
    let py: int = y + 4 + 22 * 10 + 2;
    drawText(x + 4, py, "> ", C_TERM_FG, 1);
    drawBytes(x + 16, py, TERM_LINE, TERM_LEN, C_WHITE, 1);
    drawChar(x + 16 + TERM_LEN * 6, py, 95, C_TERM_FG, 1);
}
