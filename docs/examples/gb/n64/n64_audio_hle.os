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
let AU_TAB: int[256];            // ADPCM codebook (up to 16 predictors x 16; was 128 = only 8, a predictor index above 7 read past the table)
let AU_TABN: int = 0;            // entries loaded by the last LOADADPCM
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

// ================= LOGGING =================
// AU_LOG: 0 = off | 1 = one summary line per audio task (first 300 tasks, then every 30th, and every task with an anomaly) + a command histogram every 120 tasks
//         | 2 = also a full command trace (every command with its operands, plus a detail line per ADPCM / RESAMPLE / ENVMIXER / FILTER / SAVEBUFF / LOADADPCM)
//           for the first AU_TRACEN tasks and then for one task in every AU_TRACEEVERY.
// All lines start with "au " so they can be filtered. Output goes through auPrint (one place to change if println is not the right call).
let AU_LOG: int = 0;                // set every frame from N64_DEBUG by aiFrame (n64_ai.os): 2 with --debug, 0 otherwise
let AU_TRACEN: int = 12;
let AU_TRACEEVERY: int = 240;
let AU_ANOMMAX: int = 600;
let AU_TASKN: int = 0;
let AU_TRACE: bool = false;
let AU_ANOMN: int = 0;
let AU_HIST: int[256];
// per task counters (reset in auTaskBegin)
let AU_SADPCM: int = 0;
let AU_SRES: int = 0;
let AU_SENV: int = 0;
let AU_SSAVE: int = 0;
let AU_SSAVEB: int = 0;
let AU_SPEAK: int = 0;
let AU_SZERO: int = 0;
let AU_SSAMP: int = 0;
let AU_SJUMP: int = 0;
let AU_SUNK: int = 0;
let AU_CLIPS: int = 0;
let AU_BADPRED: int = 0;
let AU_S2BIT: int = 0;
let AU_BADCNT: int = 0;
let AU_BIGB: int = 0;            // the largest SAVEBUFF of the task (normally the final stereo output)
let AU_BIGA: int = 0;
let AU_BIGF0: int = 0;
let AU_BIGF1: int = 0;
let AU_BIGL0: int = 0;
let AU_BIGL1: int = 0;
// previous task (for dropout / boundary click detection)
let AU_PVALID: bool = false;
let AU_PPEAK: int = 0;
let AU_PBIGB: int = 0;
let AU_PBIGL0: int = 0;
let AU_PBIGL1: int = 0;
// result of the last auScan
let AU_SC_PEAK: int = 0;
let AU_SC_ZERO: int = 0;
let AU_SC_JUMP: int = 0;
let AU_SC_N: int = 0;
let AU_SC_ROUGH: int = 0;        // sum |s[i]-s[i-2]| * 100 / sum |s|  (high = noise / buzz; music is usually well below 80)
let AU_SC_Q: int = 0;            // percent of non zero samples that are exact multiples of 1024 (high = raw ADPCM excitation without prediction)
let AU_BIGROUGH: int = 0;        // the same two values for the task's largest save
let AU_BIGQ: int = 0;
let AU_HISC: int = 0;            // ADPCM frames with scale >= 10 in the task / all ADPCM frames in the task
let AU_FRT: int = 0;
let AU_CSUM: int = 0;            // per ADPCM command: sum of the frame scales and number of frames with scale >= 10
let AU_CHI: int = 0;
let AU_BOOKNZ: int = 0;          // non zero entries in the loaded codebook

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
    if (AU_TRACE) {
        auScan(dmem, count);
        let t: Str.String;
        t.append("au     filter:");
        auKH(&t, " dmem=", dmem as i64, 3);
        auKI(&t, " count=", count);
        auKH(&t, " table@", AU_FLTA, 6);
        auKH(&t, " history@", addr, 6);
        t.append(" coefs:");
        for (let k: int = 0; k < 8; k = k + 1) { auKI(&t, " ", AU_FC[k]); }
        auKI(&t, " | out peak=", AU_SC_PEAK);
        auKI(&t, " maxstep=", AU_SC_JUMP);
        auPrint(t.cstr());
    }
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
    let x: int = auDrs(a) + v;
    if (x > 32767 || x < -32768) { AU_CLIPS = AU_CLIPS + 1; }
    auDws(a, auClamp(x));
}

