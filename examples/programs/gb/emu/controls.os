// [emu] examples/programs/gb/emu/controls.os: data-driven on-screen controls. Included by emu.os after ui_helpers.os (textual paste).
//
// A core does not own any buttons: it DESCRIBES the controls it needs (ctlSpec below fills the CT_* table, one row per widget) and
// the app builds them from a fixed pool of nodes. A widget is a button, a d-pad (4 buttons) or an analog/digital stick, anchored to a
// corner/edge of the control area, with a separate position for portrait and landscape.
//
//   portrait   the area is a panel of height CT_PH under the picture
//   landscape  the area is the whole window under the title bar; the controls float over the picture's black side bars
//
// Anchors: offsets are insets from the anchored edge (positive = towards the middle); for TC / BC the x offset is from the centre.
// To give a new core controls: add a branch in ctlSpec (later: read the same rows from a plugin's layout file).
//
// Actions (the `act` of a button) are the logical indices used everywhere else:
//   0 Right 1 Left 2 Up 3 Down 4 A 5 B 6 Select/Z 7 Start 8 L 9 R 17 Tri 18 Sq 19 L2 20 R2 21..24 C-Up C-Down C-Left C-Right

let CA_TL: int = 0; let CA_TC: int = 1; let CA_TR: int = 2; let CA_BL: int = 3; let CA_BC: int = 4; let CA_BR: int = 5;
let CW_BUTTON: int = 0;     // one button: act, label, round, w, h
let CW_DPAD: int = 1;       // four buttons (acts 0..3) in a plus shape, 200 x 164
let CW_STICK: int = 2;      // drag circle (w x w): outputs acts 0..3 (analog bits on N64)

let CT_MAX: int = 40;
let CT_N: int = 0;
let CT_PH: int = 230;                 // portrait panel height (without the Android nav bar inset)
let CT_KIND: int = -1;                // the core the table was filled for
let CT_TYPE: int[40]; let CT_ACT: int[40]; let CT_LABEL: char*[40]; let CT_ROUND: int[40]; let CT_W: int[40]; let CT_H: int[40];
let CT_PA: int[40]; let CT_PX: int[40]; let CT_PY: int[40];      // portrait: anchor, x offset, y offset
let CT_LA: int[40]; let CT_LX: int[40]; let CT_LY: int[40];      // landscape

function ctlAdd(type: int, act: int, label: char*, round: int, w: int, h: int, pa: int, px: int, py: int, la: int, lx: int, ly: int) => void {
    if (CT_N >= CT_MAX) { return; }
    let i: int = CT_N;
    CT_TYPE[i] = type; CT_ACT[i] = act; CT_LABEL[i] = label; CT_ROUND[i] = round; CT_W[i] = w; CT_H[i] = h;
    CT_PA[i] = pa; CT_PX[i] = px; CT_PY[i] = py; CT_LA[i] = la; CT_LX[i] = lx; CT_LY[i] = ly;
    CT_N = CT_N + 1;
}

// Face buttons A (upper right) and B (lower left of it), 76 px round. y = top offset of the cluster in portrait.
function ctlFace(a: int, b: int, la: char*, lb: char*, y: int) => void {
    ctlAdd(CW_BUTTON, a, la, 1, 76, 76, CA_TR, 10, y,       CA_BR, 12, 92);
    ctlAdd(CW_BUTTON, b, lb, 1, 76, 76, CA_TR, 96, y + 80,  CA_BR, 98, 12);
}

function ctlSelStart(sel: int, la: char*, lb: char*) => void {
    ctlAdd(CW_BUTTON, sel, la, 0, 110, 40, CA_BC, 0 - 60, 8, CA_BC, 0 - 60, 8);
    ctlAdd(CW_BUTTON, 7, lb, 0, 110, 40, CA_BC, 60, 8, CA_BC, 60, 8);
}

