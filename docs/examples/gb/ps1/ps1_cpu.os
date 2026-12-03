// ps1/ps1_cpu.os  MIPS R3000A interpreter.
// Pipeline convention (state lives in ps1_mem.os):
//   between steps  PC = instruction to fetch next, NPC = the one after it.
//   cpuStep:       PCUR = PC; PC = NPC; NPC = PC + 4  (so while executing, PC is the DELAY SLOT address)
//   a taken branch/jump only overwrites NPC; link address = PC + 4 (= PCUR + 8).
//   BRANCHED = this instruction is a branch/jump (taken or not); INDELAY = previous instruction was one.
// Load delay: a load fills LDR/LDV, moves to PLR/PLV after the instruction and is written to R[] after the NEXT instruction.
//   An ALU write to the same register in between cancels it (setR). LWL/LWR merge with the in-flight value.
// Exceptions: synchronous ones use PCUR / INDELAY, interrupts are checked after each step (EPC = PC, or the branch when BRANCHED).

const JMASK: i64 = 4026531840;           // 0xF0000000
const SRPUSH: i64 = 4294967232;          // 0xFFFFFFC0
let CPUSTEPS: i64 = 0;
let IRQ_TAKEN: i64 = 0;        // debug: interrupts actually taken by the CPU
let IRQ_TAKEN_BY: i64[11];     // debug: per line, lowest pending (I_STAT & I_MASK) bit at that moment

// call from ps1Frame, e.g. at frames 1000 / 1500 / 1800
function irqDbgPrint() => void {
    Console.print("IRQDBG taken="); Console.print(IRQ_TAKEN);
    Console.print(" raised0="); Console.print(IRQ_RAISED[0]);
    Console.print(" raised2="); Console.print(IRQ_RAISED[2]);
    Console.print(" raised3="); Console.print(IRQ_RAISED[3]);
    Console.print(" takenBy0="); Console.print(IRQ_TAKEN_BY[0]);
    Console.print(" takenBy2="); Console.print(IRQ_TAKEN_BY[2]);
    Console.print("\n  raised:");
    for (let b: int = 0; b < 11; b = b + 1) { Console.print(" "); Console.print(b); Console.print("="); Console.print(IRQ_RAISED[b]); }
    Console.print("\n  taken: ");
    for (let b: int = 0; b < 11; b = b + 1) { Console.print(" "); Console.print(b); Console.print("="); Console.print(IRQ_TAKEN_BY[b]); }
    Console.print("\n  SR="); printHex(SR);
    Console.print(" ISTAT="); printHex(ISTAT);
    Console.print(" IMASK="); printHex(IMASK);
    Console.print(" EPC="); printHex(EPC);
    Console.print(" CAUSE="); printHex(CAUSE);
    Console.print("\n");
}

function setR(r: int, v: i64) => void {
    if (r != 0) {
        R[r] = v & M32;
        if (PLR == r) { PLR = 0; }
    }
}

function ldR(r: int, v: i64) => void {
    if (r != 0) {
        LDR = r;
        LDV = v & M32;
    }
}

function cpuReset() => void {
    for (let i: int = 0; i < 32; i = i + 1) {
        R[i] = 0;
        COP0R[i] = 0;
    }
    HI = 0;
    LO = 0;
    SR = 0x10900000;
    CAUSE = 0;
    EPC = 0;
    BADV = 0;
    PC = RESET_PC;
    NPC = RESET_PC + 4;
    PCUR = RESET_PC;
    BRANCHED = false;
    INDELAY = false;
    LDR = 0;
    LDV = 0;
    PLR = 0;
    PLV = 0;
    CACHE_CTL = 0;
    CPUSTEPS = 0;
}

function cpuVector() => void {
    if ((SR & 0x400000) != 0) { PC = EXC_BEV; } else { PC = EXC_RAM; }
    NPC = PC + 4;
    BRANCHED = false;
}

// synchronous exception raised by the instruction at PCUR
function cpuException(code: int, badv: i64) => void {
    if (INDELAY) {
        EPC = (PCUR - 4) & M32;
        CAUSE = CAUSE | B31;
    } else {
        EPC = PCUR;
        CAUSE = CAUSE & 0x7FFFFFFF;
    }
    CAUSE = (CAUSE - (CAUSE & 0x7C)) | ((code as i64) << 2);
    if (code == 4 || code == 5) { BADV = badv; }
    SR = (SR & SRPUSH) | ((SR << 2) & 0x3F);
    cpuVector();
}

