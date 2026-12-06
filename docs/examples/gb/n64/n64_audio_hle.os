// n64/n64_audio_hle.os  High level emulation of the RSP audio microcode (libultra ABI list -> 16 bit stereo PCM in RDRAM; n64_ai.os plays it).
// Two command tables are supported. A command is two big-endian words: w1 (cmd<<24 | flags<<16 | arg) and w2.
//  ABI1 (plain libultra):  01 ADPCM, 02 CLEARBUFF, 03 ENVMIXER, 04 LOADBUFF, 05 RESAMPLE, 06 SAVEBUFF, 07 SEGMENT, 08 SETBUFF, 09 SETVOL,
//   0A DMEMMOVE, 0B LOADADPCM, 0C MIXER, 0D INTERLEAVE, 0E POLEF (not done), 0F SETLOOP.
//  NEAD (Zelda OoT / MM): 01 ADPCM, 02 CLEARBUFF, 04 ADDMIXER, 05 RESAMPLE, 06 RESAMPLE_ZOH, 07 FILTER (port of mupen64plus alist_filter), 08 SETBUFF, 09 DUPLICATE,
//   0A DMEMMOVE, 0B LOADADPCM, 0C MIXER, 0D INTERLEAVE, 0E HILOGAIN, 0F SETLOOP, 11 DOWNSAMPLE HALF, 12 ENVSETUP1, 13 ENVMIXER, 14 LOADBUFF (count/dmem in the command),
//   15 SAVEBUFF (same), 16 ENVSETUP2. 10 and 17 are skipped. NEAD is switched on for good the first time a command id 0x10..0x17 shows up.
// DMEM is a private 4 KB scratch (big-endian bytes). Unknown commands print once via n64Note(100 + id) with the id in the text and are skipped.
// Needs: N64_RDRAM, n64Note, n64Hex (n64_mem.os).

let AU_DM: u8[4096];
let AU_TMPB: u8[4096];
let AU_SEG: i64[16];
let AU_TAB: int[128];            // ADPCM codebook (up to 8 predictors x 16)
let AU_LUT: int[256];            // resampler: 64 phases x 4 taps
let AU_FR: int[16];
let AU_NIN: int[8];
let AU_NOUT: int[8];
let AU_RT: int[4];
let AU_RT2: int[4];
let AU_RBUF: int[2064];
let AU_LUTOK: bool = false;
let AU_IN: int = 0;
let AU_OUT: int = 0;
let AU_CNT: int = 0;
let AU_DRYR: int = 0;
let AU_WETL: int = 0;
let AU_WETR: int = 0;
let AU_DRY: int = 0;
let AU_WET: int = 0;
let AU_VOL: int[2];
let AU_TGT: int[2];
let AU_RATE: int[2];
let AU_LOOP: i64 = 0;
// NEAD state (ENVSETUP1 / ENVSETUP2 / ENVMIXER; the ucode keeps it between commands)
let AU_ISNEAD: bool = false;
let AU_NVL: int = 0;             // dry volume left / right (Q15)
let AU_NVR: int = 0;
let AU_NRL: int = 0;             // ramp per 8 samples, left / right / wet
let AU_NRR: int = 0;
let AU_NRW: int = 0;
let AU_NWETV: int = 0;           // wet volume (Q15)
// NEAD FILTER state: coefficient table address, byte count, and the 8-sample history is kept in RDRAM at the command's state address
let AU_FLTA: i64 = 0;
let AU_FLTN: int = 0;
let AU_FC: int[8];

