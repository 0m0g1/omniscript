// n64/n64_ai.os  Audio Interface (base 0x04500000): 00 DRAM_ADDR | 04 LEN | 08 CONTROL | 0C STATUS | 10 DACRATE | 14 BITRATE
// The game queues up to two buffers (DRAM address + length in bytes, 16 bit stereo big-endian PCM). Every emulated frame the DAC "plays" freq / 60 frames
// from the queue (silence when empty), a finished buffer raises the AI interrupt. The played frames are resampled from 48681812 / (DACRATE + 1) Hz to
// 44100 Hz (linear) into AI_OUT, which emu_thread.os picks up through n64AudioPtr / n64AudioCount / n64AudioClear.
// Needs auRam16s (n64_audio_hle.os, included before this file).

let AI_ADDR: i64 = 0;
let AI_LEN: i64 = 0;
let AI_CTRL: i64 = 0;
let AI_DACRATE: i64 = 0;
let AI_BITRATE: i64 = 0;
let AI_QADDR: i64[2];
let AI_QLEN: i64[2];
let AI_QN: int = 0;
let AI_POS: int = 0;               // bytes already played of queue[0]
let AI_FACC: int = 0;              // remainder of freq / 60
let AI_PH: i64 = 0;                // resampler phase, 16.16 source frames
let AI_PL: int = 0;                // last source frame (left / right)
let AI_PR: int = 0;
let AI_SRC: i16[2048];
let AI_OUT: i16[16384];            // 44.1 kHz stereo, interleaved
let AI_ON: int = 0;                // frames waiting in AI_OUT
// debug counters (printed every 60 frames with --debug)
let AI_DN: int = 0;                // frames counted
let AI_DSIL: int = 0;              // source frames of silence the DAC had to play (queue ran dry)
let AI_DDROP: int = 0;             // LEN writes ignored because both slots were taken
let AI_DWR: int = 0;               // LEN writes accepted
let AI_DDONE: int = 0;             // buffers finished
let AI_DCLIP: int = 0;             // output frames lost because AI_OUT was full
let AI_DEMPTY: int = 0;            // emulated frames that started with an empty queue
// extended log (lines start with "au ai", printed through auPrint from n64_audio_hle.os). 0 = off, 1 = on.
let AI_LOG: int = 0;
let AI_FN: int = 0;                // frames logged
let AI_LW: int = 0;                // LEN writes logged
let AI_SWAP: int = 0 - 1;          // index (in this frame's source frames) where the last buffer switch happened, -1 = none
let AI_PPK: int = 0;               // peak of the previous frame's source
let AI_ANOM: int = 0;

function aiLogWrite(len: i64, qb: int) => void {
    AI_LW = AI_LW + 1;
    let dropped: bool = qb >= 2;
    if (AI_LW <= 300 || (AI_LW % 20) == 0 || dropped) {
        let t: Str.String;
        t.append("au ai LEN write #");
        t.appendInt(AI_LW);
        auKH(&t, " addr=", AI_ADDR, 6);
        auKI(&t, " len=", len as int);
        auKI(&t, " (frames=", (len as int) / 4);
        t.append(")");
        auKI(&t, " queue before=", qb);
        if (dropped) { t.append(" DROPPED(queue full)"); }
        auKI(&t, " | last HLE task=", AU_TASKN);
        auKH(&t, " its output@", AU_BIGA as i64, 6);
        auKI(&t, " bytes=", AU_BIGB);
        if ((AI_ADDR & 8388607) == (AU_BIGA as i64)) { t.append(" SAME-BUFFER"); } else { t.append(" different buffer"); }
        auPrint(t.cstr());
    }
}

