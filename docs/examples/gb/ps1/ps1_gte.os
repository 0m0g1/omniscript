// ps1/ps1_gte.os  COP2 / GTE: 32 data + 32 control registers and all 22 commands.
// Register layout, FLAG bits and the command word layout follow psx-spx:
//   cmd bits: 0-5 opcode | 10 lm | 13-14 translation vector | 15-16 multiply vector | 17-18 multiply matrix | 19 sf
//   data  : 0 VXY0 1 VZ0 2 VXY1 3 VZ1 4 VXY2 5 VZ2 6 RGBC 7 OTZ 8 IR0 9-11 IR1-3 12-14 SXY0-2 15 SXYP 16-19 SZ0-3
//           20-22 RGB0-2 23 RES1 24 MAC0 25-27 MAC1-3 28 IRGB 29 ORGB 30 LZCS 31 LZCR
//   ctrl  : 0-4 RT matrix, 5-7 TR, 8-12 LLM, 13-15 BK, 16-20 LCM, 21-23 FC, 24 OFX 25 OFY 26 H 27 DQA 28 DQB 29 ZSF3 30 ZSF4 31 FLAG
// Call gteInit() once (fills the divider table).

const FLAGERR: i64 = 0x7F87E000;
const G44: i64 = 8796093022208;          // 2^43

let GD: i64[32];
let GC: i64[32];
let GFLAG: i64 = 0;
let UNR: i64[257];

function gteInit() => void {
    for (let i: int = 0; i <= 256; i = i + 1) {
        let v: int = (((262144 / (i + 256)) + 1) / 2) - 257;
        if (v < 0) { v = 0; }
        UNR[i] = v as i64;
    }
    for (let k: int = 0; k < 32; k = k + 1) {
        GD[k] = 0;
        GC[k] = 0;
    }
    GFLAG = 0;
}

function gf(bit: int) => void {
    let one: i64 = 1;
    GFLAG = GFLAG | (one << bit);
}

function gMac(i: int) => i64 {
    return s32(GD[24 + i]);
}

// MAC1..3: 44 bit overflow flags (30..28 positive, 27..25 negative), result shifted by sf*12 and kept as 32 bit
function gSetMac(i: int, v: i64, sf: int) => void {
    if (v >= G44) { gf(31 - i); }
    if (v < (0 - G44)) { gf(28 - i); }
    GD[24 + i] = (v >> (sf * 12)) & M32;
}

// MAC0: 32 bit overflow flags 16 (positive) / 15 (negative)
function gMac0(v: i64) => void {
    if (v >= B31) { gf(16); }
    if (v < (0 - B31)) { gf(15); }
    GD[24] = v & M32;
}

// IR1..3 saturation (flags 24..22)
function gSetIR(i: int, v: i64, lm: int) => void {
    let lo: i64 = 0 - 32768;
    if (lm != 0) { lo = 0; }
    let r: i64 = v;
    if (r > 32767) { r = 32767; gf(25 - i); }
    else if (r < lo) { r = lo; gf(25 - i); }
    GD[8 + i] = r & M32;
}

// matrix element e (0..8, row major) of the matrix starting at control word `base`; base 99 = the bugged "reserved" matrix
function gM(base: int, e: int) => i64 {
    if (base == 99) {
        let rr: i64 = (GD[6] & 255) << 4;
        if (e == 0) { return 0 - rr; }
        if (e == 1) { return rr; }
        if (e == 2) { return s32(GD[8]); }
        if (e < 6) { return gM(0, 2); }
        return gM(0, 4);
    }
    let w: i64 = GC[base + (e >> 1)];
    if ((e & 1) != 0) { w = w >> 16; }
    return sext16(w);
}

// component c (0..2) of vector n (0..2 = V0..V2, 3 = IR1..3)
function gVec(n: int, c: int) => i64 {
    if (n == 3) { return s32(GD[9 + c]); }
    if (c == 0) { return sext16(GD[n * 2]); }
    if (c == 1) { return sext16(GD[n * 2] >> 16); }
    return sext16(GD[n * 2 + 1]);
}