// NEAD FILTER, port of mupen64plus-rsp-hle alist_filter (the C code's odd indices are just its byte-swapped host layout; in logical order it is an
// 8 tap FIR over the input stream: out[n] = (sum k=0..7 c[k] * x[n-k] + 0x4000) >> 15).
// flags > 1: remember count (w1 low 16 bits) and the table address (w2): table 6 at addr, table 5 at addr + 0x10 (8 s16 each).
// Otherwise: run on the DMEM buffer at w1 low 16 bits. The two tables are averaged and written back to RDRAM, the 8 sample history lives at w2.
let AU_NOFILTER: bool = false;   // set true to bypass the NEAD filter (to check whether it causes a noise)
function auFilterRun(dmem: int, count: int, addr: i64) => void {
    if (AU_NOFILTER) { return; }
    let nb: int = (count + 15) / 16;
    if (nb > 250) { nb = 250; }
    if (nb <= 0) { return; }
    let l6: i64 = AU_FLTA;
    let l5: i64 = AU_FLTA + 16;
    for (let x: int = 0; x < 8; x = x + 1) {
        let v: int = (auRam16s(l5 + ((x * 2) as i64)) + auRam16s(l6 + ((x * 2) as i64))) >> 1;
        auPut16(l5 + ((x * 2) as i64), v);
        auPut16(l6 + ((x * 2) as i64), v);
        AU_FC[x] = v;
    }
    for (let k: int = 0; k < 8; k = k + 1) { AU_RBUF[k] = auRam16s(addr + ((k * 2) as i64)); }
    for (let i: int = 0; i < nb * 8; i = i + 1) { AU_RBUF[8 + i] = auDrs(dmem + i * 2); }
    let n: int = count / 2;
    for (let i: int = 0; i < n; i = i + 1) {
        let acc: int = 0;
        for (let k: int = 0; k < 8; k = k + 1) { acc = acc + AU_RBUF[8 + i - k] * AU_FC[k]; }
        auDws(dmem + i * 2, auClamp((acc + 16384) >> 15));      // clamp instead of the C code's wrap: a wrap is a sawtooth click
    }
    for (let k: int = 0; k < 8; k = k + 1) { auPut16(addr + ((k * 2) as i64), AU_RBUF[nb * 8 + k]); }
}

function auRam8(a: i64) => int {
    let ix: int = (a & 8388607) as int;
    let v: int = N64_RDRAM[ix];
    return v;
}

function auRam16s(a: i64) => int {
    let v: int = (auRam8(a) << 8) | auRam8(a + 1);
    if (v >= 32768) { v = v - 65536; }
    return v;
}

function auRam32(a: i64) => i64 {
    let r: i64 = ((auRam8(a) as i64) << 24) | ((auRam8(a + 1) as i64) << 16) | ((auRam8(a + 2) as i64) << 8) | (auRam8(a + 3) as i64);
    return r;
}

function auRam32s(a: i64) => i64 {
    let v: i64 = auRam32(a);
    if (v >= 2147483648) { v = v - 4294967296; }
    return v;
}

function auPut8(a: i64, v: int) => void {
    let ix: int = (a & 8388607) as int;
    N64_RDRAM[ix] = (v & 255) as u8;
}

function auPut16(a: i64, v: int) => void {
    auPut8(a, (v >> 8) & 255);
    auPut8(a + 1, v & 255);
}

function auPut32(a: i64, v: i64) => void {
    auPut8(a, ((v >> 24) & 255) as int);
    auPut8(a + 1, ((v >> 16) & 255) as int);
    auPut8(a + 2, ((v >> 8) & 255) as int);
    auPut8(a + 3, (v & 255) as int);
}

function auDrs(a: int) => int {
    let h: int = AU_DM[a & 4095];
    let l: int = AU_DM[(a + 1) & 4095];
    let v: int = (h << 8) | l;
    if (v >= 32768) { v = v - 65536; }
    return v;
}

function auDws(a: int, v: int) => void {
    let x: int = v & 65535;
    AU_DM[a & 4095] = (x >> 8) as u8;
    AU_DM[(a + 1) & 4095] = (x & 255) as u8;
}

function auClamp(v: int) => int {
    if (v > 32767) { return 32767; }
    if (v < -32768) { return -32768; }
    return v;
}

function auS16(v: int) => int {
    let x: int = v & 65535;
    if (x >= 32768) { x = x - 65536; }
    return x;
}

function auMixAdd(a: int, v: int) => void {
    auDws(a, auClamp(auDrs(a) + v));
}

function auSeg(w: i64) => i64 {
    return (AU_SEG[((w >> 24) & 15) as int] + (w & 16777215)) & 8388607;
}

// Catmull-Rom 4 tap table (stand-in for the hardware table), taps weight x[i-1], x[i], x[i+1], x[i+2].
function auInit() => void {
    if (AU_LUTOK) { return; }
    for (let t: int = 0; t < 64; t = t + 1) {
        let f: double = (t as double) / 64.0;
        let f2: double = f * f;
        let f3: double = f2 * f;
        let c0: double = 0.0 - 0.5 * f3 + f2 - 0.5 * f;
        let c1: double = 1.5 * f3 - 2.5 * f2 + 1.0;
        let c2: double = 0.0 - 1.5 * f3 + 2.0 * f2 + 0.5 * f;
        let c3: double = 0.5 * f3 - 0.5 * f2;
        AU_LUT[t * 4] = (c0 * 32768.0) as int;
        AU_LUT[t * 4 + 1] = (c1 * 32768.0) as int;
        AU_LUT[t * 4 + 2] = (c2 * 32768.0) as int;
        AU_LUT[t * 4 + 3] = (c3 * 32768.0) as int;
    }
    AU_LUTOK = true;
}

