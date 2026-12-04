// n64/n64_mi.os  MIPS Interface: the interrupt controller. Devices call miRaise(bit); the CPU sees MI_INTR & MI_MASK as Cause.IP2.
// Registers (base 0x04300000): 00 MODE | 04 VERSION | 08 INTR | 0C MASK.

const MI_SP: int = 0;
const MI_SI: int = 1;
const MI_AI: int = 2;
const MI_VI: int = 3;
const MI_PI: int = 4;
const MI_DP: int = 5;

let MI_MODE: i64 = 0;
let MI_INTR: i64 = 0;
let MI_MASK: i64 = 0;

let MI_N_SP: int = 0;                        // how often each source raised its interrupt (n64Diag)
let MI_N_SI: int = 0;
let MI_N_AI: int = 0;
let MI_N_VI: int = 0;
let MI_N_PI: int = 0;
let MI_N_DP: int = 0;

function miRaise(bit: int) => void {
    MI_INTR = MI_INTR | (1 << bit);
    if (bit == 0) { MI_N_SP = MI_N_SP + 1; }
    else if (bit == 1) { MI_N_SI = MI_N_SI + 1; }
    else if (bit == 2) { MI_N_AI = MI_N_AI + 1; }
    else if (bit == 3) { MI_N_VI = MI_N_VI + 1; }
    else if (bit == 4) { MI_N_PI = MI_N_PI + 1; }
    else { MI_N_DP = MI_N_DP + 1; }
}
function miClear(bit: int) => void { MI_INTR = MI_INTR & (~(1 << bit)); }
function miPending() => bool { return (MI_INTR & MI_MASK) != 0; }

function miRead(off: int) => i64 {
    if (off == 0) { return MI_MODE; }
    if (off == 4) { return 33620226; }          // 0x02020102
    if (off == 8) { return MI_INTR; }
    if (off == 12) { return MI_MASK; }
    return 0;
}

function miWrite(off: int, v: i64) => void {
    if (off == 0) {
        MI_MODE = v & 127;
        if ((v & 2048) != 0) { miClear(MI_DP); }     // bit 11: clear DP interrupt
    } else if (off == 12) {                          // mask: bit 2k = clear, bit 2k+1 = set (k = SP SI AI VI PI DP)
        for (let k: int = 0; k < 6; k = k + 1) {
            if ((v & (1 << (k * 2))) != 0) { MI_MASK = MI_MASK & (~(1 << k)); }
            if ((v & (1 << (k * 2 + 1))) != 0) { MI_MASK = MI_MASK | (1 << k); }
        }
    }
}
