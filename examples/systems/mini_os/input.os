// examples/systems/mini_os/input.os
// input.os - event ring buffer, keyboard + pointer polling, cursor state.
// Pointer priority: absolute (QEMU usb-tablet), then relative (PS/2 style mouse), else keyboard fallback:
// arrows move the cursor 8 px, TAB = left click, F3 = hold/release button (drag), F2 = toggle keyboard cursor.
// HOW TO EXPAND: scroll wheel (Z), right button events, key repeat, held-key state (needs M10 PS/2).

let EV_T: int[64];
let EV_A: int[64];
let EV_B: int[64];
let EV_C: int[64];
let EV_HEAD: int = 0;
let EV_TAIL: int = 0;
let EVO_T: int = 0;
let EVO_A: int = 0;
let EVO_B: int = 0;
let EVO_C: int = 0;

let CUR_X: int = 0;
let CUR_Y: int = 0;
let BTN: int = 0;
let HAS_ABS: int = 0;
let HAS_REL: int = 0;
let KBD_CUR: int = 0;     // F2 toggles: arrows move the cursor, TAB clicks
let DBG_N: int = 0;       // serial-log the first raw pointer samples
let ABS_N: int = 0;       // successful absolute samples so far
let REL_N: int = 0;       // successful relative samples so far
let PTR_T: int = 0;       // pollPointer call counter (for the heartbeat log)

function evPush(t: int, a: int, b: int, c: int) => void {
    let nx: int = (EV_HEAD + 1) % 64;
    if (nx == EV_TAIL) {
        return;
    }
    EV_T[EV_HEAD] = t;
    EV_A[EV_HEAD] = a;
    EV_B[EV_HEAD] = b;
    EV_C[EV_HEAD] = c;
    EV_HEAD = nx;
}

// 1 = event in EVO_*, 0 = queue empty
function evPop() => int {
    if (EV_TAIL == EV_HEAD) {
        return 0;
    }
    EVO_T = EV_T[EV_TAIL];
    EVO_A = EV_A[EV_TAIL];
    EVO_B = EV_B[EV_TAIL];
    EVO_C = EV_C[EV_TAIL];
    EV_TAIL = (EV_TAIL + 1) % 64;
    return 1;
}

function inputInit() => void {
    uefiInitPointers();
    if (U_ABS != 0) { HAS_ABS = 1; }
    if (U_REL != 0) { HAS_REL = 1; }
    CUR_X = GF_W / 2;
    CUR_Y = GF_H / 2;
}

function pointerApply(nx: int, ny: int, nb: int) => void {
    let x: int = nx;
    let y: int = ny;
    if (x < 0) { x = 0; }
    if (y < 0) { y = 0; }
    if (x > GF_W - 1) { x = GF_W - 1; }
    if (y > GF_H - 1) { y = GF_H - 1; }
    let moved: int = 0;
    if (x != CUR_X || y != CUR_Y) { moved = 1; }
    CUR_X = x;
    CUR_Y = y;
    if (nb != 0 && BTN == 0) {
        BTN = 1;
        evPush(EV_MDOWN, CUR_X, CUR_Y, 1);
    } else {
        if (nb == 0 && BTN != 0) {
            BTN = 0;
            evPush(EV_MUP, CUR_X, CUR_Y, 0);
        } else {
            if (moved != 0) {
                evPush(EV_MMOVE, CUR_X, CUR_Y, BTN);
            }
        }
    }
}

function pollKeyboard() => void {
    let n: int = 0;
    let got: int = uefiReadKey();
    while (got != 0 && n < 16) {
        let useKbd: int = 0;
        if (HAS_ABS == 0 && HAS_REL == 0) { useKbd = 1; }
        if (KBD_CUR != 0) { useKbd = 1; }
        let special: int = 0;
        if (KEY_UNI == 0) { special = KEY_SCAN; }
        if (special == 12) {
            KBD_CUR = 1 - KBD_CUR;          // F2: toggle keyboard cursor
            DIRTY = 1;
        } else if (useKbd == 0) {
            evPush(EV_KEY, KEY_UNI, KEY_SCAN, 0);
        } else if (special == 13) {
            pointerApply(CUR_X, CUR_Y, 1 - BTN);   // F3: hold / release the left button (drag)
        } else if (special == KEY_UP) {
            pointerApply(CUR_X, CUR_Y - 8, BTN);
        } else if (special == KEY_DOWN) {
            pointerApply(CUR_X, CUR_Y + 8, BTN);
        } else if (special == KEY_LEFT) {
            pointerApply(CUR_X - 8, CUR_Y, BTN);
        } else if (special == KEY_RIGHT) {
            pointerApply(CUR_X + 8, CUR_Y, BTN);
        } else if (KEY_UNI == 9) {
            pointerApply(CUR_X, CUR_Y, 1);  // TAB: click
            pointerApply(CUR_X, CUR_Y, 0);
        } else {
            evPush(EV_KEY, KEY_UNI, KEY_SCAN, 0);
        }
        n = n + 1;
        got = uefiReadKey();
    }
}