function auSx4(n: int) => int {
    let v: int = n & 15;
    if (v >= 8) { v = v - 16; }
    return v;
}

// ---- A_ADPCM: VADPCM frames (9 bytes -> 16 samples). Output starts with the 16 history samples, like the real ucode. ----
function auAdpcm(flags: int, addr: i64) => void {
    let src: int = AU_IN;
    let dst: int = AU_OUT;
    let nfr: int = AU_CNT / 32;
    if ((flags & 1) != 0) {
        for (let i: int = 0; i < 16; i = i + 1) { AU_FR[i] = 0; }
    } else {
        let from: i64 = addr;
        if ((flags & 2) != 0) { from = AU_LOOP; }
        for (let i: int = 0; i < 16; i = i + 1) { AU_FR[i] = auRam16s(from + ((i * 2) as i64)); }
    }
    for (let i: int = 0; i < 16; i = i + 1) { auDws(dst + i * 2, AU_FR[i]); }
    dst = dst + 32;
    let p2: int = AU_FR[14];
    let p1: int = AU_FR[15];
    for (let f: int = 0; f < nfr; f = f + 1) {
        let hdr: int = AU_DM[src & 4095];
        src = src + 1;
        let scale: int = hdr >> 4;
        let pred: int = hdr & 15;
        if (scale > 12) { scale = 12; }
        let pb: int = pred * 16;
        let sc: int = 1 << scale;
        for (let h: int = 0; h < 2; h = h + 1) {
            for (let i: int = 0; i < 4; i = i + 1) {
                let b: int = AU_DM[(src + i) & 4095];
                let n1: int = b >> 4;
                if (n1 >= 8) { n1 = n1 - 16; }
                let n2: int = b & 15;
                if (n2 >= 8) { n2 = n2 - 16; }
                AU_NIN[i * 2] = n1 * sc;
                AU_NIN[i * 2 + 1] = n2 * sc;
            }
            src = src + 4;
            for (let i: int = 0; i < 8; i = i + 1) {
                let acc: i64 = (AU_NIN[i] as i64) * 2048;
                acc = acc + (AU_TAB[pb + i] as i64) * (p2 as i64) + (AU_TAB[pb + 8 + i] as i64) * (p1 as i64);
                for (let j: int = 0; j < i; j = j + 1) {
                    acc = acc + (AU_NIN[j] as i64) * (AU_TAB[pb + 8 + (i - 1 - j)] as i64);
                }
                let ov: int = (acc >> 11) as int;
                if (ov > 32767) { ov = 32767; }
                if (ov < -32768) { ov = -32768; }
                AU_NOUT[i] = ov;
                let da: int = (dst + i * 2) & 4095;
                AU_DM[da] = ((ov >> 8) & 255) as u8;
                AU_DM[(da + 1) & 4095] = (ov & 255) as u8;
            }
            dst = dst + 16;
            p2 = AU_NOUT[6];
            p1 = AU_NOUT[7];
        }
    }
    for (let i: int = 0; i < 16; i = i + 1) { auPut16(addr + ((i * 2) as i64), auDrs(dst - 32 + i * 2)); }
}

function auResX(i: int) => int {
    if (i < 0) { return AU_RT[4 + i]; }
    return auDrs(AU_IN + i * 2);
}