function auSeg(w: i64) => i64 {
    return (AU_SEG[((w >> 24) & 15) as int] + (w & 16777215)) & 8388607;
}

// ================= logging helpers =================
function auPrint(s: char*) => void {
    Console.println(s);
}

function auKI(t: Str.String*, k: char*, v: int) => void {
    t.append(k);
    t.appendInt(v);
}

function auKH(t: Str.String*, k: char*, v: i64, d: int) => void {
    t.append(k);
    t.append("0x");
    n64Hex(t, v, d);
}

function auAbs(v: int) => int {
    if (v < 0) { return 0 - v; }
    return v;
}

// peak, zero sample count and the largest step between samples of the same channel (stride 2) of a DMEM region (16 bit samples)
function auScan(dm: int, bytes: int) => void {
    let n: int = bytes / 2;
    if (n > 2048) { n = 2048; }
    let peak: int = 0;
    let zero: int = 0;
    let jump: int = 0;
    let sumA: int = 0;
    let sumD: int = 0;
    let qn: int = 0;
    let nz: int = 0;
    for (let i: int = 0; i < n; i = i + 1) {
        let s: int = auDrs(dm + i * 2);
        let a: int = auAbs(s);
        if (a > peak) { peak = a; }
        if (s == 0) { zero = zero + 1; }
        sumA = sumA + a;
        if (s != 0) {
            nz = nz + 1;
            if ((s & 1023) == 0) { qn = qn + 1; }
        }
        if (i >= 2) {
            let d: int = auAbs(s - auDrs(dm + (i - 2) * 2));
            if (d > jump) { jump = d; }
            sumD = sumD + d;
        }
    }
    AU_SC_PEAK = peak;
    AU_SC_ZERO = zero;
    AU_SC_JUMP = jump;
    AU_SC_N = n;
    AU_SC_ROUGH = (sumD * 100) / (sumA + 1);
    AU_SC_Q = (qn * 100) / (nz + 1);
}

function auNoteSave(dm: int, ra: int, n: int) => void {
    auScan(dm, n);
    AU_SSAVE = AU_SSAVE + 1;
    AU_SSAVEB = AU_SSAVEB + n;
    AU_SZERO = AU_SZERO + AU_SC_ZERO;
    AU_SSAMP = AU_SSAMP + AU_SC_N;
    if (AU_SC_PEAK > AU_SPEAK) { AU_SPEAK = AU_SC_PEAK; }
    if (AU_SC_JUMP > AU_SJUMP) { AU_SJUMP = AU_SC_JUMP; }
    if (n > AU_BIGB && n >= 4) {
        AU_BIGB = n;
        AU_BIGA = ra;
        AU_BIGROUGH = AU_SC_ROUGH;
        AU_BIGQ = AU_SC_Q;
        AU_BIGF0 = auDrs(dm);
        AU_BIGF1 = auDrs(dm + 2);
        AU_BIGL0 = auDrs(dm + n - 4);
        AU_BIGL1 = auDrs(dm + n - 2);
    }
    if (AU_TRACE) {
        let t: Str.String;
        t.append("au     save:");
        auKH(&t, " dmem=", dm as i64, 3);
        auKH(&t, " ram=", ra as i64, 6);
        auKI(&t, " bytes=", n);
        auKI(&t, " peak=", AU_SC_PEAK);
        auKI(&t, " zeros=", AU_SC_ZERO);
        auKI(&t, "/", AU_SC_N);
        auKI(&t, " maxstep=", AU_SC_JUMP);
        auKI(&t, " rough%=", AU_SC_ROUGH);
        auKI(&t, " q1024%=", AU_SC_Q);
        if (n >= 4) {
            auKI(&t, " first L=", auDrs(dm));
            auKI(&t, " R=", auDrs(dm + 2));
            auKI(&t, " last L=", auDrs(dm + n - 4));
            auKI(&t, " R=", auDrs(dm + n - 2));
        }
        auPrint(t.cstr());
    }
}