function ctlSpec(kind: int) => void {
    CT_KIND = kind;
    CT_N = 0;
    if (kind <= 1) {                                   // Game Boy / Game Boy Color
        CT_PH = 228;
        ctlAdd(CW_DPAD, 0, "", 0, 200, 164, CA_TL, 10, 8, CA_BL, 12, 8);
        ctlFace(4, 5, "A", "B", 8);
        ctlSelStart(6, "Select", "Start");
    } else if (kind == 2) {                            // Game Boy Advance
        CT_PH = 276;
        ctlAdd(CW_BUTTON, 8, "L", 0, 110, 40, CA_TL, 10, 8, CA_TL, 10, 8);
        ctlAdd(CW_BUTTON, 9, "R", 0, 110, 40, CA_TR, 10, 8, CA_TR, 10, 8);
        ctlAdd(CW_DPAD, 0, "", 0, 200, 164, CA_TL, 10, 56, CA_BL, 12, 8);
        ctlFace(4, 5, "A", "B", 56);
        ctlSelStart(6, "Select", "Start");
    } else if (kind == 3) {                            // PlayStation
        CT_PH = 316;
        ctlAdd(CW_BUTTON, 8, "L1", 0, 110, 40, CA_TL, 10, 8, CA_TL, 10, 8);
        ctlAdd(CW_BUTTON, 9, "R1", 0, 110, 40, CA_TR, 10, 8, CA_TR, 10, 8);
        ctlAdd(CW_BUTTON, 19, "L2", 0, 110, 40, CA_TL, 10, 52, CA_TL, 10, 56);
        ctlAdd(CW_BUTTON, 20, "R2", 0, 110, 40, CA_TR, 10, 52, CA_TR, 10, 56);
        ctlAdd(CW_DPAD, 0, "", 0, 200, 164, CA_TL, 10, 100, CA_BL, 12, 8);
        ctlAdd(CW_BUTTON, 17, "Tri", 1, 76, 76, CA_TR, 96, 100, CA_BR, 98, 92);
        ctlAdd(CW_BUTTON, 4, "X", 1, 76, 76, CA_TR, 10, 100 + 0, CA_BR, 12, 92);
        ctlAdd(CW_BUTTON, 5, "O", 1, 76, 76, CA_TR, 96, 180, CA_BR, 98, 12);
        ctlAdd(CW_BUTTON, 18, "Sq", 1, 76, 76, CA_TR, 10, 180, CA_BR, 12, 12);
        ctlSelStart(6, "Select", "Start");
    } else {                                           // Nintendo 64: stick + C buttons
        CT_PH = 312;
        ctlAdd(CW_BUTTON, 8, "L", 0, 110, 40, CA_TL, 10, 8, CA_TL, 10, 8);
        ctlAdd(CW_BUTTON, 9, "R", 0, 110, 40, CA_TR, 10, 8, CA_TR, 10, 8);
        ctlAdd(CW_BUTTON, 6, "Z", 0, 110, 40, CA_TL, 10, 52, CA_TL, 10, 56);
        ctlAdd(CW_BUTTON, 21, "C^", 0, 52, 40, CA_TC, 0 - 87, 52, CA_TC, 0 - 87, 8);
        ctlAdd(CW_BUTTON, 22, "Cv", 0, 52, 40, CA_TC, 0 - 29, 52, CA_TC, 0 - 29, 8);
        ctlAdd(CW_BUTTON, 23, "C<", 0, 52, 40, CA_TC, 29, 52, CA_TC, 29, 8);
        ctlAdd(CW_BUTTON, 24, "C>", 0, 52, 40, CA_TC, 87, 52, CA_TC, 87, 8);
        ctlAdd(CW_STICK, 0, "", 1, 150, 150, CA_TL, 30, 104, CA_BL, 30, 20);
        ctlFace(4, 5, "A", "B", 104);
        ctlAdd(CW_BUTTON, 7, "Start", 0, 110, 40, CA_BC, 0, 8, CA_BC, 0, 8);
    }
}

// ---- node pool (built once; ctlApply assigns the nodes to the current core's widgets) ----
let CN: UI.Node*[40];         // button nodes
let CN_ACT: int[40];          // action of each pool button (-1 = unused)
let CN_USED: int = 0;
let PADN: UI.Node*[30];       // pad node by action, for the key-highlight code (nullptr = none)
let STK_BASE: UI.Node* = nullptr;
let STK_THUMB: UI.Node* = nullptr;
let STK_ON: bool = false;     // the drag started inside the stick
let STK_MASK: int = 0;        // bit0 right, bit1 left, bit2 up, bit3 down
let STK_R: int = 75;
let STK_CX: float = 0.0; let STK_CY: float = 0.0;