function gTr(cv: int, k: int) => i64 {
    if (cv == 0) { return s32(GC[5 + k]); }
    if (cv == 1) { return s32(GC[13 + k]); }
    return 0;                                      // FC (hardware bug, approximated) and "none"
}

function gRow(base: int, i: int, a0: i64, a1: i64, a2: i64, t: i64, sf: int, lm: int) => void {
    let acc: i64 = (t << 12) + gM(base, i * 3) * a0 + gM(base, i * 3 + 1) * a1 + gM(base, i * 3 + 2) * a2;
    gSetMac(i + 1, acc, sf);
    gSetIR(i + 1, gMac(i + 1), lm);
}

// MAC / IR = (t << 12 + M * a) >> sf*12
function gMulV(base: int, a0: i64, a1: i64, a2: i64, t0: i64, t1: i64, t2: i64, sf: int, lm: int) => void {
    gRow(base, 0, a0, a1, a2, t0, sf, lm);
    gRow(base, 1, a0, a1, a2, t1, sf, lm);
    gRow(base, 2, a0, a1, a2, t2, sf, lm);
}

function gCol(v: i64, bit: int) => i64 {
    let r: i64 = v;
    if (r < 0) { r = 0; gf(bit); }
    else if (r > 255) { r = 255; gf(bit); }
    return r;
}

// colour FIFO push from MAC1..3 / 16
function gPush() => void {
    let r: i64 = gCol(gMac(1) >> 4, 21);
    let g: i64 = gCol(gMac(2) >> 4, 20);
    let b: i64 = gCol(gMac(3) >> 4, 19);
    GD[20] = GD[21];
    GD[21] = GD[22];
    GD[22] = r | (g << 8) | (b << 16) | ((GD[6] >> 24) << 24);
}

function gRgb(i: int) => i64 {
    return (GD[6] >> (8 * (i - 1))) & 255;
}

// one channel of "MAC + (FC - MAC) * IR0"; m is the un-shifted 44 bit value
function gIC(i: int, m: i64, sf: int, lm: int) => void {
    gSetMac(i, (s32(GC[20 + i]) << 12) - m, sf);
    gSetIR(i, gMac(i), 0);
    gSetMac(i, s32(GD[8 + i]) * s32(GD[8]) + m, sf);
    gSetIR(i, gMac(i), lm);
}

function gInterp(m1: i64, m2: i64, m3: i64, sf: int, lm: int) => void {
    gIC(1, m1, sf, lm);
    gIC(2, m2, sf, lm);
    gIC(3, m3, sf, lm);
    gPush();
}

// divider (UNR): returns min(0x1FFFF, ((h << 16) / z + 1) / 2) like the hardware
function gDiv(h: i64, z: i64) => i64 {
    if (h >= z * 2) { gf(17); return 131071; }
    let lz: int = 0;
    while (lz < 16 && ((z << lz) & 32768) == 0) { lz = lz + 1; }
    let n: i64 = h << lz;
    let d: i64 = z << lz;
    let u: i64 = UNR[((d - 32704) >> 7) as int] + 257;
    d = (33554560 - d * u) >> 8;
    d = (128 + d * u) >> 8;
    n = ((n * d) + 32768) >> 16;
    if (n > 131071) { n = 131071; }
    return n;
}