// called after every step
function cpuIrqCheck() => void {
    let ip: i64 = CAUSE & 0x400;
    if (irqActive()) {
        if (ip == 0) { CAUSE = CAUSE + 0x400; }
    } else {
        if (ip != 0) { CAUSE = CAUSE - 0x400; }
    }
    if ((SR & 1) != 0 && (CAUSE & SR & 0xFF00) != 0) {
        if (BRANCHED) {
            EPC = PCUR;
            CAUSE = CAUSE | B31;
        } else {
            EPC = PC;
            CAUSE = CAUSE & 0x7FFFFFFF;
        }
        CAUSE = CAUSE - (CAUSE & 0x7C);
        IRQ_TAKEN = IRQ_TAKEN + 1;
        let pend: i64 = ISTAT & IMASK;
        for (let b: int = 0; b < 11; b = b + 1) {
            if (((pend >> b) & 1) != 0) { IRQ_TAKEN_BY[b] = IRQ_TAKEN_BY[b] + 1; }
        }
        SR = (SR & SRPUSH) | ((SR << 2) & 0x3F);
        if ((ISTAT & IMASK & 4) != 0) { dbgLine("CPU takes irq epc/sr", EPC, SR); }
        cpuVector();
    }
}

function cpuReserved(instr: i64) => void {
    if (QDBG != 0) {
        Console.print("reserved instruction ");
        printHex(instr);
        Console.print(" at ");
        printHex(PCUR);
        Console.print("\n");
    }
    cpuException(10, 0);
}

function fetch(addr: i64) => i64 {
    let a: i64 = addr & KSEGM;
    if (a < 0x800000) {
        let o: int = (a & 0x1FFFFC) as int;
        return mk32(RAM[o], RAM[o + 1], RAM[o + 2], RAM[o + 3]);
    }
    if (a >= 0x1FC00000 && a < 0x1FC80000) {
        let o: int = ((a - 0x1FC00000) & 0x7FFFC) as int;
        return mk32(BIOS[o], BIOS[o + 1], BIOS[o + 2], BIOS[o + 3]);
    }
    return busRead32(addr);
}

function cpuBranch(cond: bool, imm: i64) => void {
    BRANCHED = true;
    if (cond) { NPC = (PC + (imm << 2)) & M32; }
}

function cpuSpecial(instr: i64, rs: int, rt: int, rd: int, sa: int) => void {
    let fnc: int = (instr & 63) as int;
    let a: i64 = R[rs];
    let b: i64 = R[rt];
    let t: i64 = 0;
    switch (fnc) {
        case 0x00:
            setR(rd, b << sa);
            break;
        case 0x02:
            setR(rd, b >> sa);
            break;
        case 0x03:
            setR(rd, s32(b) >> sa);
            break;
        case 0x04:
            setR(rd, b << ((a & 31) as int));
            break;
        case 0x06:
            setR(rd, b >> ((a & 31) as int));
            break;
        case 0x07:
            setR(rd, s32(b) >> ((a & 31) as int));
            break;
        case 0x08:
            BRANCHED = true;
            NPC = a;
            break;
        case 0x09:
            BRANCHED = true;
            NPC = a;
            setR(rd, PC + 4);
            break;
        case 0x0C:
            cpuException(8, 0);
            break;
        case 0x0D:
            cpuException(9, 0);
            break;
        case 0x10:
            setR(rd, HI);
            break;
        case 0x11:
            HI = a;
            break;
        case 0x12:
            setR(rd, LO);
            break;
        case 0x13:
            LO = a;
            break;
        case 0x18:
            t = s32(a) * s32(b);
            LO = t & M32;
            HI = (t >> 32) & M32;
            break;
        case 0x19:
            LO = umul64(a, b);
            HI = MULHI;
            break;
        case 0x1A:
            if (b == 0) {
                if (s32(a) >= 0) { LO = M32; } else { LO = 1; }
                HI = a;
            } else if (a == B31 && b == M32) {
                LO = B31;
                HI = 0;
            } else {
                LO = (s32(a) / s32(b)) & M32;
                HI = (s32(a) % s32(b)) & M32;
            }
            break;
        case 0x1B:
            if (b == 0) {
                LO = M32;
                HI = a;
            } else {
                LO = a / b;
                HI = a % b;
            }
            break;
        case 0x20:
            t = s32(a) + s32(b);
            if (t >= B31 || t < (0 - B31)) { cpuException(12, 0); } else { setR(rd, t); }
            break;
        case 0x21:
            setR(rd, a + b);
            break;
        case 0x22:
            t = s32(a) - s32(b);
            if (t >= B31 || t < (0 - B31)) { cpuException(12, 0); } else { setR(rd, t); }
            break;
        case 0x23:
            setR(rd, a - b);
            break;
        case 0x24:
            setR(rd, a & b);
            break;
        case 0x25:
            setR(rd, a | b);
            break;
        case 0x26:
            setR(rd, a ^ b);
            break;
        case 0x27:
            setR(rd, M32 - (a | b));
            break;
        case 0x2A:
            if (s32(a) < s32(b)) { setR(rd, 1); } else { setR(rd, 0); }
            break;
        case 0x2B:
            if (a < b) { setR(rd, 1); } else { setR(rd, 0); }
            break;
        default:
            cpuReserved(instr);
            break;
    }
}

