// n64/n64_cpu.os  VR4300 (MIPS III, 64 bit) interpreter. One instruction per cpuStep, 1 cycle each (Count ticks every 2 cycles).
// Branch model: cpuStep advances PC/NPC BEFORE executing, so while an instruction runs, PC = the delay slot / next instruction and NPC = one after.
// A taken branch sets NPC = target; the delay slot then runs and the next fetch comes from the target.
// DONE: integer ALU, mul/div, 64 bit ops (DMULT/DDIV/LDL/SDR...), traps, branches (+likely), loads/stores, LL/SC, COP0 (regs, ERET, exceptions, timer interrupt, TLB faults),
//   MI interrupts, FPU (n64_cp1.os), TLB (n64_tlb.os). TODO: address errors, ADD/ADDI overflow traps, delay-slot corner cases,
//   speed (cpuStep does a lot per instruction: cache the kseg0 translation, skip the interrupt check unless something changed).

// Interrupt statistics for n64Diag: how many interrupts the CPU actually took (and which sources), plus the last EPC.
let N64_NINT: i64 = 0;
let N64_NINT_TIMER: i64 = 0;
let N64_NINT_MI: i64 = 0;
let N64_NINT_LASTMI: i64 = 0;
let N64_NINT_LASTEPC: i64 = 0;

function cpuExceptionV(code: int, off: int) => void {
    let st: i64 = N64_C0[C0_STATUS];
    let cause: i64 = N64_C0[C0_CAUSE];
    if ((st & 2) == 0) {                                     // EXL clear: this exception records where to return
        if (N64_INDELAY) {
            N64_C0[C0_EPC] = N64_CURPC - 4;
            cause = cause | 2147483648;                       // BD
        } else {
            N64_C0[C0_EPC] = N64_CURPC;
            cause = cause & (~2147483648);
        }
    }
    cause = (cause & (~124)) | ((code as i64) << 2);
    N64_C0[C0_CAUSE] = cause;
    N64_C0[C0_STATUS] = st | 2;                               // EXL
    const KSEG1_BASE: i64 = 3217031168;      // 0xBFC00000
    let vec: i64 = 2147483648 + (off as i64);                 // 0x80000000 + 0x000 (TLB refill) / 0x180 (general)
    if ((st & 4194304) != 0) { vec = KSEG1_BASE + 512 + (off as i64); }
    N64_PC = n64Sx32(vec);
    N64_NPC = N64_PC + 4;
    N64_NEXTDELAY = false;
}

function cpuException(code: int) => void { cpuExceptionV(code, 384); }

// A load / store / fetch hit the TLB and failed (n64_tlb.os set N64_FAULT*). Fill the COP0 registers the handler reads, then enter the exception.
function cpuTlbException() => void {
    let a: i64 = N64_FAULTVA;
    let code: int = N64_FAULT;
    N64_FAULT = 0;
    N64_C0[C0_BADVADDR] = n64Sx32(a);
    N64_C0[C0_CONTEXT] = (N64_C0[C0_CONTEXT] & (~8388592)) | (((a >> 13) & 524287) << 4);
    N64_C0[C0_ENTRYHI] = n64Sx32(a & 4294959104) | (N64_C0[C0_ENTRYHI] & 255);
    let off: int = 384;
    if (N64_FAULTREFILL && (N64_C0[C0_STATUS] & 2) == 0) { off = 0; }
    cpuExceptionV(code, off);
}

function cpuBranch(taken: bool, target: i64, likely: bool) => void {
    if (taken) { N64_NPC = target; N64_NEXTDELAY = true; }
    else if (likely) { N64_PC = N64_NPC; N64_NPC = N64_NPC + 4; }     // branch-likely: skip the delay slot
    else { N64_NEXTDELAY = true; }
}

let N64_NST: i64 = 0;                 // number of stores executed (idle-loop detection in n64Frame)

