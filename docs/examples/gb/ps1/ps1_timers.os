// ps1/ps1_timers.os  root counters 0..2 (0x1F801100 + 0x10*n: +0 value, +4 mode, +8 target)
// Must come AFTER ps1_gpu.os (uses dotDiv()).
// Clock sources: T0 sysclk | dotclk, T1 sysclk | hblank, T2 sysclk | sysclk/8.
// Sync modes are only honoured for timer 2 (stop counter). timerAdv(cycles) is called in batches from ps1Devices().

let TIMER_VAL: i64[3];
let TIMER_MODE: i64[3];
let TIMER_TARGET: i64[3];
let TIMER_IRQ_HELD: i64[3];
let TIMER_FRAC: i64[3];

function timerReset() => void {
    for (let i: int = 0; i < 3; i = i + 1) {
        TIMER_VAL[i] = 0;
        TIMER_MODE[i] = 0x400;
        TIMER_TARGET[i] = 0;
        TIMER_IRQ_HELD[i] = 0;
        TIMER_FRAC[i] = 0;
    }
}

function timerRead(n: int, reg: int) => i64 {
    if (reg == 0) { return TIMER_VAL[n] & 0xFFFF; }
    if (reg == 1) {
        let m: i64 = TIMER_MODE[n];
        TIMER_MODE[n] = m - (m & 0x1800);      // bits 11 / 12 clear on read
        return m;
    }
    if (reg == 2) { return TIMER_TARGET[n]; }
    return 0;
}

function timerWrite(n: int, reg: int, v: i64) => void {
    if (reg == 0) { TIMER_VAL[n] = v & 0xFFFF; }
    else if (reg == 1) {
        TIMER_MODE[n] = (v & 0x3FF) | 0x400;
        TIMER_VAL[n] = 0;
        TIMER_IRQ_HELD[n] = 0;
        TIMER_FRAC[n] = 0;
    } else if (reg == 2) { TIMER_TARGET[n] = v & 0xFFFF; }
}

function timerIrq(n: int) => void {
    let m: i64 = TIMER_MODE[n];
    if ((m & 0x40) == 0 && TIMER_IRQ_HELD[n] != 0) { return; }   // one-shot already fired
    TIMER_IRQ_HELD[n] = 1;
    irqRaise(4 + n);
}

function timerCount(n: int, ticks: i64) => void {
    let m: i64 = TIMER_MODE[n];
    let tgt: i64 = TIMER_TARGET[n];
    let v: i64 = TIMER_VAL[n];
    let nv: i64 = v + ticks;
    let hitT: bool = false;
    let hitO: bool = false;
    if ((m & 8) != 0 && v <= tgt) {
        if (nv > tgt) {
            hitT = true;
            nv = (nv - tgt - 1) % (tgt + 1);
        }
    } else {
        if (v < tgt && nv >= tgt) { hitT = true; }
        if (nv > 65535) {
            hitO = true;
            nv = nv & 65535;
        }
    }
    TIMER_VAL[n] = nv;
    if (hitT) {
        m = m | 0x800;
        TIMER_MODE[n] = m;
        if ((m & 0x10) != 0) { timerIrq(n); }
    }
    if (hitO) {
        m = m | 0x1000;
        TIMER_MODE[n] = m;
        if ((m & 0x20) != 0) { timerIrq(n); }
    }
}

// cyc = CPU cycles elapsed (33.8688 MHz)
function timerAdv(cyc: i64) => void {
    for (let n: int = 0; n < 3; n = n + 1) {
        let m: i64 = TIMER_MODE[n];
        let src: i64 = (m >> 8) & 3;
        let ticks: i64 = cyc;
        if (n == 0) {
            if ((src & 1) != 0) {
                let den: i64 = (7 * dotDiv()) as i64;
                TIMER_FRAC[n] = TIMER_FRAC[n] + cyc * 11;
                ticks = TIMER_FRAC[n] / den;
                TIMER_FRAC[n] = TIMER_FRAC[n] % den;
            }
        } else if (n == 1) {
            if ((src & 1) != 0) {
                TIMER_FRAC[n] = TIMER_FRAC[n] + cyc;
                ticks = TIMER_FRAC[n] / 2146;
                TIMER_FRAC[n] = TIMER_FRAC[n] % 2146;
            }
        } else {
            if (src >= 2) {
                TIMER_FRAC[n] = TIMER_FRAC[n] + cyc;
                ticks = TIMER_FRAC[n] >> 3;
                TIMER_FRAC[n] = TIMER_FRAC[n] & 7;
            }
            let sm: i64 = (m >> 1) & 3;
            if ((m & 1) != 0 && (sm == 0 || sm == 3)) { ticks = 0; }
        }
        if (ticks > 0) { timerCount(n, ticks); }
    }
}

// Called once per frame. Hblank-sourced timers already run from cycles; nothing else to do in the flex build.
function timerVBlank() => void {
}