function cpuRegimm(rs: int, rt: int, imm: i64) => void {
    let v: i64 = s32(R[rs]);
    let ge: bool = (rt & 1) != 0;
    let cond: bool = v < 0;
    if (ge) { cond = v >= 0; }
    if ((rt & 16) != 0) { setR(31, PC + 4); }          // BLTZAL / BGEZAL link even when not taken
    cpuBranch(cond, imm);
}

function cpuCop0(instr: i64, rs: int, rt: int, rd: int) => void {
    if (rs == 0 || rs == 2) {
        let v: i64 = COP0R[rd];
        if (rd == 12) { v = SR; }
        else if (rd == 13) { v = CAUSE; }
        else if (rd == 14) { v = EPC; }
        else if (rd == 8) { v = BADV; }
        else if (rd == 15) { v = 2; }
        ldR(rt, v);
    } else if (rs == 4 || rs == 6) {
        let v: i64 = R[rt];
        if (rd == 12) { SR = v; }
        else if (rd == 13) { CAUSE = (CAUSE - (CAUSE & 768)) | (v & 768); }
        else if (rd == 14) { EPC = v; }
        else if (rd == 8) { BADV = v; }
        else { COP0R[rd] = v; }
    } else if (rs >= 16) {
        if ((instr & 63) == 16) { SR = (SR - (SR & 15)) | ((SR >> 2) & 15); }     // RFE
    } else {
        cpuReserved(instr);
    }
}