// ---- A_RESAMPLE: pitch is 16.16 /2 (0x8000 = 1.0). State in RDRAM: 4 history samples + 16 bit phase (own layout). ----
function auResample(flags: int, pitch: int, addr: i64) => void {
    let step: int = (pitch & 65535) * 2;
    let n: int = AU_CNT / 2;
    if (n > 2040) { n = 2040; }
    let pos: int = 0;
    if ((flags & 1) != 0) {
        for (let k: int = 0; k < 4; k = k + 1) { AU_RBUF[k] = 0; }
    } else {
        for (let k: int = 0; k < 4; k = k + 1) { AU_RBUF[k] = auRam16s(addr + ((k * 2) as i64)); }
        pos = auRam16s(addr + 8) & 65535;
    }
    let last: int = ((pos + n * step) >> 16) + 4;
    if (last > 2056) { last = 2056; }
    for (let i: int = 0; i < last; i = i + 1) {
        let ia: int = (AU_IN + i * 2) & 4095;
        let v: int = (AU_DM[ia] << 8) | AU_DM[(ia + 1) & 4095];
        if (v >= 32768) { v = v - 65536; }
        AU_RBUF[4 + i] = v;
    }
    for (let o: int = 0; o < n; o = o + 1) {
        let idx: int = pos >> 16;
        let t: int = ((pos & 65535) >> 10) * 4;
        let b: int = idx + 3;
        let s: int = AU_RBUF[b] * AU_LUT[t] + AU_RBUF[b + 1] * AU_LUT[t + 1] + AU_RBUF[b + 2] * AU_LUT[t + 2] + AU_RBUF[b + 3] * AU_LUT[t + 3];
        s = s >> 15;
        if (s > 32767) { s = 32767; }
        if (s < -32768) { s = -32768; }
        let oa: int = (AU_OUT + o * 2) & 4095;
        AU_DM[oa] = ((s >> 8) & 255) as u8;
        AU_DM[(oa + 1) & 4095] = (s & 255) as u8;
        pos = pos + step;
    }
    let used: int = pos >> 16;
    for (let k: int = 0; k < 4; k = k + 1) { auPut16(addr + ((k * 2) as i64), AU_RBUF[used + k]); }
    auPut16(addr + 8, pos & 65535);
}

function auLoad(dm: int, ra: int, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { AU_DM[(dm + i) & 4095] = N64_RDRAM[(ra + i) & 8388607]; }
}

function auSave(dm: int, ra: int, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { N64_RDRAM[(ra + i) & 8388607] = AU_DM[(dm + i) & 4095]; }
}

function auMixer(src: int, dst: int, g: int, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        let ia: int = (src + i * 2) & 4095;
        let s: int = (AU_DM[ia] << 8) | AU_DM[(ia + 1) & 4095];
        if (s >= 32768) { s = s - 65536; }
        let v: int = (s * g) >> 15;

            if (v != 0) {
                let ma: int = (dst + i * 2) & 4095;
                let mb: int = (ma + 1) & 4095;
                let mo: int = (AU_DM[ma] << 8) | AU_DM[mb];
                if (mo >= 32768) { mo = mo - 65536; }
                mo = mo + v;
                if (mo > 32767) { mo = 32767; }
                if (mo < -32768) { mo = -32768; }
                AU_DM[ma] = ((mo >> 8) & 255) as u8;
                AU_DM[mb] = (mo & 255) as u8;
            }
    }
}

function auInterleave(dmo: int, l: int, r: int, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        let la: int = (l + i * 2) & 4095;
        let ra: int = (r + i * 2) & 4095;
        let oa: int = (dmo + i * 4) & 4095;
        AU_DM[oa] = AU_DM[la];
        AU_DM[(oa + 1) & 4095] = AU_DM[(la + 1) & 4095];
        AU_DM[(oa + 2) & 4095] = AU_DM[ra];
        AU_DM[(oa + 3) & 4095] = AU_DM[(ra + 1) & 4095];
    }
}

function auEnvMix(flags: int, addr: i64) => void {
    let vl: i64 = 0;
    let vr: i64 = 0;
    let tl: i64 = 0;
    let tr: i64 = 0;
    let sl: i64 = 0;
    let sr: i64 = 0;
    if ((flags & 1) != 0) {
        vl = (AU_VOL[0] as i64) * 65536;
        vr = (AU_VOL[1] as i64) * 65536;
        tl = (AU_TGT[0] as i64) * 65536;
        tr = (AU_TGT[1] as i64) * 65536;
        sl = (AU_RATE[0] as i64) / 8;
        sr = (AU_RATE[1] as i64) / 8;
    } else {
        vl = auRam32s(addr);
        vr = auRam32s(addr + 4);
        tl = auRam32s(addr + 8);
        tr = auRam32s(addr + 12);
        sl = auRam32s(addr + 16);
        sr = auRam32s(addr + 20);
    }
    let n: int = AU_CNT / 2;
    for (let i: int = 0; i < n; i = i + 1) {
        let s: int = auDrs(AU_IN + i * 2);
        if (sl != 0) {
            vl = vl + sl;
            if ((sl < 0 && vl <= tl) || (sl > 0 && vl >= tl)) { vl = tl; sl = 0; }
        }
        if (sr != 0) {
            vr = vr + sr;
            if ((sr < 0 && vr <= tr) || (sr > 0 && vr >= tr)) { vr = tr; sr = 0; }
        }
        let gl: int = (vl >> 16) as int;
        let gr: int = (vr >> 16) as int;
        let ml: int = (s * gl) >> 15;
        let mr: int = (s * gr) >> 15;
        auMixAdd(AU_OUT + i * 2, (ml * AU_DRY) >> 15);
        auMixAdd(AU_DRYR + i * 2, (mr * AU_DRY) >> 15);
        auMixAdd(AU_WETL + i * 2, (ml * AU_WET) >> 15);
        auMixAdd(AU_WETR + i * 2, (mr * AU_WET) >> 15);
    }
    auPut32(addr, vl);
    auPut32(addr + 4, vr);
    auPut32(addr + 8, tl);
    auPut32(addr + 12, tr);
    auPut32(addr + 16, sl);
    auPut32(addr + 20, sr);
}