function auCmdName(c: int) => char* {
    if (c == 0) { return "NOP"; }
    if (c == 1) { return "ADPCM"; }
    if (c == 2) { return "CLEARBUFF"; }
    if (c == 3) { return "ENVMIXER(abi1)"; }
    if (c == 4) { return "LOADBUFF(abi1)"; }
    if (c == 5) { return "RESAMPLE"; }
    if (c == 6) { return "SAVEBUFF(abi1)"; }
    if (c == 7) { return "SEGMENT"; }
    if (c == 8) { return "SETBUFF"; }
    if (c == 9) { return "SETVOL"; }
    if (c == 10) { return "DMEMMOVE"; }
    if (c == 11) { return "LOADADPCM"; }
    if (c == 12) { return "MIXER"; }
    if (c == 13) { return "INTERLEAVE"; }
    if (c == 14) { return "POLEF(skipped)"; }
    if (c == 15) { return "SETLOOP"; }
    if (c == 32) { return "ADDMIXER"; }
    if (c == 33) { return "RESAMPLE_ZOH"; }
    if (c == 34) { return "FILTER"; }
    if (c == 35) { return "DUPLICATE"; }
    if (c == 36) { return "HILOGAIN"; }
    if (c == 37) { return "DOWNSAMPLE_HALF"; }
    if (c == 38) { return "ENVSETUP1"; }
    if (c == 39) { return "ENVMIXER"; }
    if (c == 40) { return "ENVSETUP2"; }
    if (c == 41) { return "NEAD_0x10(skipped)"; }
    if (c == 42) { return "LOADBUFF"; }
    if (c == 43) { return "SAVEBUFF"; }
    return "UNKNOWN";
}

function auTraceCmd(k: int, raw: int, cmd: int, w1: i64, w2: i64) => void {
    let t: Str.String;
    t.append("au   [");
    t.appendInt(k);
    t.append("] ");
    t.append(auCmdName(cmd));
    auKH(&t, "  raw=", raw as i64, 2);
    auKH(&t, " w1=", w1, 8);
    auKH(&t, " w2=", w2, 8);
    auKI(&t, "  | in=", AU_IN);
    auKI(&t, " out=", AU_OUT);
    auKI(&t, " cnt=", AU_CNT);
    auPrint(t.cstr());
}

function auLogAdpcm(flags: int, nfr: int, addr: i64) => void {
    AU_SADPCM = AU_SADPCM + 1;
    AU_HISC = AU_HISC + AU_CHI;
    AU_FRT = AU_FRT + nfr;
    if ((flags & 4) != 0) { AU_S2BIT = AU_S2BIT + 1; }
    if ((AU_CNT & 31) != 0) { AU_BADCNT = AU_BADCNT + 1; }
    if (AU_TRACE) {
        auScan(AU_OUT + 32, nfr * 32);
        let t: Str.String;
        t.append("au     adpcm:");
        auKH(&t, " flags=", flags as i64, 2);
        if ((flags & 1) != 0) { t.append(" INIT"); }
        if ((flags & 2) != 0) { t.append(" LOOP"); }
        if ((flags & 4) != 0) { t.append(" 2BIT(not decoded as 2 bit!)"); }
        auKI(&t, " frames=", nfr);
        auKH(&t, " state@", addr, 6);
        auKH(&t, " loop@", AU_LOOP, 6);
        auKI(&t, " history[14]=", AU_FR[14]);
        auKI(&t, " [15]=", AU_FR[15]);
        auKI(&t, " codebook entries=", AU_TABN);
        auKI(&t, " nonzero=", AU_BOOKNZ);
        auKI(&t, " avg scale x10=", (AU_CSUM * 10) / (nfr + 1));
        auKI(&t, " frames scale>=10=", AU_CHI);
        auKI(&t, " rough%=", AU_SC_ROUGH);
        auKI(&t, " q1024%=", AU_SC_Q);
        auKI(&t, " out peak=", AU_SC_PEAK);
        auKI(&t, " maxstep=", AU_SC_JUMP);
        auKI(&t, " zeros=", AU_SC_ZERO);
        auPrint(t.cstr());
    }
}