function cpuExec(instr: i64) => void {
    let op: int = ((instr >> 26) & 63) as int;
    let rs: int = ((instr >> 21) & 31) as int;
    let rt: int = ((instr >> 16) & 31) as int;
    let rd: int = ((instr >> 11) & 31) as int;
    let imm: i64 = sext16(instr & 0xFFFF);
    let uimm: i64 = instr & 0xFFFF;
    let a: i64 = R[rs];
    let b: i64 = R[rt];
    let ea: i64 = (a + imm) & M32;
    let t: i64 = 0;
    let w: i64 = 0;
    let base: i64 = 0;
    let keep: i64 = 0;
    let sh: int = 0;
    let one: i64 = 1;
    switch (op) {
        case 0x00:
            cpuSpecial(instr, rs, rt, rd, ((instr >> 6) & 31) as int);
            break;
        case 0x01:
            cpuRegimm(rs, rt, imm);
            break;
        case 0x02:
            BRANCHED = true;
            NPC = (PC & JMASK) | ((instr & 0x3FFFFFF) << 2);
            break;
        case 0x03:
            BRANCHED = true;
            setR(31, PC + 4);
            NPC = (PC & JMASK) | ((instr & 0x3FFFFFF) << 2);
            break;
        case 0x04:
            cpuBranch(a == b, imm);
            break;
        case 0x05:
            cpuBranch(a != b, imm);
            break;
        case 0x06:
            cpuBranch(s32(a) <= 0, imm);
            break;
        case 0x07:
            cpuBranch(s32(a) > 0, imm);
            break;
        case 0x08:
            t = s32(a) + imm;
            if (t >= B31 || t < (0 - B31)) { cpuException(12, 0); } else { setR(rt, t); }
            break;
        case 0x09:
            setR(rt, a + imm);
            break;
        case 0x0A:
            if (s32(a) < imm) { setR(rt, 1); } else { setR(rt, 0); }
            break;
        case 0x0B:
            if (a < (imm & M32)) { setR(rt, 1); } else { setR(rt, 0); }
            break;
        case 0x0C:
            setR(rt, a & uimm);
            break;
        case 0x0D:
            setR(rt, a | uimm);
            break;
        case 0x0E:
            setR(rt, a ^ uimm);
            break;
        case 0x0F:
            setR(rt, uimm << 16);
            break;
        case 0x10:
            cpuCop0(instr, rs, rt, rd);
            break;
        case 0x11:
            break;
        case 0x12:
            if ((instr & 33554432) != 0) { gteExec(instr & 0x1FFFFFF); }
            else if (rs == 0) { ldR(rt, gteDataRead(rd)); }
            else if (rs == 2) { ldR(rt, gteCtrlRead(rd)); }
            else if (rs == 4) { gteDataWrite(rd, b); }
            else if (rs == 6) { gteCtrlWrite(rd, b); }
            break;
        case 0x13:
            break;
        case 0x20:
            ldR(rt, sext8(busRead8(ea) as int));
            break;
        case 0x21:
            if ((ea & 1) != 0) { cpuException(4, ea); } else { ldR(rt, sext16(busRead16(ea))); }
            break;
        case 0x22:
            w = busRead32(ea - (ea & 3));
            base = R[rt];
            if (PLR == rt) { base = PLV; }
            sh = ((3 - (ea & 3)) * 8) as int;
            keep = (one << sh) - 1;
            ldR(rt, (base & keep) | ((w << sh) & M32));
            break;
        case 0x23:
            if ((ea & 3) != 0) { cpuException(4, ea); } else { ldR(rt, busRead32(ea)); }
            break;
        case 0x24:
            ldR(rt, busRead8(ea));
            break;
        case 0x25:
            if ((ea & 1) != 0) { cpuException(4, ea); } else { ldR(rt, busRead16(ea)); }
            break;
        case 0x26:
            w = busRead32(ea - (ea & 3));
            base = R[rt];
            if (PLR == rt) { base = PLV; }
            sh = ((ea & 3) * 8) as int;
            keep = M32 - ((one << (32 - sh)) - 1);
            ldR(rt, (base & keep) | (w >> sh));
            break;
        case 0x28:
            busWrite8(ea, b & 255);
            break;
        case 0x29:
            if ((ea & 1) != 0) { cpuException(5, ea); } else { busWrite16(ea, b & 65535); }
            break;
        case 0x2A:
            w = busRead32(ea - (ea & 3));
            sh = ((3 - (ea & 3)) * 8) as int;
            keep = M32 - ((one << (((ea & 3) + 1) * 8)) - 1);
            busWrite32(ea - (ea & 3), (w & keep) | (b >> sh));
            break;
        case 0x2B:
            if ((ea & 3) != 0) { cpuException(5, ea); } else { busWrite32(ea, b); }
            break;
        case 0x2E:
            w = busRead32(ea - (ea & 3));
            sh = ((ea & 3) * 8) as int;
            keep = (one << sh) - 1;
            busWrite32(ea - (ea & 3), (w & keep) | ((b << sh) & M32));
            break;
        case 0x30:
            break;
        case 0x31:
            break;
        case 0x32:
            if ((ea & 3) != 0) { cpuException(4, ea); } else { gteDataWrite(rt, busRead32(ea)); }
            break;
        case 0x33:
            break;
        case 0x38:
            break;
        case 0x39:
            break;
        case 0x3A:
            if ((ea & 3) != 0) { cpuException(5, ea); } else { busWrite32(ea, gteDataRead(rt)); }
            break;
        case 0x3B:
            break;
        default:
            cpuReserved(instr);
            break;
    }
}

// BIOS putchar (A(3Ch) / B(3Dh)) -> console, only while QDBG is on
function ttyHook() => void {
    let p: i64 = PCUR & KSEGM;
    if (p == 0xA0 && R[9] == 0x3C) { ttyPut(R[4]); }
    else if (p == 0xB0 && R[9] == 0x3D) { ttyPut(R[4]); }
}

function cpuStep() => void {
    PCUR = PC;
    PC = NPC;
    NPC = (PC + 4) & M32;
    INDELAY = BRANCHED;
    BRANCHED = false;
    if (QDBG != 0) { ttyHook(); }
    if ((PCUR & 3) != 0) { cpuException(4, PCUR); }
    else {
        // only RAM (mirrored) and BIOS ROM are executable; scratchpad, I/O and unmapped addresses raise an
        // instruction bus error (cause code 6) instead of decoding whatever the bus returns
        let fp: i64 = PCUR & KSEGM;
        if (fp < 0x800000 || (fp >= 0x1FC00000 && fp < 0x1FC80000)) { cpuExec(fetch(PCUR)); }
        else { cpuException(6, PCUR); }
    }
    if (PLR != 0) { R[PLR] = PLV; }                  // load issued by the previous instruction lands now
    PLR = LDR;
    PLV = LDV;
    LDR = 0;
    CPUSTEPS = CPUSTEPS + 1;
    cpuIrqCheck();
}
