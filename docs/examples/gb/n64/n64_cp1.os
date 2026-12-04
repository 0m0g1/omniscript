// n64/n64_cp1.os  COP1 = the FPU. FPR slots are raw 64 bit patterns. Status.FR (bit 26) picks the register model:
//   FR = 1: 32 registers of 64 bits.   FR = 0: 16 even/odd pairs; a double lives in an even register (low word) + the next odd register (high word).
// Singles always use the low 32 bits of the slot. Float <-> bits uses pointer casts on scratch arrays (N64_FS / N64_FQ in n64_mem.os).
// Rounding (FCR31 bits 0-1: 0 nearest even, 1 toward zero, 2 +inf, 3 -inf) is honoured by CVT.W/L and ROUND/TRUNC/CEIL/FLOOR. Exceptions / flags (FCR31 cause/enable) are NOT emulated.
// NOTE: sqrt uses Newton iteration (see cp1Sqrt); if the standard library has Math.sqrt, ask for `--doc-search standard/1/std.os sqrt` and use it.

let N64_FPR: i64[32];
let N64_FCR31: i64 = 0;

function cp1Cond() => bool { return (N64_FCR31 & 8388608) != 0; }
function cp1FR() => bool { return (N64_C0[C0_STATUS] & 67108864) != 0; }

function cpF32(bits: i64) => double {
    N64_FS[0] = (bits & N64_M32) as u32;
    let p: float* = (&N64_FS[0]) as float*;
    let v: float = p[0];
    return v as double;
}

function cpF32Bits(d: double) => i64 {
    let p: float* = (&N64_FS[0]) as float*;
    p[0] = d as float;
    let b: i64 = N64_FS[0];
    return b;
}

function cpF64(bits: i64) => double {
    N64_FQ[0] = bits as u64;
    let p: double* = (&N64_FQ[0]) as double*;
    return p[0];
}

function cpF64Bits(d: double) => i64 {
    let p: double* = (&N64_FQ[0]) as double*;
    p[0] = d;
    return N64_FQ[0] as i64;
}

// 64 bit register value (a double or a long) of FPR r
function fprGet64(r: int) => i64 {
    if (cp1FR()) { return N64_FPR[r]; }
    let e: int = r & 30;
    return ((N64_FPR[e + 1] & N64_M32) << 32) | (N64_FPR[e] & N64_M32);
}

function fprSet64(r: int, v: i64) => void {
    if (cp1FR()) { N64_FPR[r] = v; return; }
    let e: int = r & 30;
    N64_FPR[e] = v & N64_M32;
    N64_FPR[e + 1] = (v >> 32) & N64_M32;
}

function fprGetD(r: int) => double { return cpF64(fprGet64(r)); }
function fprSetD(r: int, d: double) => void { fprSet64(r, cpF64Bits(d)); }
function fprGetS(r: int) => double { return cpF32(N64_FPR[r]); }
function fprSetS(r: int, d: double) => void { N64_FPR[r] = cpF32Bits(d); }

// MFC1 / DMFC1 / CFC1 / MTC1 / DMTC1 / CTC1. sub = the rs field of the instruction.
function cp1Move(sub: int, rt: int, fs: int) => void {
    if (sub == 0) { N64_GPR[rt] = n64Sx32(N64_FPR[fs]); }                       // MFC1
    else if (sub == 1) { N64_GPR[rt] = fprGet64(fs); }                          // DMFC1
    else if (sub == 2) {                                                        // CFC1
        if (fs == 31) { N64_GPR[rt] = N64_FCR31; } else { N64_GPR[rt] = 0; }
    }
    else if (sub == 4) { N64_FPR[fs] = N64_GPR[rt] & N64_M32; }                 // MTC1
    else if (sub == 5) { fprSet64(fs, N64_GPR[rt]); }                           // DMTC1
    else if (sub == 6) { if (fs == 31) { N64_FCR31 = N64_GPR[rt] & N64_M32; } } // CTC1
}

function cp1Sqrt(v: double) => double {
    if (v <= 0.0) { return 0.0; }
    let g: double = v;
    if (g < 1.0) { g = 1.0; }
    for (let i: int = 0; i < 40; i = i + 1) { g = 0.5 * (g + v / g); }
    return g;
}