function auLogBook(ta: i64, tn: int) => void {
    let t: Str.String;
    t.append("au     codebook:");
    auKH(&t, " ram=", ta, 6);
    auKI(&t, " entries=", tn);
    auKI(&t, " nonzero=", AU_BOOKNZ);
    t.append(" first 8:");
    for (let i: int = 0; i < 8; i = i + 1) {
        auKI(&t, " ", AU_TAB[i]);
    }
    auPrint(t.cstr());
}

function auLogResample(flags: int, pitch: int, pos0: int, pos1: int, n: int, last: int) => void {
    auScan(AU_OUT, n * 2);
    let t: Str.String;
    t.append("au     resample:");
    auKH(&t, " flags=", flags as i64, 2);
    auKI(&t, " pitch=", pitch & 65535);
    auKI(&t, " outsamples=", n);
    auKI(&t, " insamples used=", last);
    auKI(&t, " phase in=", pos0 & 65535);
    auKI(&t, " end=", pos1 & 65535);
    auKI(&t, " out peak=", AU_SC_PEAK);
    auKI(&t, " maxstep=", AU_SC_JUMP);
    auPrint(t.cstr());
}

function auTaskBegin(data: i64, size: int, nc: int) => void {
    AU_TASKN = AU_TASKN + 1;
    AU_SADPCM = 0;
    AU_SRES = 0;
    AU_SENV = 0;
    AU_SSAVE = 0;
    AU_SSAVEB = 0;
    AU_SPEAK = 0;
    AU_SZERO = 0;
    AU_SSAMP = 0;
    AU_SJUMP = 0;
    AU_SUNK = 0;
    AU_CLIPS = 0;
    AU_BADPRED = 0;
    AU_S2BIT = 0;
    AU_BADCNT = 0;
    AU_BIGB = 0;
    AU_BIGA = 0;
    AU_TRACE = false;
    if (AU_LOG >= 2) {
        if (AU_TASKN <= AU_TRACEN) { AU_TRACE = true; }
        if ((AU_TASKN % AU_TRACEEVERY) == 0) { AU_TRACE = true; }
    }
    if (AU_TRACE) {
        let t: Str.String;
        t.append("au ==== audio task ");
        t.appendInt(AU_TASKN);
        auKH(&t, " list@", data, 6);
        auKI(&t, " size=", size);
        auKI(&t, " cmds=", nc);
        if (AU_ISNEAD) { t.append(" abi=NEAD"); } else { t.append(" abi=1"); }
        auKH(&t, " seg0=", AU_SEG[0], 6);
        auKH(&t, " seg1=", AU_SEG[1], 6);
        auKH(&t, " seg2=", AU_SEG[2], 6);
        auKH(&t, " seg3=", AU_SEG[3], 6);
        auPrint(t.cstr());
    }
}