function cpuRd8(v: i64) => i64 {
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, false); }
    if (p < 0) { return 0; }
    return busRead8(p);
}
function cpuRd16(v: i64) => i64 {
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, false); }
    if (p < 0) { return 0; }
    return busRead16(p);
}
function cpuRd32(v: i64) => i64 {
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, false); }
    if (p < 0) { return 0; }
    return busRead32(p);
}
function cpuRd64(v: i64) => i64 {
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, false); }
    if (p < 0) { return 0; }
    return busRead64(p);
}
function cpuWr8(v: i64, d: i64) => void {
    N64_NST = N64_NST + 1;
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, true); }
    if (p >= 0) { busWrite8(p, d); }
}
function cpuWr16(v: i64, d: i64) => void {
    N64_NST = N64_NST + 1;
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, true); }
    if (p >= 0) { busWrite16(p, d); }
}
function cpuWr32(v: i64, d: i64) => void {
    N64_NST = N64_NST + 1;
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, true); }
    if (p >= 0) { busWrite32(p, d); }
}
function cpuWr64(v: i64, d: i64) => void {
    N64_NST = N64_NST + 1;
    let p: i64 = v & 536870911;
    if (v < -2147483648 || v >= -1073741824) { p = n64Translate(v, true); }
    if (p >= 0) { busWrite64(p, d); }
}

function cp0Read(r: int) => i64 {
    if (r == C0_CAUSE) {
        let c: i64 = N64_C0[C0_CAUSE];
        if (miPending()) { c = c | 1024; }
        return c;
    }
    return N64_C0[r];
}

function cp0Write(r: int, v: i64) => void {
    if (r == C0_COMPARE) {
        N64_C0[C0_COMPARE] = v & N64_M32;
        N64_C0[C0_CAUSE] = N64_C0[C0_CAUSE] & (~32768);       // clears the timer interrupt (IP7)
    } else if (r == C0_CAUSE) {
        N64_C0[C0_CAUSE] = (N64_C0[C0_CAUSE] & (~768)) | (v & 768);
    } else if (r == C0_COUNT) {
        N64_C0[C0_COUNT] = v & N64_M32;
    } else if (r == C0_PRID || r == C0_BADVADDR) {
        // read only
    } else {
        N64_C0[r] = v;
    }
}

function cpuCop0(ins: int) => void {
    let rs: int = (ins >> 21) & 31;
    let rt: int = (ins >> 16) & 31;
    let rd: int = (ins >> 11) & 31;
    if (rs == 0) { N64_GPR[rt] = n64Sx32(cp0Read(rd)); }                // MFC0
    else if (rs == 1) { N64_GPR[rt] = cp0Read(rd); }                    // DMFC0
    else if (rs == 4) { cp0Write(rd, n64Sx32(N64_GPR[rt])); }           // MTC0
    else if (rs == 5) { cp0Write(rd, N64_GPR[rt]); }                    // DMTC0
    else if ((rs & 16) != 0) {
        let f: int = ins & 63;
        if (f == 1) { tlbRead(); }
        else if (f == 2) { tlbWriteIndexed(); }
        else if (f == 6) { tlbWriteRandom(); }
        else if (f == 8) { tlbProbe(); }
        else if (f == 24) {                                             // ERET
            let st: i64 = N64_C0[C0_STATUS];
            if ((st & 4) != 0) { N64_PC = N64_C0[C0_ERROREPC]; N64_C0[C0_STATUS] = st & (~4); }
            else { N64_PC = N64_C0[C0_EPC]; N64_C0[C0_STATUS] = st & (~2); }
            N64_NPC = N64_PC + 4;
            N64_NEXTDELAY = false;
            N64_LLBIT = false;
        } else { n64TodoHex("COP0 instruction", ins as i64); }
    } else { n64TodoHex("COP0 instruction", ins as i64); }
}