function ctlInit(padRow: UI.Node*) => void {
    for (let i: int = 0; i < 40; i = i + 1) {
        let b: UI.Node* = mkBtn(padRow, "");
        b.setAttr("class", "padb");
        b.setAttr("hidden", "hidden");
        CN[i] = b;
        CN_ACT[i] = 0 - 1;
    }
    STK_BASE = padRow.box();
    STK_BASE.setAttr("hidden", "hidden");
    STK_THUMB = STK_BASE.box();
    STK_BASE.setAttr("class", "stickbase");
    STK_THUMB.setAttr("class", "stickthumb");
}

// resolved top-left of a widget inside a (rw x rh) area
function ctlX(a: int, off: int, w: int, rw: int) => int {
    if (a == CA_TL || a == CA_BL) { return off; }
    if (a == CA_TR || a == CA_BR) { return rw - w - off; }
    return (rw - w) / 2 + off;
}
function ctlY(a: int, off: int, h: int, rh: int) => int {
    if (a == CA_TL || a == CA_TC || a == CA_TR) { return off; }
    return rh - h - off;
}

function ctlPlace(n: UI.Node*, act: int, label: char*, round: int, x: int, y: int, w: int, h: int) => void {
    n.setText(label);
    if (round != 0) { n.setAttr("class", "abtn"); } else { n.setAttr("class", "padb"); }
    n.setStyle(`position: absolute; left: ${x}px; top: ${y}px; width: ${w}px; height: ${h}px; line-height: ${h}px; text-align: center;`);
    n.removeAttr("hidden");
    CN_ACT[CN_USED] = act;
    if (act >= 0 && act < 30) { PADN[act] = n; }
}

function ctlDir(unused: int, label: char*, act: int, x: int, y: int, w: int, h: int) => void {
    let n: UI.Node* = CN[CN_USED];
    ctlPlace(n, act, label, 0, x, y, w, h);
    CN_USED = CN_USED + 1;
}

function ctlPortraitH(kind: int) => int {
    if (kind != CT_KIND) { ctlSpec(kind); }
    return CT_PH;
}

// Assigns pool nodes to the core's widgets and places them. wH = height under the title bar, topY = title bar + status bar pad,
// panelH = portrait panel height from ctlPortraitH (+ nav bar inset in `inset`).
function ctlApply(padRow: UI.Node*, kind: int, wW: int, wH: int, topY: int, inset: int, land: bool) => void {
    if (kind != CT_KIND) { ctlSpec(kind); }
    let rw: int = wW;
    let rh: int = CT_PH;
    if (land) {
        rh = wH;
        padRow.setAttr("class", "padpanel padover");
        padRow.setStyle(`position: absolute; left: 0px; top: ${topY}px; width: ${wW}px; height: ${wH}px; background-image: none; background-color: rgba(0,0,0,0);`);
    } else {
        padRow.setAttr("class", "padpanel");
        padRow.setStyle(`position: relative; height: ${CT_PH + inset}px;`);
    }
    for (let i: int = 0; i < 40; i = i + 1) { CN[i].setAttr("hidden", "hidden"); CN_ACT[i] = 0 - 1; }
    for (let a: int = 0; a < 30; a = a + 1) { PADN[a] = nullptr; }
    STK_BASE.setAttr("hidden", "hidden");
    STK_MASK = 0;
    CN_USED = 0;
    for (let i: int = 0; i < CT_N; i = i + 1) {
        let an: int = CT_PA[i]; let ox: int = CT_PX[i]; let oy: int = CT_PY[i];
        if (land) { an = CT_LA[i]; ox = CT_LX[i]; oy = CT_LY[i]; }
        let w: int = CT_W[i]; let h: int = CT_H[i];
        let x: int = ctlX(an, ox, w, rw);
        let y: int = ctlY(an, oy, h, rh);
        if (CT_TYPE[i] == CW_BUTTON) {
            let n: UI.Node* = CN[CN_USED];
            ctlPlace(n, CT_ACT[i], CT_LABEL[i], CT_ROUND[i], x, y, w, h);
            CN_USED = CN_USED + 1;
        } else if (CT_TYPE[i] == CW_DPAD) {
            ctlDir(0, "^", 2, x + 69, y, 62, 50);        // up
            ctlDir(0, "<", 1, x, y + 57, 62, 50);                // left
            ctlDir(0, ">", 0, x + 138, y + 57, 62, 50);          // right
            ctlDir(0, "v", 3, x + 69, y + 114, 62, 50);          // down
        } else {
            STK_R = w / 2;
            STK_BASE.removeAttr("hidden");
            STK_BASE.setStyle(`position: absolute; left: ${x}px; top: ${y}px; width: ${w}px; height: ${w}px; border-radius: ${w / 2}px;`);
            STK_THUMB.setStyle(`position: absolute; left: ${w / 2 - 30}px; top: ${w / 2 - 30}px; width: 60px; height: 60px; border-radius: 30px;`);
        }
    }
    if (kind == 4) {                                   // N64: Z lights on its key, the D-pad keys light the arrows
        PADN[25] = PADN[6]; PADN[26] = PADN[2]; PADN[27] = PADN[3]; PADN[28] = PADN[1]; PADN[29] = PADN[0];
    }
    padRow.dirty();
}