function auTaskEnd() => void {
    let why: Str.String;
    let bad: bool = false;
    if (AU_SSAVE == 0) { why.append(" NO-SAVEBUFF"); bad = true; }
    if (AU_SSAMP > 0 && AU_SPEAK == 0) { why.append(" SILENT-OUTPUT"); bad = true; }
    if (AU_PVALID && AU_PPEAK > 1500 && AU_SPEAK < 30) { why.append(" DROPOUT"); auKI(&why, "(prev peak=", AU_PPEAK); why.append(")"); bad = true; }
    if (AU_PVALID && AU_PPEAK < 30 && AU_SPEAK > 1500) { why.append(" RESTART"); auKI(&why, "(prev peak=", AU_PPEAK); why.append(")"); bad = true; }
    if (AU_SJUMP > 40000) { auKI(&why, " BIG-STEP=", AU_SJUMP); bad = true; }
    if (AU_PVALID && AU_BIGB > 0 && AU_PBIGB > 0) {
        let dl: int = auAbs(AU_BIGF0 - AU_PBIGL0);
        let dr: int = auAbs(AU_BIGF1 - AU_PBIGL1);
        if (dl > 12000 || dr > 12000) { auKI(&why, " BOUNDARY-CLICK(dL=", dl); auKI(&why, " dR=", dr); why.append(")"); bad = true; }
    }
    if (AU_BADPRED > 0) { auKI(&why, " ADPCM-PREDICTOR-OUTSIDE-CODEBOOK=", AU_BADPRED); bad = true; }
    if (AU_SUNK > 0) { auKI(&why, " SKIPPED-COMMANDS=", AU_SUNK); bad = true; }
    if (AU_CLIPS > 200) { auKI(&why, " MANY-CLIPS=", AU_CLIPS); bad = true; }
    if (AU_S2BIT > 0) { auKI(&why, " 2BIT-ADPCM-FRAMES-IN-TASK=", AU_S2BIT); bad = true; }

    if (AU_TASKN <= 300 || (AU_TASKN % 30) == 0 || (bad && AU_ANOMN < AU_ANOMMAX)) {
        let t: Str.String;
        t.append("au task ");
        t.appendInt(AU_TASKN);
        t.append(":");
        auKI(&t, " adpcm=", AU_SADPCM);
        auKI(&t, " resample=", AU_SRES);
        auKI(&t, " envmix=", AU_SENV);
        auKI(&t, " saves=", AU_SSAVE);
        auKI(&t, " savedbytes=", AU_SSAVEB);
        auKI(&t, " output=", AU_BIGB);
        auKH(&t, "@", AU_BIGA as i64, 6);
        auKI(&t, " peak=", AU_SPEAK);
        auKI(&t, " zeros=", AU_SZERO);
        auKI(&t, "/", AU_SSAMP);
        auKI(&t, " maxstep=", AU_SJUMP);
        auKI(&t, " clips=", AU_CLIPS);
        auKI(&t, " | vol L=", AU_NVL & 65535);
        auKI(&t, " R=", AU_NVR & 65535);
        auKI(&t, " wet=", AU_NWETV & 65535);
        auKI(&t, " step L=", AU_NRL);
        auKI(&t, " R=", AU_NRR);
        auKI(&t, " wet=", AU_NRW);
        if (bad) {
            t.append("  <<<");
            t.append(why.cstr());
        }
        auPrint(t.cstr());
    }
    if (bad) {
        AU_ANOMN = AU_ANOMN + 1;
        if (AU_ANOMN == AU_ANOMMAX) { auPrint("au (anomaly line limit reached: anomalies are no longer printed outside the regular summary lines)"); }
    }
    AU_PPEAK = AU_SPEAK;
    AU_PVALID = AU_SSAMP > 0;
    if (AU_BIGB > 0) {
        AU_PBIGB = AU_BIGB;
        AU_PBIGL0 = AU_BIGL0;
        AU_PBIGL1 = AU_BIGL1;
    }
    if ((AU_TASKN % 120) == 0) {
        let h: Str.String;
        h.append("au command histogram, last 120 tasks:");
        for (let i: int = 0; i < 256; i = i + 1) {
            if (AU_HIST[i] > 0) {
                h.append(" ");
                n64Hex(&h, i as i64, 2);
                auKI(&h, "=", AU_HIST[i]);
                AU_HIST[i] = 0;
            }
        }
        auPrint(h.cstr());
    }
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
    let nfr: int = (AU_CNT + 31) / 32;       // the real ucode aligns the count UP to 32 bytes (one frame = 16 samples); rounding down lost a frame and left a stale history
    AU_CSUM = 0;
    AU_CHI = 0;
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
        if (pred * 16 >= AU_TABN) { AU_BADPRED = AU_BADPRED + 1; }
        AU_CSUM = AU_CSUM + scale;
        if (scale >= 10) { AU_CHI = AU_CHI + 1; }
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
                if (ov > 32767 || ov < -32768) { AU_CLIPS = AU_CLIPS + 1; }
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
    if (AU_LOG > 0) { auLogAdpcm(flags, nfr, addr); }
}