function cpuCop1(ins: int) => void {
    let rs: int = (ins >> 21) & 31;
    let rt: int = (ins >> 16) & 31;
    let fs: int = (ins >> 11) & 31;
    if (rs == 0 || rs == 1 || rs == 2 || rs == 4 || rs == 5 || rs == 6) { cp1Move(rs, rt, fs); }
    else if (rs == 8) {                                                 // BC1F / BC1T / BC1FL / BC1TL
        let simm: int = ins & 65535;
        if (simm >= 32768) { simm = simm - 65536; }
        let tgt: i64 = N64_CURPC + 4 + ((simm as i64) << 2);
        let sel: int = rt & 3;
        let c: bool = cp1Cond();
        if ((sel & 1) == 0) { c = !c; }
        cpuBranch(c, tgt, (sel & 2) != 0);
    }
    else { cp1Arith(ins); }
}

// unsigned a >= b
function cpuUGe(a: i64, b: i64) => bool { return (a ^ N64_SIGN) >= (b ^ N64_SIGN); }

// HI:LO = unsigned 64x64 -> 128 bit product (32 bit limbs; all the 64 bit arithmetic wraps, which is what we want)
function cpuUMul128(a: i64, b: i64) => void {
    let a0: i64 = a & N64_M32;
    let a1: i64 = n64Srl64(a, 32);
    let b0: i64 = b & N64_M32;
    let b1: i64 = n64Srl64(b, 32);
    let p00: i64 = a0 * b0;
    let p01: i64 = a0 * b1;
    let p10: i64 = a1 * b0;
    let p11: i64 = a1 * b1;
    let mid: i64 = n64Srl64(p00, 32) + (p01 & N64_M32) + (p10 & N64_M32);
    N64_LO = (mid << 32) | (p00 & N64_M32);
    N64_HI = p11 + n64Srl64(p01, 32) + n64Srl64(p10, 32) + n64Srl64(mid, 32);
}

// LO = a / b, HI = a % b, both unsigned 64 bit (b != 0)
function cpuUDiv64(a: i64, b: i64) => void {
    if (a >= 0 && b > 0) { N64_LO = a / b; N64_HI = a % b; return; }
    let q: i64 = 0;
    let r: i64 = 0;
    for (let i: int = 63; i >= 0; i = i - 1) {
        r = (r << 1) | ((a >> i) & 1);
        q = q << 1;
        if (cpuUGe(r, b)) { r = r - b; q = q | 1; }
    }
    N64_LO = q;
    N64_HI = r;
}