// ================= NEAD (Zelda) commands =================

// ADDMIXER: dst[i] += src[i] (saturating), count in bytes
function auAddMixer(dmo: int, dmi: int, count: int) => void {
    let n: int = count / 2;
    for (let i: int = 0; i < n; i = i + 1) {
        let ia: int = (dmi + i * 2) & 4095;
        let s: int = (AU_DM[ia] << 8) | AU_DM[(ia + 1) & 4095];
        if (s >= 32768) { s = s - 65536; }

            if (s != 0) {
                let qa: int = (dmo + i * 2) & 4095;
                let qb: int = (qa + 1) & 4095;
                let qo: int = (AU_DM[qa] << 8) | AU_DM[qb];
                if (qo >= 32768) { qo = qo - 65536; }
                qo = qo + s;
                if (qo > 32767) { qo = 32767; }
                if (qo < -32768) { qo = -32768; }
                AU_DM[qa] = ((qo >> 8) & 255) as u8;
                AU_DM[qb] = (qo & 255) as u8;
            }
    }
}

function auDuplicate(count: int, dmi: int, dmo: int) => void {
    for (let c: int = 0; c < count; c = c + 1) {
        for (let b: int = 0; b < 128; b = b + 1) {
            AU_DM[(dmo + c * 128 + b) & 4095] = AU_DM[(dmi + b) & 4095];
        }
    }
}

// RESAMPLE_ZOH: zero order hold, no history. pitch 0x8000 = 1.0; accu = start phase (16 bit fraction)
function auResampleZoh(pitch: int, accu: int) => void {
    let step: int = (pitch & 65535) * 2;
    let n: int = AU_CNT / 2;
    let pos: int = accu & 65535;
    for (let o: int = 0; o < n; o = o + 1) {
        let ia: int = (AU_IN + (pos >> 16) * 2) & 4095;
        let oa: int = (AU_OUT + o * 2) & 4095;
        AU_DM[oa] = AU_DM[ia];
        AU_DM[(oa + 1) & 4095] = AU_DM[(ia + 1) & 4095];
        pos = pos + step;
    }
}

function auDownHalf(dmo: int, dmi: int, count: int) => void {
    let n: int = count / 2;
    for (let i: int = 0; i < n; i = i + 1) {
        let ia: int = (dmi + i * 4) & 4095;
        let oa: int = (dmo + i * 2) & 4095;
        AU_DM[oa] = AU_DM[ia];
        AU_DM[(oa + 1) & 4095] = AU_DM[(ia + 1) & 4095];
    }
}

function auHiLoGain(dm: int, count: int, gain: int) => void {
    let n: int = count / 2;
    for (let i: int = 0; i < n; i = i + 1) {
        let ia: int = (dm + i * 2) & 4095;
        let s: int = (AU_DM[ia] << 8) | AU_DM[(ia + 1) & 4095];
        if (s >= 32768) { s = s - 65536; }
        s = s + ((s * gain) >> 4);
        if (s > 32767) { s = 32767; }
        if (s < -32768) { s = -32768; }
        AU_DM[ia] = ((s >> 8) & 255) as u8;
        AU_DM[(ia + 1) & 4095] = (s & 255) as u8;
    }
}

function auVolStep(v: int, r: int) => int {
    let x: int = v + r;
    if (x > 32767) { x = 32767; }
    if (x < 0) { x = 0; }
    return x;
}