// one line per emulated frame about the source frames the DAC just took from the queue (before resampling)
function aiLogFrame(freq: int, nf: int, got: int, qn0: int, qa0: i64, pos0: int) => void {
    AI_FN = AI_FN + 1;
    let peak: int = 0;
    let zero: int = 0;
    let ms: int = 0;
    let msAt: int = 0;
    for (let i: int = 0; i < nf; i = i + 1) {
        let l: int = AI_SRC[i * 2];
        let a: int = auAbs(l);
        if (a > peak) { peak = a; }
        if (l == 0) { zero = zero + 1; }
        if (i > 0) {
            let d: int = auAbs(l - AI_SRC[(i - 1) * 2]);
            if (d > ms) { ms = d; msAt = i; }
        }
    }
    let bj: int = 0;
    if (AI_FN > 1 && nf > 0) { bj = auAbs(AI_SRC[0] - AI_PL); }
    let why: Str.String;
    let bad: bool = false;
    if (got < nf) { auKI(&why, " SILENCE-FRAMES=", nf - got); bad = true; }
    if (qn0 == 0) { why.append(" QUEUE-EMPTY-AT-FRAME-START"); bad = true; }
    if (AI_FN > 1 && AI_PPK > 1500 && peak < 30) { why.append(" DROPOUT"); auKI(&why, "(prev peak=", AI_PPK); why.append(")"); bad = true; }
    if (AI_FN > 1 && AI_PPK < 30 && peak > 1500) { why.append(" RESTART"); auKI(&why, "(prev peak=", AI_PPK); why.append(")"); bad = true; }
    if (bj > 12000) { auKI(&why, " FRAME-BOUNDARY-CLICK=", bj); bad = true; }
    if (ms > 40000) {
        auKI(&why, " BIG-STEP=", ms);
        if (msAt == AI_SWAP) { why.append("(exactly at a buffer switch)"); }
        bad = true;
    }
    if (AI_FN <= 300 || (AI_FN % 30) == 0 || (bad && AI_ANOM < 600)) {
        let t: Str.String;
        t.append("au ai frame ");
        t.appendInt(AI_FN);
        t.append(":");
        auKI(&t, " freq=", freq);
        auKI(&t, " need=", nf);
        auKI(&t, " got=", got);
        auKI(&t, " queue=", qn0);
        auKI(&t, "->", AI_QN);
        auKH(&t, " buf0@", qa0, 6);
        auKI(&t, " pos=", pos0);
        auKI(&t, " | peak=", peak);
        auKI(&t, " zeros=", zero);
        auKI(&t, "/", nf);
        auKI(&t, " maxstep=", ms);
        auKI(&t, " at=", msAt);
        auKI(&t, " switchAt=", AI_SWAP);
        auKI(&t, " boundaryJump=", bj);
        auKI(&t, " pendingOut=", AI_ON);
        if (bad) {
            t.append("  <<<");
            t.append(why.cstr());
        }
        auPrint(t.cstr());
    }
    if (bad) { AI_ANOM = AI_ANOM + 1; }
    AI_PPK = peak;
}

function aiFreq() => int {
    if (AI_DACRATE < 100) { return 32000; }
    let r: i64 = 48681812 / (AI_DACRATE + 1);
    if (r < 4000) { r = 4000; }
    if (r > 48000) { r = 48000; }
    return r as int;
}

function aiRead(off: int) => i64 {
    if (off == 4) {
        if (AI_QN > 0) { return AI_QLEN[0] - (AI_POS as i64); }
        return 0;
    }
    if (off == 12) {                                    // STATUS: bit 30 busy, bit 31 + bit 0 full
        let r: i64 = 0;
        if (AI_QN > 0) { r = r | 1073741824; }
        if (AI_QN > 1) { r = r | 2147483649; }
        return r;
    }
    return 0;
}

function aiWrite(off: int, v: i64) => void {
    if (off == 0) { AI_ADDR = v & 16777215; }
    else if (off == 4) {
        let len: i64 = v & 262136;                      // multiple of 8, 18 bits
        if (AI_LOG > 0 && len != 0) { aiLogWrite(len, AI_QN); }
        if (len != 0 && AI_QN >= 2) { AI_DDROP = AI_DDROP + 1; }
        if (len != 0 && AI_QN < 2) {
            AI_DWR = AI_DWR + 1;
            AI_QADDR[AI_QN] = AI_ADDR;
            AI_QLEN[AI_QN] = len;
            AI_QN = AI_QN + 1;
        }
    }
    else if (off == 8) {
        AI_CTRL = v & 1;
        if (AI_LOG > 0) {
            let t: Str.String;
            auKI(&t, "au ai CONTROL write: DMA enable=", (v & 1) as int);
            auPrint(t.cstr());
        }
    }
    else if (off == 12) { miClear(MI_AI); }             // writing STATUS acknowledges the interrupt
    else if (off == 16) {
        AI_DACRATE = v & 16383;
        if (AI_LOG > 0) {
            let t: Str.String;
            auKI(&t, "au ai DACRATE write: dacrate=", (v & 16383) as int);
            auKI(&t, " -> freq=", aiFreq());
            auPrint(t.cstr());
        }
    }
    else if (off == 20) { AI_BITRATE = v & 15; }
}