function cpuSpecial(ins: int) => void {
    let rs: int = (ins >> 21) & 31;
    let rt: int = (ins >> 16) & 31;
    let rd: int = (ins >> 11) & 31;
    let sa: int = (ins >> 6) & 31;
    let f: int = ins & 63;
    let a: i64 = N64_GPR[rs];
    let b: i64 = N64_GPR[rt];
    let p: i64 = 0;
    let x: i64 = 0;
    let y: i64 = 0;
    switch (f) {
        case 0x00: N64_GPR[rd] = n64Sx32(b << sa); break;
        case 0x02: N64_GPR[rd] = n64Sx32((b & N64_M32) >> sa); break;
        case 0x03: N64_GPR[rd] = n64Sx32(b >> sa); break;
        case 0x04: N64_GPR[rd] = n64Sx32(b << ((a & 31) as int)); break;
        case 0x06: N64_GPR[rd] = n64Sx32((b & N64_M32) >> ((a & 31) as int)); break;
        case 0x07: N64_GPR[rd] = n64Sx32(b >> ((a & 31) as int)); break;
        case 0x08: cpuBranch(true, a, false); break;                                   // JR
        case 0x09: N64_GPR[rd] = N64_CURPC + 8; cpuBranch(true, a, false); break;      // JALR
        case 0x0C: cpuException(8); break;                                             // SYSCALL
        case 0x0D: cpuException(9); break;                                             // BREAK
        case 0x0F: break;                                                              // SYNC
        case 0x10: N64_GPR[rd] = N64_HI; break;
        case 0x11: N64_HI = a; break;
        case 0x12: N64_GPR[rd] = N64_LO; break;
        case 0x13: N64_LO = a; break;
        case 0x14: N64_GPR[rd] = b << ((a & 63) as int); break;                        // DSLLV
        case 0x16: N64_GPR[rd] = n64Srl64(b, (a & 63) as int); break;                  // DSRLV
        case 0x17: N64_GPR[rd] = b >> ((a & 63) as int); break;                        // DSRAV
        case 0x18:                                                                     // MULT
            p = a * b;
            N64_LO = n64Sx32(p);
            N64_HI = n64Sx32(p >> 32);
            break;
        case 0x19:                                                                     // MULTU
            p = (a & N64_M32) * (b & N64_M32);
            N64_LO = n64Sx32(p);
            N64_HI = n64Sx32((p >> 32) & N64_M32);
            break;
        case 0x1A:                                                                     // DIV
            if (b == 0) {
                if (a < 0) { N64_LO = 1; } else { N64_LO = -1; }
                N64_HI = a;
            } else {
                N64_LO = n64Sx32(a / b);
                N64_HI = n64Sx32(a % b);
            }
            break;
        case 0x1B:                                                                     // DIVU
            x = a & N64_M32;
            y = b & N64_M32;
            if (y == 0) { N64_LO = -1; N64_HI = n64Sx32(x); }
            else { N64_LO = n64Sx32(x / y); N64_HI = n64Sx32(x % y); }
            break;
        case 0x1C:                                                                     // DMULT
            cpuUMul128(a, b);
            if (a < 0) { N64_HI = N64_HI - b; }
            if (b < 0) { N64_HI = N64_HI - a; }
            break;
        case 0x1D: cpuUMul128(a, b); break;                                            // DMULTU
        case 0x1E:                                                                     // DDIV
            if (b == 0) {
                if (a < 0) { N64_LO = 1; } else { N64_LO = -1; }
                N64_HI = a;
            } else if (b == -1 && a == N64_SIGN) {
                N64_LO = a; N64_HI = 0;
            } else {
                N64_LO = a / b; N64_HI = a % b;
            }
            break;
        case 0x1F:                                                                     // DDIVU
            if (b == 0) { N64_LO = -1; N64_HI = a; }
            else { cpuUDiv64(a, b); }
            break;
        case 0x30: if (a >= b) { cpuException(13); } break;                            // TGE
        case 0x31: if (cpuUGe(a, b)) { cpuException(13); } break;                      // TGEU
        case 0x32: if (a < b) { cpuException(13); } break;                             // TLT
        case 0x33: if (!cpuUGe(a, b)) { cpuException(13); } break;                     // TLTU
        case 0x34: if (a == b) { cpuException(13); } break;                            // TEQ
        case 0x36: if (a != b) { cpuException(13); } break;                            // TNE
        case 0x20: N64_GPR[rd] = n64Sx32(a + b); break;                                // ADD (overflow trap TODO)
        case 0x21: N64_GPR[rd] = n64Sx32(a + b); break;
        case 0x22: N64_GPR[rd] = n64Sx32(a - b); break;
        case 0x23: N64_GPR[rd] = n64Sx32(a - b); break;
        case 0x24: N64_GPR[rd] = a & b; break;
        case 0x25: N64_GPR[rd] = a | b; break;
        case 0x26: N64_GPR[rd] = a ^ b; break;
        case 0x27: N64_GPR[rd] = ~(a | b); break;
        case 0x2A: if (a < b) { N64_GPR[rd] = 1; } else { N64_GPR[rd] = 0; } break;
        case 0x2B: if ((a ^ N64_SIGN) < (b ^ N64_SIGN)) { N64_GPR[rd] = 1; } else { N64_GPR[rd] = 0; } break;
        case 0x2C: N64_GPR[rd] = a + b; break;
        case 0x2D: N64_GPR[rd] = a + b; break;
        case 0x2E: N64_GPR[rd] = a - b; break;
        case 0x2F: N64_GPR[rd] = a - b; break;
        case 0x38: N64_GPR[rd] = b << sa; break;                                       // DSLL
        case 0x3A: N64_GPR[rd] = n64Srl64(b, sa); break;                               // DSRL
        case 0x3B: N64_GPR[rd] = b >> sa; break;                                       // DSRA
        case 0x3C: N64_GPR[rd] = b << (sa + 32); break;                                // DSLL32
        case 0x3E: N64_GPR[rd] = n64Srl64(b, sa + 32); break;                          // DSRL32
        case 0x3F: N64_GPR[rd] = b >> (sa + 32); break;                                // DSRA32
        default: n64TodoHex("SPECIAL instruction not written (n64/n64_cpu.os cpuSpecial):", ins as i64); break;
    }
}