// ENVMIXER (NEAD): all buffers are in the command. Volumes and ramps come from ENVSETUP1 / ENVSETUP2 and persist.
function auEnvMixOld(w1: i64, w2: i64) => void {
    let dmi: int = (((w1 >> 12) & 4080) as int);
    let count: int = (((w1 >> 8) & 255) as int);
    let swap: int = (((w1 >> 4) & 1) as int);
    let dl: int = (((w2 >> 20) & 4080) as int);
    let dr: int = (((w2 >> 12) & 4080) as int);
    let wl: int = (((w2 >> 4) & 4080) as int);
    let wr: int = (((w2 << 4) & 4080) as int);
    if (swap != 0) {
        let tmp: int = wl;
        wl = wr;
        wr = tmp;
    }
    let ml: int = 0;
    let mr: int = 0;
    let wml: int = 0;
    let wmr: int = 0;
    for (let i: int = 0; i < count; i = i + 1) {
        if ((i & 7) == 0) {
            AU_NVL = auVolStep(AU_NVL, AU_NRL);
            AU_NVR = auVolStep(AU_NVR, AU_NRR);
            AU_NWETV = auVolStep(AU_NWETV, AU_NRW);
        }
        if (AU_NVL != 0 || AU_NVR != 0) {
            let ia: int = (dmi + i * 2) & 4095;
            let s: int = (AU_DM[ia] << 8) | AU_DM[(ia + 1) & 4095];
            if (s >= 32768) { s = s - 65536; }
            ml = (s * AU_NVL) >> 15;
            mr = (s * AU_NVR) >> 15;
            wml = (ml * AU_NWETV) >> 15;
            wmr = (mr * AU_NWETV) >> 15;

            if (ml != 0) {
                let aa: int = (dl + i * 2) & 4095;
                let ab: int = (aa + 1) & 4095;
                let ao: int = (AU_DM[aa] << 8) | AU_DM[ab];
                if (ao >= 32768) { ao = ao - 65536; }
                ao = ao + ml;
                if (ao > 32767) { ao = 32767; }
                if (ao < -32768) { ao = -32768; }
                AU_DM[aa] = ((ao >> 8) & 255) as u8;
                AU_DM[ab] = (ao & 255) as u8;
            }
            if (mr != 0) {
                let ba: int = (dr + i * 2) & 4095;
                let bb: int = (ba + 1) & 4095;
                let bo: int = (AU_DM[ba] << 8) | AU_DM[bb];
                if (bo >= 32768) { bo = bo - 65536; }
                bo = bo + mr;
                if (bo > 32767) { bo = 32767; }
                if (bo < -32768) { bo = -32768; }
                AU_DM[ba] = ((bo >> 8) & 255) as u8;
                AU_DM[bb] = (bo & 255) as u8;
            }
            if (wml != 0) {
                let ca: int = (wl + i * 2) & 4095;
                let cb: int = (ca + 1) & 4095;
                let co: int = (AU_DM[ca] << 8) | AU_DM[cb];
                if (co >= 32768) { co = co - 65536; }
                co = co + wml;
                if (co > 32767) { co = 32767; }
                if (co < -32768) { co = -32768; }
                AU_DM[ca] = ((co >> 8) & 255) as u8;
                AU_DM[cb] = (co & 255) as u8;
            }
            if (wmr != 0) {
                let da: int = (wr + i * 2) & 4095;
                let db: int = (da + 1) & 4095;
                let do: int = (AU_DM[da] << 8) | AU_DM[db];
                if (do >= 32768) { do = do - 65536; }
                do = do + wmr;
                if (do > 32767) { do = 32767; }
                if (do < -32768) { do = -32768; }
                AU_DM[da] = ((do >> 8) & 255) as u8;
                AU_DM[db] = (do & 255) as u8;
            }
        }
    }
}