// UEFI INT32 stored in a u32 slot -> signed int (a plain `u32 as int` would give +4294967295 for -1).
function sx32(v: u32) => int {
    let d: i64 = v as i64;
    let big: i64 = 65536;
    big = big * big;
    if ((v >> 31) != 0) {
        d = d - big;
    }
    return d as int;
}

// Polls BOTH pointer protocols every frame. OVMF's console splitter always publishes an absolute pointer
// even when no tablet is attached (it then only returns NOT_READY), so a found protocol is no proof it works.
function pollPointer() => void {
    PTR_T = PTR_T + 1;
    // (rescan removed: stock OVMF has no USB/PS2 mouse driver, so the handle count never changes.
    //  The real mouse is read from the i8042 aux port by ps2MousePoll() in main.os.)
    if (KBD_CUR != 0) {
        return;         // F2 debug mode: the arrow keys own the cursor
    }
    if (HAS_ABS != 0) {
        if (uefiAbsPoll() != 0) {
            let sx: i64 = U_AST[0] as i64;
            let sy: i64 = U_AST[1] as i64;
            let mx: int = ((sx * (GF_W as i64)) / ((ABS_MAXX as i64) + 1)) as int;
            let my: int = ((sy * (GF_H as i64)) / ((ABS_MAXY as i64) + 1)) as int;
            let nb: int = (U_AST[3] & 1) as int;
            ABS_N = ABS_N + 1;
            if (DBG_N < 12) {
                serialWrite(COM1, "abs x=");
                serialWriteDec(COM1, U_AST[0]);
                serialWrite(COM1, " y=");
                serialWriteDec(COM1, U_AST[1]);
                serialWrite(COM1, " max=");
                serialWriteDec(COM1, ABS_MAXX);
                serialWrite(COM1, " btn=");
                serialWriteDec(COM1, nb as u64);
                serialWriteln(COM1, "");
                DBG_N = DBG_N + 1;
            }
            pointerApply(mx, my, nb);
        }
    }
    if (HAS_REL != 0) {
        if (uefiRelPoll() != 0) {
            let dx: int = sx32(U_RST[0]);
            let dy: int = sx32(U_RST[1]);
            let nb: int = (U_RST[3] & 0xFF) as int;
            if (nb != 0) { nb = 1; }
            REL_N = REL_N + 1;
            if (DBG_N < 12) {
                serialWrite(COM1, "rel dx=");
                if (dx < 0) {
                    serialWrite(COM1, "-");
                    serialWriteDec(COM1, (0 - dx) as u64);
                } else {
                    serialWriteDec(COM1, dx as u64);
                }
                serialWrite(COM1, " dy=");
                if (dy < 0) {
                    serialWrite(COM1, "-");
                    serialWriteDec(COM1, (0 - dy) as u64);
                } else {
                    serialWriteDec(COM1, dy as u64);
                }
                serialWrite(COM1, " btn=");
                serialWriteDec(COM1, nb as u64);
                serialWriteln(COM1, "");
                DBG_N = DBG_N + 1;
            }
            pointerApply(CUR_X + dx * MOUSE_MUL, CUR_Y + dy * MOUSE_MUL, nb);
        }
    }
    // Heartbeat on the serial log (about every 5 s, first 6 times): status 0 ok, 6 not ready, 7 device error.
    if ((PTR_T % 500) == 0 && PTR_T <= 3000) {
        serialWrite(COM1, "ptr: abs st=");
        serialWriteDec(COM1, U_ABS_ST as u64);
        serialWrite(COM1, " n=");
        serialWriteDec(COM1, ABS_N as u64);
        serialWrite(COM1, " | rel st=");
        serialWriteDec(COM1, U_REL_ST as u64);
        serialWrite(COM1, " n=");
        serialWriteDec(COM1, REL_N as u64);
        serialWriteln(COM1, "");
    }
}
