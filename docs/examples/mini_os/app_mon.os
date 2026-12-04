// app_mon.os - System monitor. REAL (M9 part 1).
// Shows uptime, frame ticks, open windows, memory pool bar, pointer mode.
// ASSUMES (named in the old stub guide, not seen by me): TICKS, WIN_OPEN, memUsedKB(), memTotalKB(), C_BLACK, C_DGREY, C_HILITE.
// If a name is missing the compiler will say which one; adjust here.
// HOW TO EXPAND: add a history array + line graph; real clock once uefiTimeNow() is real.

function monRow(x: int, y: int, label: char*, v: int) => void {
    drawText(x, y, label, C_BLACK, 1);
    drawDec(x + 110, y, v, C_BLACK, 1);
}

function monDraw(x: int, y: int, w: int, h: int) => void {
    fillRect(x, y, w, h, C_GREY);
    let ry: int = y + 10;
    monRow(x + 12, ry, "UPTIME (S):", TICKS / 100);
    monRow(x + 12, ry + 14, "TICKS:", TICKS);
    monRow(x + 12, ry + 28, "WINDOWS:", WIN_OPEN);
    monRow(x + 12, ry + 42, "SCREEN W:", GF_W);
    monRow(x + 12, ry + 56, "SCREEN H:", GF_H);

    let mode: char* = "KEYBOARD";
    if (HAS_REL != 0) { mode = "RELATIVE"; }
    if (HAS_ABS != 0) { mode = "ABSOLUTE"; }
    monRow(x + 12, ry + 154, "PS2 STUB:", ps2Status());
    drawText(x + 12, ry + 70, "POINTER:", C_BLACK, 1);
    drawText(x + 12 + 110, ry + 70, mode, C_BLACK, 1);

    let used: int = memUsedKB();
    let total: int = memTotalKB();
    drawText(x + 12, ry + 90, "MEMORY POOL (KB):", C_BLACK, 1);
    let bw: int = w - 24;
    fillRect(x + 12, ry + 104, bw, 12, C_DGREY);
    if (total > 0) {
        let fw: int = ((used as i64) * (bw as i64) / (total as i64)) as int;
        if (fw > bw) { fw = bw; }
        fillRect(x + 12, ry + 104, fw, 12, C_HILITE);
    }
    let dw: int = drawDec(x + 12, ry + 122, used, C_BLACK, 1);
    drawText(x + 12 + dw, ry + 122, " / ", C_BLACK, 1);
    drawDec(x + 12 + dw + 18, ry + 122, total, C_BLACK, 1);
}