// ENVMIXER (NEAD), port of mupen64plus alist_envmix_nead: volumes are unsigned 16 bit (0xFFFF = 1.0, NOT Q15), steps wrap as uint16,
// the 8 sample group is mixed first and the ramp advances after it. State: AU_NVL / AU_NVR (dry L/R), AU_NWETV, steps AU_NRL / AU_NRR / AU_NRW.
function auEnvMixN(w1: i64, w2: i64) => void {
    let dmi: int = (((w1 >> 12) & 4080) as int);
    let count: int = (((w1 >> 8) & 255) as int);
    let swap: int = (((w1 >> 4) & 1) as int);
    let dl: int = (((w2 >> 20) & 4080) as int);
    let dr: int = (((w2 >> 12) & 4080) as int);
    let wl: int = (((w2 >> 4) & 4080) as int);
    let wr: int = (((w2 << 4) & 4080) as int);
    if (swap != 0) {
        let tmp: int = wl;
        wl = wr;
        wr = tmp;
    }
    let n: int = ((count + 7) / 8) * 8;
    for (let i: int = 0; i < n; i = i + 8) {
        let vl: int = AU_NVL & 65535;
        let vr: int = AU_NVR & 65535;
        let vw: int = AU_NWETV & 65535;
        for (let j: int = 0; j < 8; j = j + 1) {
            let o: int = (i + j) * 2;
            let s: int = auDrs(dmi + o);
            let l: int = (s * vl) >> 16;
            let r: int = (s * vr) >> 16;
            let l2: int = (l * vw) >> 16;
            let r2: int = (r * vw) >> 16;
            auMixAdd(dl + o, l);
            auMixAdd(dr + o, r);
            auMixAdd(wl + o, l2);
            auMixAdd(wr + o, r2);
        }
        AU_NVL = (AU_NVL + AU_NRL) & 65535;
        AU_NVR = (AU_NVR + AU_NRR) & 65535;
        AU_NWETV = (AU_NWETV + AU_NRW) & 65535;
    }
}

function auNeadMap(c: int) => int {
    // NEAD id -> internal id (ABI1 ids 0..15 keep their meaning, 32.. are NEAD only)
    if (c == 0 || c == 3 || c == 23) { return 0; }
    if (c == 1) { return 1; }
    if (c == 2) { return 2; }
    if (c == 4) { return 32; }
    if (c == 5) { return 5; }
    if (c == 6) { return 33; }
    if (c == 7) { return 34; }
    if (c == 8) { return 8; }
    if (c == 9) { return 35; }
    if (c == 10) { return 10; }
    if (c == 11) { return 11; }
    if (c == 12) { return 12; }
    if (c == 13) { return 13; }
    if (c == 14) { return 36; }
    if (c == 15) { return 15; }
    if (c == 16) { return 41; }
    if (c == 17) { return 37; }
    if (c == 18) { return 38; }
    if (c == 19) { return 39; }
    if (c == 20) { return 42; }
    if (c == 21) { return 43; }
    if (c == 22) { return 40; }
    return 200 + c;
}