function cpuRegimm(ins: int) => void {
    let rs: int = (ins >> 21) & 31;
    let rt: int = (ins >> 16) & 31;
    let a: i64 = N64_GPR[rs];
    let simm: int = ins & 65535;
    if (simm >= 32768) { simm = simm - 65536; }
    let tgt: i64 = N64_CURPC + 4 + ((simm as i64) << 2);
    if (rt == 0 || rt == 1 || rt == 2 || rt == 3 || rt == 16 || rt == 17 || rt == 18 || rt == 19) {
        let c: bool = a >= 0;
        if ((rt & 1) == 0) { c = a < 0; }
        if ((rt & 16) != 0) { N64_GPR[31] = N64_CURPC + 8; }
        cpuBranch(c, tgt, (rt & 2) != 0);
    } else if (rt >= 8 && rt <= 14 && rt != 13) {                       // TGEI TGEIU TLTI TLTIU TEQI TNEI
        let tv: i64 = simm as i64;
        let hit: bool = false;
        if (rt == 8) { hit = a >= tv; }
        if (rt == 9) { hit = cpuUGe(a, tv); }
        if (rt == 10) { hit = a < tv; }
        if (rt == 11) { hit = !cpuUGe(a, tv); }
        if (rt == 12) { hit = a == tv; }
        if (rt == 14) { hit = a != tv; }
        if (hit) { cpuException(13); }
    } else {
        n64TodoHex("REGIMM instruction not written (n64/n64_cpu.os cpuRegimm):", ins as i64);
    }
}