function auResX(i: int) => int {
    if (i < 0) { return AU_RT[4 + i]; }
    return auDrs(AU_IN + i * 2);
}

// ---- A_RESAMPLE: pitch is 16.16 /2 (0x8000 = 1.0). State in RDRAM: 4 history samples + 16 bit phase (own layout). ----
function auResample(flags: int, pitch: int, addr: i64) => void {
    let step: int = (pitch & 65535) * 2;
    let n: int = ((AU_CNT + 15) & 65520) / 2;      // the real ucode aligns the byte count up to 16
    if (n > 2040) { n = 2040; }
    let pos: int = 0;
    if ((flags & 1) != 0) {
        for (let k: int = 0; k < 4; k = k + 1) { AU_RBUF[k] = 0; }
    } else {
        for (let k: int = 0; k < 4; k = k + 1) { AU_RBUF[k] = auRam16s(addr + ((k * 2) as i64)); }
        pos = auRam16s(addr + 8) & 65535;
    }
    let pos0: int = pos;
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
    if (AU_LOG > 0) {
        AU_SRES = AU_SRES + 1;
        if (AU_TRACE) { auLogResample(flags, pitch, pos0, pos, n, last); }
    }
}

function auLoad(dm: int, ra: int, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { AU_DM[(dm + i) & 4095] = N64_RDRAM[(ra + i) & 8388607]; }
}