function aiFrame() => void {
    // all "au ..." logging follows the debug switch (console printing on the emulation thread is slow enough to stutter the sound)
    if (N64_DEBUG) { AI_LOG = 1; AU_LOG = 2; } else { AI_LOG = 0; AU_LOG = 0; }
    let freq: int = aiFreq();
    AI_FACC = AI_FACC + freq;
    let nf: int = AI_FACC / 60;
    AI_FACC = AI_FACC - nf * 60;
    if (nf > 1000) { nf = 1000; }
    let qn0: int = AI_QN;
    let qa0: i64 = AI_QADDR[0];
    let pos0: int = AI_POS;
    AI_SWAP = 0 - 1;
    // 1. take nf source frames from the queue (silence if it runs dry)
    let got: int = 0;
    if (AI_QN == 0) { AI_DEMPTY = AI_DEMPTY + 1; }
    while (got < nf && AI_QN > 0) {
        let left: int = (((AI_QLEN[0] as int) - AI_POS) / 4);
        let take: int = nf - got;
        if (take > left) { take = left; }
        let base: int = ((AI_QADDR[0] + (AI_POS as i64)) & 8388607) as int;
        for (let i: int = 0; i < take; i = i + 1) {
            let ad: int = (base + i * 4) & 8388607;
            let lv: int = (N64_RDRAM[ad] << 8) | N64_RDRAM[(ad + 1) & 8388607];
            let rv: int = (N64_RDRAM[(ad + 2) & 8388607] << 8) | N64_RDRAM[(ad + 3) & 8388607];
            if (lv >= 32768) { lv = lv - 65536; }
            if (rv >= 32768) { rv = rv - 65536; }
            AI_SRC[(got + i) * 2] = lv as i16;
            AI_SRC[(got + i) * 2 + 1] = rv as i16;
        }
        got = got + take;
        AI_POS = AI_POS + take * 4;
        if (take <= 0 || AI_POS >= (AI_QLEN[0] as int)) {
            AI_QADDR[0] = AI_QADDR[1];
            AI_QLEN[0] = AI_QLEN[1];
            AI_QN = AI_QN - 1;
            AI_POS = 0;
            AI_DDONE = AI_DDONE + 1;
            AI_SWAP = got;
            miRaise(MI_AI);
        }
    }
    let realGot: int = got;
    AI_DSIL = AI_DSIL + (nf - got);
    while (got < nf) {
        AI_SRC[got * 2] = 0 as i16;
        AI_SRC[got * 2 + 1] = 0 as i16;
        got = got + 1;
    }
    if (AI_LOG > 0) { aiLogFrame(freq, nf, realGot, qn0, qa0, pos0); }
    // 2. resample freq -> 44100 (linear), phase carried across frames
    let step: i64 = ((freq as i64) * 65536) / 44100;
    let lim: i64 = (nf as i64) * 65536;
    let pos: i64 = AI_PH;
    while (pos < lim && AI_ON < 8190) {
        let idx: int = (pos >> 16) as int;
        let fr: i64 = pos & 65535;
        let l0: int = AI_PL;
        let r0: int = AI_PR;
        if (idx > 0) {
            l0 = AI_SRC[(idx - 1) * 2];
            r0 = AI_SRC[(idx - 1) * 2 + 1];
        }
        let l1: int = AI_SRC[idx * 2];
        let r1: int = AI_SRC[idx * 2 + 1];
        let lo: int = l0 + ((((l1 - l0) as i64) * fr) >> 16) as int;
        let ro: int = r0 + ((((r1 - r0) as i64) * fr) >> 16) as int;
        AI_OUT[AI_ON * 2] = lo as i16;
        AI_OUT[AI_ON * 2 + 1] = ro as i16;
        AI_ON = AI_ON + 1;
        pos = pos + step;
    }
    if (pos < lim) { AI_DCLIP = AI_DCLIP + 1; }
    AI_PH = pos - lim;
    if (AI_PH < 0) { AI_PH = 0; }
    if (nf > 0) {
        AI_PL = AI_SRC[(nf - 1) * 2];
        AI_PR = AI_SRC[(nf - 1) * 2 + 1];
    }
    AI_DN = AI_DN + 1;
    if (AI_DN >= 60) {
        if (N64_DEBUG) {
            let t: Str.String;
            t.append("n64 ai: freq="); t.appendInt(freq);
            t.append(" buffers done="); t.appendInt(AI_DDONE);
            t.append(" writes ok="); t.appendInt(AI_DWR);
            t.append(" writes DROPPED (queue full)="); t.appendInt(AI_DDROP);
            t.append(" frames that began with an EMPTY queue="); t.appendInt(AI_DEMPTY);
            t.append(" silence frames played="); t.appendInt(AI_DSIL);
            t.append(" output overflow="); t.appendInt(AI_DCLIP);
            Console.println(t.cstr());
        }
        AI_DN = 0; AI_DSIL = 0; AI_DDROP = 0; AI_DWR = 0; AI_DDONE = 0; AI_DCLIP = 0; AI_DEMPTY = 0;
    }
}

// host side (emu_thread.os): pointer to the interleaved 44.1 kHz stereo frames, how many, and "I took them"
function n64AudioPtr() => i16* { return &AI_OUT[0]; }
function n64AudioCount() => int { return AI_ON; }
function n64AudioClear() => void { AI_ON = 0; }