function cpuExec(ins: int) => void {
    let op: int = (ins >> 26) & 63;
    if (op == 0) { cpuSpecial(ins); return; }
    if (op == 1) { cpuRegimm(ins); return; }
    let rs: int = (ins >> 21) & 31;
    let rt: int = (ins >> 16) & 31;
    let imm: int = ins & 65535;
    let simm: int = imm;
    if (imm >= 32768) { simm = imm - 65536; }
    let a: i64 = N64_GPR[rs];
    let b: i64 = N64_GPR[rt];
    let sv: i64 = simm as i64;
    let ea: i64 = a + sv;
    let tgt: i64 = N64_CURPC + 4 + (sv << 2);
    let w: i64 = 0;
    let k: int = 0;
    switch (op) {
        case 0x02:                                                                       // J
            cpuBranch(true, (((N64_CURPC + 4) >> 28) << 28) | (((ins & 67108863) as i64) << 2), false);
            break;
        case 0x03:                                                                       // JAL
            N64_GPR[31] = N64_CURPC + 8;
            cpuBranch(true, (((N64_CURPC + 4) >> 28) << 28) | (((ins & 67108863) as i64) << 2), false);
            break;
        case 0x04: cpuBranch(a == b, tgt, false); break;
        case 0x05: cpuBranch(a != b, tgt, false); break;
        case 0x06: cpuBranch(a <= 0, tgt, false); break;
        case 0x07: cpuBranch(a > 0, tgt, false); break;
        case 0x08: N64_GPR[rt] = n64Sx32(a + sv); break;                                 // ADDI
        case 0x09: N64_GPR[rt] = n64Sx32(a + sv); break;                                 // ADDIU
        case 0x0A: if (a < sv) { N64_GPR[rt] = 1; } else { N64_GPR[rt] = 0; } break;     // SLTI
        case 0x0B: if ((a ^ N64_SIGN) < (sv ^ N64_SIGN)) { N64_GPR[rt] = 1; } else { N64_GPR[rt] = 0; } break;
        case 0x0C: N64_GPR[rt] = a & (imm as i64); break;
        case 0x0D: N64_GPR[rt] = a | (imm as i64); break;
        case 0x0E: N64_GPR[rt] = a ^ (imm as i64); break;
        case 0x0F: N64_GPR[rt] = n64Sx32((imm as i64) << 16); break;                     // LUI
        case 0x10: cpuCop0(ins); break;
        case 0x11: cpuCop1(ins); break;
        case 0x14: cpuBranch(a == b, tgt, true); break;
        case 0x15: cpuBranch(a != b, tgt, true); break;
        case 0x16: cpuBranch(a <= 0, tgt, true); break;
        case 0x17: cpuBranch(a > 0, tgt, true); break;
        case 0x18: N64_GPR[rt] = a + sv; break;                                          // DADDI
        case 0x19: N64_GPR[rt] = a + sv; break;                                          // DADDIU
        case 0x1A:                                                                       // LDL
            k = (ea & 7) as int;
            w = cpuRd64(ea - (ea & 7));
            N64_GPR[rt] = (w << (8 * k)) | (b & ((1 << (8 * k)) - 1));
            break;
        case 0x1B:                                                                       // LDR
            k = 8 * (7 - ((ea & 7) as int));
            w = cpuRd64(ea - (ea & 7));
            N64_GPR[rt] = n64Srl64(w, k) | (b & (~n64Srl64(-1, k)));
            break;
        case 0x20: N64_GPR[rt] = n64Sx8(cpuRd8(ea)); break;                              // LB
        case 0x21: N64_GPR[rt] = n64Sx16(cpuRd16(ea)); break;                            // LH
        case 0x22:                                                                       // LWL
            k = (ea & 3) as int;
            w = cpuRd32(ea - (ea & 3));
            N64_GPR[rt] = n64Sx32(((w << (8 * k)) & N64_M32) | (b & ((1 << (8 * k)) - 1)));
            break;
        case 0x23: N64_GPR[rt] = n64Sx32(cpuRd32(ea)); break;                            // LW
        case 0x24: N64_GPR[rt] = cpuRd8(ea); break;                                      // LBU
        case 0x25: N64_GPR[rt] = cpuRd16(ea); break;                                     // LHU
        case 0x26:                                                                       // LWR
            k = 8 * (3 - ((ea & 3) as int));
            w = cpuRd32(ea - (ea & 3));
            N64_GPR[rt] = n64Sx32((w >> k) | (b & (N64_M32 ^ (N64_M32 >> k))));
            break;
        case 0x27: N64_GPR[rt] = cpuRd32(ea); break;                                     // LWU
        case 0x28: cpuWr8(ea, b); break;                                                 // SB
        case 0x29: cpuWr16(ea, b); break;                                                // SH
        case 0x2A:                                                                       // SWL
            k = 8 * ((ea & 3) as int);
            w = cpuRd32(ea - (ea & 3));
            cpuWr32(ea - (ea & 3), (w & (~(N64_M32 >> k))) | ((b & N64_M32) >> k));
            break;
        case 0x2B: cpuWr32(ea, b); break;                                                // SW
        case 0x2C:                                                                       // SDL
            k = 8 * ((ea & 7) as int);
            w = cpuRd64(ea - (ea & 7));
            cpuWr64(ea - (ea & 7), (w & (~n64Srl64(-1, k))) | n64Srl64(b, k));
            break;
        case 0x2D:                                                                       // SDR
            k = 8 * (7 - ((ea & 7) as int));
            w = cpuRd64(ea - (ea & 7));
            if (k == 0) { cpuWr64(ea - (ea & 7), b); }
            else { cpuWr64(ea - (ea & 7), (w & n64Srl64(-1, 64 - k)) | (b << k)); }
            break;
        case 0x2E:                                                                       // SWR
            k = 8 * (3 - ((ea & 3) as int));
            w = cpuRd32(ea - (ea & 3));
            cpuWr32(ea - (ea & 3), (w & (N64_M32 >> (32 - k))) | ((b << k) & N64_M32));
            break;
        case 0x2F: break;                                                                // CACHE: no caches emulated
        case 0x30: N64_GPR[rt] = n64Sx32(cpuRd32(ea)); N64_LLBIT = true; break;          // LL
        case 0x31: N64_FPR[rt] = cpuRd32(ea); break;                                     // LWC1
        case 0x35: fprSet64(rt, cpuRd64(ea)); break;                                     // LDC1
        case 0x37: N64_GPR[rt] = cpuRd64(ea); break;                                     // LD
        case 0x38:                                                                       // SC
            if (N64_LLBIT) { cpuWr32(ea, b); N64_GPR[rt] = 1; } else { N64_GPR[rt] = 0; }
            break;
        case 0x39: cpuWr32(ea, N64_FPR[rt]); break;                                      // SWC1
        case 0x3D: cpuWr64(ea, fprGet64(rt)); break;                                     // SDC1
        case 0x3F: cpuWr64(ea, b); break;                                                // SD
        default: n64TodoHex("CPU opcode not written (n64/n64_cpu.os cpuExec), instruction word", ins as i64); break;
    }
}