// square root (Newton), no libm needed
function ctlSqrt(v: float) => float {
    if (v <= 0.0) { return 0.0; }
    let x: float = v;
    if (x > 1.0) { x = v / 2.0; } else { x = 1.0; }
    for (let i: int = 0; i < 12; i = i + 1) { x = 0.5 * (x + v / x); }
    return x;
}

// Called once per frame while the pad is on: returns the key bits the touched widgets press.
// win.mx / win.my are window (pen) pixels, the same space as the node boxes.
function ctlInput(kind: int, win: C.Win*, pressedNow: bool, down: bool) => int {
    let cur: int = 0;
    for (let i: int = 0; i < CN_USED; i = i + 1) {
        let a: int = CN_ACT[i];
        if (a >= 0) {
            if (kind == 4 && a < 4) {
                if (padHit(CN[i])) { cur = cur | (65536 << a); }     // N64: on-screen arrows = analog stick
            } else {
                cur = cur | padBit(kind, a, CN[i]);
            }
        }
    }
    // stick: drag that started inside the circle
    if (!STK_BASE.hasAttr("hidden")) {
        let mx: float = win.mx; let my: float = win.my;
        STK_CX = STK_BASE.box.x + STK_BASE.box.w / 2.0;       // from the laid-out box: the panel's position depends on the picture
        STK_CY = STK_BASE.box.y + STK_BASE.box.h / 2.0;
        if (!down) { STK_ON = false; }
        else if (pressedNow) {
            let dx0: float = mx - STK_CX; let dy0: float = my - STK_CY;
            let rr: float = (STK_R as float) * 1.3;
            if (dx0 * dx0 + dy0 * dy0 <= rr * rr) { STK_ON = true; }
        }
        let mask: int = 0;
        let tx: float = 0.0; let ty: float = 0.0;
        if (STK_ON) {
            let dx: float = mx - STK_CX; let dy: float = my - STK_CY;
            let r: float = STK_R as float;
            let len2: float = dx * dx + dy * dy;
            if (len2 > r * r) {
                let k: float = r / ctlSqrt(len2);
                dx = dx * k; dy = dy * k;
            }
            tx = dx; ty = dy;
            let dz: float = r * 0.3;
            if (dx > dz) { mask = mask | 1; }
            if (dx < 0.0 - dz) { mask = mask | 2; }
            if (dy < 0.0 - dz) { mask = mask | 4; }
            if (dy > dz) { mask = mask | 8; }
        }
        if (mask != STK_MASK) { STK_MASK = mask; }
        let half: int = STK_R - 30;
        STK_THUMB.setStyle(`position: absolute; left: ${half + (tx as int)}px; top: ${half + (ty as int)}px; width: 60px; height: 60px; border-radius: 30px;`);
        for (let u: int = 0; u < 4; u = u + 1) {
            if ((mask & (1 << u)) != 0) {
                if (kind == 4) { cur = cur | (65536 << u); }
                else {
                    let nb: int = nativeBit(kind, u);
                    if (nb >= 0) { cur = cur | (1 << nb); }
                }
            }
        }
    }
    return cur;
}