function auSave(dm: int, ra: int, n: int) => void {
    if (AU_LOG > 0) { auNoteSave(dm, ra, n); }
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
    let e0: int = AU_NVL & 65535;
    let e1: int = AU_NVR & 65535;
    let e2: int = AU_NWETV & 65535;
    if (AU_LOG > 0) {
        AU_SENV = AU_SENV + 1;
        if (AU_TRACE) { auScan(dmi, n * 2); }
    }
    let inPeak: int = AU_SC_PEAK;
    // polarity flags of the real ucode (w1 bits 3..0 = xor of dry L, dry R, wet L, wet R with 0xFFFF): they invert the signal for the surround effect
    let x0: int = 0 - (((w1 >> 3) & 1) as int);
    let x1: int = 0 - (((w1 >> 2) & 1) as int);
    let x2: int = 0 - (((w1 >> 1) & 1) as int);
    let x3: int = 0 - ((w1 & 1) as int);
    for (let i: int = 0; i < n; i = i + 8) {
        let vl: int = AU_NVL & 65535;
        let vr: int = AU_NVR & 65535;
        let vw: int = AU_NWETV & 65535;
        for (let j: int = 0; j < 8; j = j + 1) {
            let o: int = (i + j) * 2;
            let s: int = auDrs(dmi + o);
            let l: int = ((s * vl) >> 16) ^ x0;
            let r: int = ((s * vr) >> 16) ^ x1;
            let l2: int = ((l * vw) >> 16) ^ x2;
            let r2: int = ((r * vw) >> 16) ^ x3;
            auMixAdd(dl + o, l);
            auMixAdd(dr + o, r);
            auMixAdd(wl + o, l2);
            auMixAdd(wr + o, r2);
        }
        AU_NVL = (AU_NVL + AU_NRL) & 65535;
        AU_NVR = (AU_NVR + AU_NRR) & 65535;
        AU_NWETV = (AU_NWETV + AU_NRW) & 65535;
    }
    if (AU_TRACE) {
        auScan(dl, n * 2);
        let t: Str.String;
        t.append("au     envmix:");
        auKH(&t, " in=", dmi as i64, 3);
        auKI(&t, " count=", count);
        auKI(&t, " swap=", swap);
        auKH(&t, " dryL=", dl as i64, 3);
        auKH(&t, " dryR=", dr as i64, 3);
        auKH(&t, " wetL=", wl as i64, 3);
        auKH(&t, " wetR=", wr as i64, 3);
        auKI(&t, " | vol L=", e0);
        auKI(&t, " R=", e1);
        auKI(&t, " wet=", e2);
        auKI(&t, " -> L=", AU_NVL & 65535);
        auKI(&t, " R=", AU_NVR & 65535);
        auKI(&t, " wet=", AU_NWETV & 65535);
        auKI(&t, " | step L=", AU_NRL);
        auKI(&t, " R=", AU_NRR);
        auKI(&t, " wet=", AU_NRW);
        auKI(&t, " | input peak=", inPeak);
        auKI(&t, " dry-left buffer peak after=", AU_SC_PEAK);
        auPrint(t.cstr());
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
    if (AU_LOG > 0) { auTaskBegin(data, size, nc); }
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
        if (AU_LOG > 0) {
            AU_HIST[rawCmd & 255] = AU_HIST[rawCmd & 255] + 1;
            if (AU_TRACE) { auTraceCmd(k, rawCmd, cmd, w1, w2); }
        }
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
            if (tn > 256) { tn = 256; }
            AU_TABN = tn;
            for (let i: int = 0; i < tn; i = i + 1) { AU_TAB[i] = auRam16s(ta + ((i * 2) as i64)); }
            AU_BOOKNZ = 0;
            for (let i: int = 0; i < tn; i = i + 1) { if (AU_TAB[i] != 0) { AU_BOOKNZ = AU_BOOKNZ + 1; } }
            if (AU_TRACE) { auLogBook(ta, tn); }
        } else if (cmd == 12) {
            let g: int = lo1;
            if (g >= 32768) { g = g - 65536; }
            let mcnt: int = fl * 16;
            if (mcnt == 0) { mcnt = 368; }
            let mn: int = mcnt / 2;
            auMixer(hi2, lo2, g, mn);
        } else if (cmd == 13) {
            let ic: int = AU_CNT / 4;
            let io: int = AU_OUT;
            if (AU_ISNEAD) {
                // NEAD INTERLEAVE: bytes per channel in w1 bits 12..23 (x16 aligned), dest dmem in w1 low 12 bits.
                // Stereo frames = bytes per channel / 2 (e.g. 0x160 = 352 bytes = 176 frames = 704 bytes out).
                ic = (((w1 >> 12) & 4080) as int) / 2;
                io = lo1 & 4095;
            }
            auInterleave(io, hi2, lo2, ic);
        } else if (cmd == 14) {
            AU_SUNK = AU_SUNK + 1;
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
            AU_SUNK = AU_SUNK + 1;
            n64Note(141, "audio hle: NEAD cmd 0x10 not implemented, skipped");
        } else {
            AU_SUNK = AU_SUNK + 1;
            let t: Str.String;
            t.append("audio hle: unknown audio command 0x");
            n64Hex(&t, rawCmd as i64, 2);
            t.append(", skipped");
            n64Note(100 + rawCmd, t.cstr());
        }
    }
    if (AU_LOG > 0) { auTaskEnd(); }
}