function cpuStep() => void {
    N64_CYC = N64_CYC + 1;
    N64_FCYC = N64_FCYC + 1;
    if ((N64_CYC & 1) == 0) {
        let cnt: i64 = (N64_C0[C0_COUNT] + 1) & N64_M32;
        N64_C0[C0_COUNT] = cnt;
        if (cnt == N64_C0[C0_COMPARE]) { N64_C0[C0_CAUSE] = N64_C0[C0_CAUSE] | 32768; }   // IP7
    }
    N64_INDELAY = N64_NEXTDELAY;
    N64_NEXTDELAY = false;
    let pc: i64 = N64_PC;
    N64_CURPC = pc;
    let st: i64 = N64_C0[C0_STATUS];
    if ((st & 7) == 1) {                                                // IE set, EXL and ERL clear
        let ip: i64 = N64_C0[C0_CAUSE] & 65280;
        if ((st & 1024) != 0 && miPending()) { ip = ip | 1024; }        // IP2 = MI (only asked when unmasked)
        if ((ip & st & 65280) != 0) {
            N64_NINT = N64_NINT + 1;
            if ((ip & st & 32768) != 0) { N64_NINT_TIMER = N64_NINT_TIMER + 1; }
            if ((ip & st & 1024) != 0) { N64_NINT_MI = N64_NINT_MI + 1; N64_NINT_LASTMI = MI_INTR & MI_MASK; }
            N64_NINT_LASTEPC = pc;
            cpuException(0);
            return;
        }
    }
    let ins: int = 0;
    if (pc >= -2147483648 && pc < -1073741824 && (pc & 3) == 0 && (pc & 536870911) < 8388608) {
        ins = n64Be32(N64_RDRAM, (pc & 536870911) as int) as int;       // fast path: kseg0 / kseg1 code in RDRAM, no translate, no bus
    } else {
        let pa: i64 = n64Translate(pc, false);
        if (pa < 0) { cpuTlbException(); return; }                      // instruction fetch missed the TLB
        ins = busRead32(pa) as int;
    }
    N64_PC = N64_NPC;
    N64_NPC = N64_NPC + 4;
    let keep: i64 = N64_GPR[(ins >> 16) & 31];
    cpuExec(ins);
    N64_GPR[0] = 0;
    if (N64_FAULT != 0) {                                               // a load / store missed the TLB: undo the destination register, take the exception
        N64_GPR[(ins >> 16) & 31] = keep;
        N64_GPR[0] = 0;
        cpuTlbException();
    }
}