function gRtps(vn: int, sf: int, lm: int) => void {
    gMulV(0, gVec(vn, 0), gVec(vn, 1), gVec(vn, 2), s32(GC[5]), s32(GC[6]), s32(GC[7]), sf, lm);
    let z: i64 = gMac(3) >> ((1 - sf) * 12);
    if (z < 0) { z = 0; gf(18); }
    else if (z > 65535) { z = 65535; gf(18); }
    GD[16] = GD[17];
    GD[17] = GD[18];
    GD[18] = GD[19];
    GD[19] = z;
    let n: i64 = gDiv(GC[26] & 0xFFFF, z);
    let m: i64 = n * s32(GD[9]) + s32(GC[24]);
    gMac0(m);
    let sx: i64 = m >> 16;
    if (sx > 1023) { sx = 1023; gf(14); }
    else if (sx < (0 - 1024)) { sx = 0 - 1024; gf(14); }
    m = n * s32(GD[10]) + s32(GC[25]);
    gMac0(m);
    let sy: i64 = m >> 16;
    if (sy > 1023) { sy = 1023; gf(13); }
    else if (sy < (0 - 1024)) { sy = 0 - 1024; gf(13); }
    GD[12] = GD[13];
    GD[13] = GD[14];
    GD[14] = (sx & 0xFFFF) | ((sy & 0xFFFF) << 16);
    m = n * sext16(GC[27]) + s32(GC[28]);
    gMac0(m);
    let i0: i64 = m >> 12;
    if (i0 > 4096) { i0 = 4096; gf(12); }
    else if (i0 < 0) { i0 = 0; gf(12); }
    GD[8] = i0;
}

function gNclip() => void {
    let sx0: i64 = sext16(GD[12]);
    let sy0: i64 = sext16(GD[12] >> 16);
    let sx1: i64 = sext16(GD[13]);
    let sy1: i64 = sext16(GD[13] >> 16);
    let sx2: i64 = sext16(GD[14]);
    let sy2: i64 = sext16(GD[14] >> 16);
    gMac0(sx0 * (sy1 - sy2) + sx1 * (sy2 - sy0) + sx2 * (sy0 - sy1));
}

function gOtz(m: i64) => void {
    gMac0(m);
    let z: i64 = m >> 12;
    if (z < 0) { z = 0; gf(18); }
    else if (z > 65535) { z = 65535; gf(18); }
    GD[7] = z;
}

// light matrix * vector, then BK + colour matrix * IR
function gNcBase(vn: int, sf: int, lm: int) => void {
    gMulV(8, gVec(vn, 0), gVec(vn, 1), gVec(vn, 2), 0, 0, 0, sf, lm);
    gMulV(16, s32(GD[9]), s32(GD[10]), s32(GD[11]), s32(GC[13]), s32(GC[14]), s32(GC[15]), sf, lm);
}

// colour * IR (no depth cue)
function gTailC(sf: int, lm: int) => void {
    let m1: i64 = (gRgb(1) * s32(GD[9])) << 4;
    let m2: i64 = (gRgb(2) * s32(GD[10])) << 4;
    let m3: i64 = (gRgb(3) * s32(GD[11])) << 4;
    gSetMac(1, m1, sf);
    gSetMac(2, m2, sf);
    gSetMac(3, m3, sf);
    gSetIR(1, gMac(1), lm);
    gSetIR(2, gMac(2), lm);
    gSetIR(3, gMac(3), lm);
    gPush();
}

// colour * IR with depth cue
function gTailD(sf: int, lm: int) => void {
    let m1: i64 = (gRgb(1) * s32(GD[9])) << 4;
    let m2: i64 = (gRgb(2) * s32(GD[10])) << 4;
    let m3: i64 = (gRgb(3) * s32(GD[11])) << 4;
    gInterp(m1, m2, m3, sf, lm);
}

function gMvmva(cmd: i64, sf: int, lm: int) => void {
    let mx: int = ((cmd >> 17) & 3) as int;
    let vv: int = ((cmd >> 15) & 3) as int;
    let cv: int = ((cmd >> 13) & 3) as int;
    let base: int = 0;
    if (mx == 1) { base = 8; }
    else if (mx == 2) { base = 16; }
    else if (mx == 3) { base = 99; }
    gMulV(base, gVec(vv, 0), gVec(vv, 1), gVec(vv, 2), gTr(cv, 0), gTr(cv, 1), gTr(cv, 2), sf, lm);
}