function audioRun(data: i64, size: int) => void {
    auInit();
    let nc: int = size / 8;
    for (let k: int = 0; k < nc; k = k + 1) {
        let c0: int = ((auRam32(data + ((k * 8) as i64)) >> 24) & 255) as int;
        if (c0 >= 16 && c0 < 24) { AU_ISNEAD = true; }
    }
    for (let k: int = 0; k < nc; k = k + 1) {
        let a: i64 = data + ((k * 8) as i64);
        let w1: i64 = auRam32(a);
        let w2: i64 = auRam32(a + 4);
        let cmd: int = ((w1 >> 24) & 255) as int;
        let rawCmd: int = cmd;
        if (AU_ISNEAD) { cmd = auNeadMap(cmd); }
        let fl: int = ((w1 >> 16) & 255) as int;
        let lo1: int = (w1 & 65535) as int;
        let lo2: int = (w2 & 65535) as int;
        let hi2: int = ((w2 >> 16) & 65535) as int;
        if (cmd == 0) {
            // A_SPNOOP
        } else if (cmd == 1) {
            auAdpcm(fl, auSeg(w2));
        } else if (cmd == 2) {
            let cb: int = lo1 & 4095;
            let cc: int = lo2;
            for (let i: int = 0; i < cc; i = i + 1) { AU_DM[(cb + i) & 4095] = 0 as u8; }
        } else if (cmd == 3) {
            auEnvMix(fl, auSeg(w2));
        } else if (cmd == 4) {
            let ra: i64 = auSeg(w2);
            auLoad(AU_IN, ra as int, AU_CNT);
        } else if (cmd == 5) {
            auResample(fl, lo1, auSeg(w2));
        } else if (cmd == 6) {
            let wa: i64 = auSeg(w2);
            auSave(AU_OUT, wa as int, AU_CNT);
        } else if (cmd == 7) {
            AU_SEG[((w2 >> 24) & 15) as int] = w2 & 16777215;
        } else if (cmd == 8) {
            if ((fl & 8) != 0) {
                AU_DRYR = lo1;
                AU_WETL = hi2;
                AU_WETR = lo2;
            } else {
                AU_IN = lo1;
                AU_OUT = hi2;
                AU_CNT = lo2;
            }
        } else if (cmd == 9) {
            let s1: int = lo1;
            if (s1 >= 32768) { s1 = s1 - 65536; }
            let s2: int = lo2;
            if (s2 >= 32768) { s2 = s2 - 65536; }
            if ((fl & 8) != 0) {
                AU_DRY = s1;
                AU_WET = s2;
            } else {
                let lr: int = 1;
                if ((fl & 2) != 0) { lr = 0; }
                if ((fl & 4) != 0) {
                    AU_VOL[lr] = s1;
                } else {
                    AU_TGT[lr] = s1;
                    AU_RATE[lr] = auRam32s(a + 4) as int;
                }
            }
        } else if (cmd == 10) {
            let mi: int = lo1;
            let mo: int = hi2;
            let mc: int = lo2;
            for (let i: int = 0; i < mc; i = i + 1) { AU_TMPB[i & 4095] = AU_DM[(mi + i) & 4095]; }
            for (let i: int = 0; i < mc; i = i + 1) { AU_DM[(mo + i) & 4095] = AU_TMPB[i & 4095]; }
        } else if (cmd == 11) {
            let ta: i64 = auSeg(w2);
            let tn: int = lo1 / 2;
            if (tn > 128) { tn = 128; }
            for (let i: int = 0; i < tn; i = i + 1) { AU_TAB[i] = auRam16s(ta + ((i * 2) as i64)); }
        } else if (cmd == 12) {
            let g: int = lo1;
            if (g >= 32768) { g = g - 65536; }
            let mcnt: int = fl * 16;
            if (mcnt == 0) { mcnt = 368; }
            let mn: int = mcnt / 2;
            auMixer(hi2, lo2, g, mn);
        } else if (cmd == 13) {
            auInterleave(AU_OUT, hi2, lo2, AU_CNT / 4);
        } else if (cmd == 14) {
            n64Note(114, "audio hle: A_POLEF (pole filter) not implemented, skipped");
        } else if (cmd == 15) {
            AU_LOOP = auSeg(w2);
        } else if (cmd == 32) {
            auAddMixer(lo2, hi2, (((w1 >> 12) & 4080) as int));
        } else if (cmd == 33) {
            auResampleZoh(lo1, lo2);
        } else if (cmd == 34) {
            if (fl > 1) {
                AU_FLTN = lo1;
                AU_FLTA = w2 & 8388607;
            } else {
                auFilterRun(lo1, AU_FLTN, w2 & 8388607);
            }
        } else if (cmd == 35) {
            auDuplicate(fl, lo1, hi2);
        } else if (cmd == 36) {
            auHiLoGain(hi2, lo1, fl);
        } else if (cmd == 37) {
            auDownHalf(lo2, hi2, lo1);
        } else if (cmd == 38) {
            AU_NWETV = (fl & 255) << 8;
            AU_NRW = auS16(lo1);
            AU_NRL = auS16(hi2);
            AU_NRR = auS16(lo2);
        } else if (cmd == 39) {
            auEnvMixN(w1, w2);
        } else if (cmd == 40) {
            AU_NVL = auS16(hi2);
            AU_NVR = auS16(lo2);
        } else if (cmd == 42) {
            // NEAD LOADBUFF: count = bits 12..23, dmem = bits 0..11 of w1, RDRAM address in w2
            let lc: int = ((w1 >> 12) & 4095) as int;
            let ld: int = (w1 & 4095) as int;
            let lr: i64 = w2 & 8388607;
            auLoad(ld, lr as int, lc);
        } else if (cmd == 43) {
            // NEAD SAVEBUFF: same operand layout, DMEM -> RDRAM
            let sc: int = ((w1 >> 12) & 4095) as int;
            let sd: int = (w1 & 4095) as int;
            let sr: i64 = w2 & 8388607;
            auSave(sd, sr as int, sc);
        } else if (cmd == 41) {
            n64Note(141, "audio hle: NEAD cmd 0x10 not implemented, skipped");
        } else {
            let t: Str.String;
            t.append("audio hle: unknown audio command 0x");
            n64Hex(&t, rawCmd as i64, 2);
            t.append(", skipped");
            n64Note(100 + rawCmd, t.cstr());
        }
    }
}