function cpFloor(x: double) => i64 {
    let t: i64 = x as i64;
    if (x < (t as double)) { t = t - 1; }
    return t;
}

function cpCeil(x: double) => i64 {
    let t: i64 = x as i64;
    if (x > (t as double)) { t = t + 1; }
    return t;
}

function cpRound(x: double, mode: int) => i64 {
    if (mode == 1) { return x as i64; }                       // toward zero
    if (mode == 2) { return cpCeil(x); }
    if (mode == 3) { return cpFloor(x); }
    let f: i64 = cpFloor(x);                                  // nearest, ties to even
    let d: double = x - (f as double);
    if (d > 0.5) { return f + 1; }
    if (d < 0.5) { return f; }
    if ((f & 1) == 0) { return f; }
    return f + 1;
}

// fmt = rs field (16 S, 17 D, 20 W, 21 L), funct = low 6 bits
function cp1Arith(ins: int) => void {
    let fmt: int = (ins >> 21) & 31;
    let ft: int = (ins >> 16) & 31;
    let fs: int = (ins >> 11) & 31;
    let fd: int = (ins >> 6) & 31;
    let f: int = ins & 63;
    let a: double = 0.0;
    let b: double = 0.0;
    let isD: bool = fmt == 17;
    if (fmt == 16) { a = fprGetS(fs); b = fprGetS(ft); }
    else if (fmt == 17) { a = fprGetD(fs); b = fprGetD(ft); }
    else if (fmt == 20) { a = n64Sx32(N64_FPR[fs]) as double; b = n64Sx32(N64_FPR[ft]) as double; }
    else if (fmt == 21) { a = fprGet64(fs) as double; b = fprGet64(ft) as double; }
    else { n64TodoHex("COP1 format not valid:", fmt as i64); return; }
    let mode: int = (N64_FCR31 & 3) as int;
    let r: double = 0.0;
    let ri: i64 = 0;
    if (f < 8 && (fmt == 16 || fmt == 17)) {
        if (f == 0) { r = a + b; }
        else if (f == 1) { r = a - b; }
        else if (f == 2) { r = a * b; }
        else if (f == 3) { r = a / b; }
        else if (f == 4) { r = cp1Sqrt(a); }
        else if (f == 5) { r = a; if (r < 0.0) { r = 0.0 - r; } }
        else if (f == 6) { r = a; }
        else { r = 0.0 - a; }
        if (isD) { fprSetD(fd, r); } else { fprSetS(fd, r); }
    } else if (f >= 8 && f <= 15 && (fmt == 16 || fmt == 17)) {          // ROUND / TRUNC / CEIL / FLOOR to L (8-11) or W (12-15)
        let m2: int = 0;
        if (f == 9 || f == 13) { m2 = 1; }
        if (f == 10 || f == 14) { m2 = 2; }
        if (f == 11 || f == 15) { m2 = 3; }
        ri = cpRound(a, m2);
        if (f >= 12) { N64_FPR[fd] = ri & N64_M32; } else { fprSet64(fd, ri); }
    } else if (f == 32) {                                                 // CVT.S
        if (fmt == 16) { fprSetS(fd, a); } else { fprSetS(fd, a); }
    } else if (f == 33) {                                                 // CVT.D
        fprSetD(fd, a);
    } else if (f == 36) {                                                 // CVT.W
        if (fmt == 20) { N64_FPR[fd] = N64_FPR[fs] & N64_M32; }
        else { ri = cpRound(a, mode); N64_FPR[fd] = ri & N64_M32; }
    } else if (f == 37) {                                                 // CVT.L
        if (fmt == 21) { fprSet64(fd, fprGet64(fs)); }
        else { fprSet64(fd, cpRound(a, mode)); }
    } else if (f >= 48) {                                                 // C.cond.fmt
        let un: bool = (a != a) || (b != b);
        let res: bool = false;
        if ((f & 4) != 0 && a < b) { res = true; }
        if ((f & 2) != 0 && a == b) { res = true; }
        if ((f & 1) != 0 && un) { res = true; }
        if (res) { N64_FCR31 = N64_FCR31 | 8388608; } else { N64_FCR31 = N64_FCR31 & (~8388608); }
    } else {
        n64TodoHex("COP1 arithmetic funct not written (n64/n64_cp1.os):", f as i64);
    }
}