function gOp(sf: int, lm: int) => void {
    let d1: i64 = gM(0, 0);
    let d2: i64 = gM(0, 4);
    let d3: i64 = gM(0, 8);
    let i1: i64 = s32(GD[9]);
    let i2: i64 = s32(GD[10]);
    let i3: i64 = s32(GD[11]);
    gSetMac(1, i3 * d2 - i2 * d3, sf);
    gSetMac(2, i1 * d3 - i3 * d1, sf);
    gSetMac(3, i2 * d1 - i1 * d2, sf);
    gSetIR(1, gMac(1), lm);
    gSetIR(2, gMac(2), lm);
    gSetIR(3, gMac(3), lm);
}

function gGp(sf: int, lm: int, withBase: bool) => void {
    let i0: i64 = s32(GD[8]);
    let i1: i64 = s32(GD[9]);
    let i2: i64 = s32(GD[10]);
    let i3: i64 = s32(GD[11]);
    let b1: i64 = 0;
    let b2: i64 = 0;
    let b3: i64 = 0;
    if (withBase) {
        b1 = gMac(1) << (sf * 12);
        b2 = gMac(2) << (sf * 12);
        b3 = gMac(3) << (sf * 12);
    }
    gSetMac(1, b1 + i1 * i0, sf);
    gSetMac(2, b2 + i2 * i0, sf);
    gSetMac(3, b3 + i3 * i0, sf);
    gSetIR(1, gMac(1), lm);
    gSetIR(2, gMac(2), lm);
    gSetIR(3, gMac(3), lm);
    gPush();
}

function gteExec(cmd: i64) => void {
    GFLAG = 0;
    let op: int = (cmd & 63) as int;
    let sf: int = ((cmd >> 19) & 1) as int;
    let lm: int = ((cmd >> 10) & 1) as int;
    if (op == 0x01) { gRtps(0, sf, lm); }
    else if (op == 0x06) { gNclip(); }
    else if (op == 0x0C) { gOp(sf, lm); }
    else if (op == 0x10) {                                           // DPCS
        gInterp((GD[6] & 255) << 16, ((GD[6] >> 8) & 255) << 16, ((GD[6] >> 16) & 255) << 16, sf, lm);
    } else if (op == 0x11) {                                         // INTPL
        gInterp(s32(GD[9]) << 12, s32(GD[10]) << 12, s32(GD[11]) << 12, sf, lm);
    } else if (op == 0x12) { gMvmva(cmd, sf, lm); }
    else if (op == 0x13) { gNcBase(0, sf, lm); gTailD(sf, lm); }     // NCDS
    else if (op == 0x14) {                                           // CDP
        gMulV(16, s32(GD[9]), s32(GD[10]), s32(GD[11]), s32(GC[13]), s32(GC[14]), s32(GC[15]), sf, lm);
        gTailD(sf, lm);
    } else if (op == 0x16) {                                         // NCDT
        for (let v: int = 0; v < 3; v = v + 1) { gNcBase(v, sf, lm); gTailD(sf, lm); }
    } else if (op == 0x1B) { gNcBase(0, sf, lm); gTailC(sf, lm); }   // NCCS
    else if (op == 0x1C) {                                           // CC
        gMulV(16, s32(GD[9]), s32(GD[10]), s32(GD[11]), s32(GC[13]), s32(GC[14]), s32(GC[15]), sf, lm);
        gTailC(sf, lm);
    } else if (op == 0x1E) { gNcBase(0, sf, lm); gPush(); }          // NCS
    else if (op == 0x20) {                                           // NCT
        for (let v: int = 0; v < 3; v = v + 1) { gNcBase(v, sf, lm); gPush(); }
    } else if (op == 0x28) {                                         // SQR
        for (let i: int = 1; i <= 3; i = i + 1) {
            let x: i64 = s32(GD[8 + i]);
            gSetMac(i, x * x, sf);
            gSetIR(i, gMac(i), lm);
        }
    } else if (op == 0x29) { gTailD(sf, lm); }                       // DCPL
    else if (op == 0x2A) {                                           // DPCT
        for (let k: int = 0; k < 3; k = k + 1) {
            gInterp((GD[20] & 255) << 16, ((GD[20] >> 8) & 255) << 16, ((GD[20] >> 16) & 255) << 16, sf, lm);
        }
    } else if (op == 0x2D) {                                         // AVSZ3
        gOtz(sext16(GC[29]) * (GD[17] + GD[18] + GD[19]));
    } else if (op == 0x2E) {                                         // AVSZ4
        gOtz(sext16(GC[30]) * (GD[16] + GD[17] + GD[18] + GD[19]));
    } else if (op == 0x30) {                                         // RTPT
        gRtps(0, sf, lm);
        gRtps(1, sf, lm);
        gRtps(2, sf, lm);
    } else if (op == 0x3D) { gGp(sf, lm, false); }                   // GPF
    else if (op == 0x3E) { gGp(sf, lm, true); }                      // GPL
    else if (op == 0x3F) {                                           // NCCT
        for (let v: int = 0; v < 3; v = v + 1) { gNcBase(v, sf, lm); gTailC(sf, lm); }
    }
}

// ---- register access (MFC2 / CFC2 / MTC2 / CTC2 / LWC2 / SWC2)

function gOrgb() => i64 {
    let r: i64 = s32(GD[9]) >> 7;
    let g: i64 = s32(GD[10]) >> 7;
    let b: i64 = s32(GD[11]) >> 7;
    if (r < 0) { r = 0; } else if (r > 31) { r = 31; }
    if (g < 0) { g = 0; } else if (g > 31) { g = 31; }
    if (b < 0) { b = 0; } else if (b > 31) { b = 31; }
    return r | (g << 5) | (b << 10);
}

function gteDataRead(reg: int) => i64 {
    if (reg == 1 || reg == 3 || reg == 5 || (reg >= 8 && reg <= 11)) { return sext16(GD[reg]) & M32; }
    if (reg == 7 || (reg >= 16 && reg <= 19)) { return GD[reg] & 0xFFFF; }
    if (reg == 15) { return GD[14]; }
    if (reg == 28 || reg == 29) { return gOrgb(); }
    return GD[reg];
}

function gteDataWrite(reg: int, v: i64) => void {
    let x: i64 = v & M32;
    if (reg == 15) {
        GD[12] = GD[13];
        GD[13] = GD[14];
        GD[14] = x;
    } else if (reg == 28) {
        GD[9] = ((x & 31) * 128) & M32;
        GD[10] = (((x >> 5) & 31) * 128) & M32;
        GD[11] = (((x >> 10) & 31) * 128) & M32;
        GD[28] = x & 0x7FFF;
    } else if (reg == 29 || reg == 31) {
        // read only
    } else if (reg == 30) {
        GD[30] = x;
        let sign: i64 = (x >> 31) & 1;
        let n: int = 0;
        let i: int = 31;
        while (i >= 0 && ((x >> i) & 1) == sign) {
            n = n + 1;
            i = i - 1;
        }
        GD[31] = n as i64;
    } else if (reg >= 8 && reg <= 11) {
        GD[reg] = sext16(x) & M32;
    } else if (reg == 7 || (reg >= 16 && reg <= 19)) {
        GD[reg] = x & 0xFFFF;
    } else {
        GD[reg] = x;
    }
}

function gteCtrlRead(reg: int) => i64 {
    if (reg == 31) {
        let f: i64 = GFLAG;
        if ((f & FLAGERR) != 0) { f = f | B31; }
        return f;
    }
    if (reg == 4 || reg == 12 || reg == 20 || reg == 26 || reg == 27 || reg == 29 || reg == 30) { return sext16(GC[reg]) & M32; }
    return GC[reg];
}

function gteCtrlWrite(reg: int, v: i64) => void {
    if (reg == 31) { GFLAG = v & 0x7FFFF000; }
    else { GC[reg] = v & M32; }
}
