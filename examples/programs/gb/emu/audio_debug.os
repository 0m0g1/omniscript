// [emu] examples/programs/gb/emu/audio_debug.os: EmuCtx, sound push, WAV / tone debug, Auto-state writer thread. Included by emu.os (textual paste, order matters).
// ---------- emulation thread ----------
// The window thread (main) does UI, input and drawing. This thread runs the core, feeds the sound, flushes the battery
// save every second and writes the Auto state every 20 s. Whoever touches gb / adv / SAVEBUF holds ctx.em.
// ctx.am serialises every call into the PcmOut (push from this thread, flush/close from the window thread).
struct EmuCtx {
    gb: GB.GameBoy* = nullptr;
    adv: GBA.GameBoyAdvance* = nullptr;
    snd: Audio.PcmOut* = nullptr;
    sp: char* = nullptr;           // battery save path of the running game
    sndOk: bool = false;
    em: Thr.Mutex;                 // guards the cores, SAVEBUF
    am: Thr.Mutex;                 // guards the PcmOut
    fm: Thr.Mutex;                 // guards PSSHOW, so drawing never waits for a slow PS1 frame
    run: Thr.Atomic;               // 1 while the game screen is showing a running game
    quit: Thr.Atomic;
    kind: Thr.Atomic;              // 0 none, 1 GB/GBC, 2 GBA, 3 PS1
    paused: Thr.Atomic;
    fast: Thr.Atomic;
    mute: Thr.Atomic;
    keys: Thr.Atomic;              // held buttons (core bit layout), written by the window thread
    applied: Thr.Atomic;           // buttons already sent to the core; the window thread sets 0 after a reset / new game
    toast: Thr.Atomic;             // set to 1 when the battery save was written
    slot: Thr.Atomic;              // library slot of the running game
    log: Thr.Atomic;               // 1 = print audio / timing problems to the console (--debug or F9)
}

function b2i(b: bool) => i64 {
    if (b) { return 1; }
    return 0;
}

let SND_PUSHES: int = 0;      // debug: sndPush calls / frames offered / frames accepted / pushes that found an empty queue / flushes
let SND_OFFERED: int = 0;
let SND_ACCEPTED: int = 0;
let SND_EMPTY: int = 0;
let SND_FLUSHES: int = 0;
let SND_STATE: int = 0;
let SND_ERRN: int = 0;        // debug: OpenAL error count / last code / open-time errors (direct channels, spatialize)
let SND_ERR: int = 0;
let SND_ESITE: int = 0;       // debug: call site of the last OpenAL error and the error counts of unqueue / bufferData / queue / play
let SND_EUQ: int = 0;
let SND_EBUF: int = 0;
let SND_EQ: int = 0;
let SND_EPL: int = 0;
let SND_ERRD: int = 0;
let SND_ERRS: int = 0;
let SND_PLAYS: int = 0;       // debug: alSourcePlay calls
let SND_LEVEL: int = 0;       // frames queued in the PcmOut after the last push (audio-driven pacing for the PS1)

// extended push log (needs ctx.log on, i.e. --debug / F9). Lines start with "snd ".
let SND_XLOG: bool = true;
let SND_XN: int = 0;           // pushes logged
let SND_WN: int = 0;           // pushes in the current statistics window
let SND_WNMIN: int = 1000000;  // frames per push, min / max in the window
let SND_WNMAX: int = 0;
let SND_WQMIN: int = 1000000;  // queue level before each push, min / max in the window
let SND_WQMAX: int = 0;
let SND_WEMPTY: int = 0;       // pushes that found an empty queue
let SND_WPART: int = 0;        // pushes that were only partly accepted
let SND_WZERO: int = 0;        // pushes with 0 frames

function sndFlush(c: EmuCtx*) => void {
    if (!c.sndOk) { return; }
    SND_FLUSHES = SND_FLUSHES + 1;
    c.am.lock();
    c.snd.flush();
    c.am.unlock();
    SND_LEVEL = 0;
}

function sndPush(c: EmuCtx*, p: i16*, n: int) => void {
    c.am.lock();
    let q: int = c.snd.queued();
    let got: int = c.snd.push(p, n);
    SND_STATE = c.snd.srcState();
    SND_LEVEL = c.snd.queued();
    SND_PLAYS = c.snd.playCount();
    SND_ERRN = c.snd.errCount();
    SND_ERR = c.snd.lastError();
    SND_ERRD = c.snd.directErr();
    SND_ESITE = c.snd.lastSite();
    SND_EUQ = c.snd.siteErr(2);
    SND_EBUF = c.snd.siteErr(3);
    SND_EQ = c.snd.siteErr(4);
    SND_EPL = c.snd.siteErr(5);
    SND_ERRS = c.snd.spatErr();
    c.am.unlock();
    SND_PUSHES = SND_PUSHES + 1;
    SND_OFFERED = SND_OFFERED + n;
    SND_ACCEPTED = SND_ACCEPTED + got;
    if (q == 0) { SND_EMPTY = SND_EMPTY + 1; }
    if (SND_XLOG && c.log.load() != 0) {
        SND_XN = SND_XN + 1;
        SND_WN = SND_WN + 1;
        if (n < SND_WNMIN) { SND_WNMIN = n; }
        if (n > SND_WNMAX) { SND_WNMAX = n; }
        if (q < SND_WQMIN) { SND_WQMIN = q; }
        if (q > SND_WQMAX) { SND_WQMAX = q; }
        if (q == 0) { SND_WEMPTY = SND_WEMPTY + 1; }
        if (got < n) { SND_WPART = SND_WPART + 1; }
        if (n == 0) { SND_WZERO = SND_WZERO + 1; }
        if (SND_XN <= 200) {
            Console.print("snd push #"); Console.print(SND_XN);
            Console.print(": offered="); Console.print(n);
            Console.print(" accepted="); Console.print(got);
            Console.print(" queue before="); Console.print(q);
            Console.print(" after="); Console.print(SND_LEVEL);
            Console.print(" alState="); Console.println(SND_STATE);
        }
        if (SND_WN >= 60) {
            Console.print("snd stats (last 60 pushes): frames/push min="); Console.print(SND_WNMIN);
            Console.print(" max="); Console.print(SND_WNMAX);
            Console.print(" | queue before min="); Console.print(SND_WQMIN);
            Console.print(" max="); Console.print(SND_WQMAX);
            Console.print(" | empty-queue pushes="); Console.print(SND_WEMPTY);
            Console.print(" partial pushes="); Console.print(SND_WPART);
            Console.print(" zero-length pushes="); Console.print(SND_WZERO);
            Console.print(" | level now="); Console.print(SND_LEVEL);
            Console.print(" plays="); Console.print(SND_PLAYS);
            Console.print(" alErrN="); Console.println(SND_ERRN);
            SND_WN = 0;
            SND_WNMIN = 1000000;
            SND_WNMAX = 0;
            SND_WQMIN = 1000000;
            SND_WQMAX = 0;
            SND_WEMPTY = 0;
            SND_WPART = 0;
            SND_WZERO = 0;
        }
    }
    if (c.log.load() != 0) {
        if (q == 0) { Console.println("emu: audio underrun (nothing was queued)"); }
        if (got < n) { Console.print("emu: audio overflow, dropped "); Console.print(n - got); Console.println(" frames"); }
    }
}

// ---- debug: records the raw PS1 SPU output (before OpenAL) to ps1_spu_capture.wav so it can be judged by ear ----
// If the WAV sounds clean, the fault is in playback (audio_al.os / pacing); if it is muffled or robotic too, it is in the SPU emulation.
let WAV_CAP: bool = false;        // set to false once the test is done
let WAV_SKIP: int = 0;           // PS1 frames to skip before recording (60 = 1 s), e.g. to start at a game's music
let WAV_MAX: int = 882000;       // i16 values = 10 s of 44.1 kHz stereo
let WAVBUF: i16[882000];
let WAVHDR: u8[44];
let WAV_N: int = 0;
let WAV_DONE: bool = false;

function wavPut32(off: int, v: int) => void {
    WAVHDR[off] = (v & 255) as u8;
    WAVHDR[off + 1] = ((v >> 8) & 255) as u8;
    WAVHDR[off + 2] = ((v >> 16) & 255) as u8;
    WAVHDR[off + 3] = ((v >> 24) & 255) as u8;
}

function wavCapture(p: i16*, frames: int) => void {
    if (WAV_DONE) { return; }
    if (WAV_SKIP > 0) { WAV_SKIP = WAV_SKIP - 1; return; }
    let n: int = frames * 2;
    if (WAV_N + n > WAV_MAX) { n = WAV_MAX - WAV_N; }
    for (let i: int = 0; i < n; i = i + 1) { WAVBUF[WAV_N + i] = p[i]; }
    WAV_N = WAV_N + n;
    if (WAV_N >= WAV_MAX) {
        WAV_DONE = true;
        for (let i: int = 0; i < 44; i = i + 1) { WAVHDR[i] = 0 as u8; }
        WAVHDR[0] = 82 as u8; WAVHDR[1] = 73 as u8; WAVHDR[2] = 70 as u8; WAVHDR[3] = 70 as u8;     // RIFF
        wavPut32(4, 36 + WAV_N * 2);
        WAVHDR[8] = 87 as u8; WAVHDR[9] = 65 as u8; WAVHDR[10] = 86 as u8; WAVHDR[11] = 69 as u8;   // WAVE
        WAVHDR[12] = 102 as u8; WAVHDR[13] = 109 as u8; WAVHDR[14] = 116 as u8; WAVHDR[15] = 32 as u8; // "fmt "
        wavPut32(16, 16);
        WAVHDR[20] = 1 as u8;                // PCM
        WAVHDR[22] = 2 as u8;                // stereo
        wavPut32(24, 44100);
        wavPut32(28, 176400);
        WAVHDR[32] = 4 as u8;                // block align
        WAVHDR[34] = 16 as u8;               // bits
        WAVHDR[36] = 100 as u8; WAVHDR[37] = 97 as u8; WAVHDR[38] = 116 as u8; WAVHDR[39] = 97 as u8; // "data"
        wavPut32(40, WAV_N * 2);
        let f: IO.File;
        if (f.open("ps1_spu_capture.wav", IO.MODE_WRITE)) {
            f.writeBytes(WAVHDR as void*, 44 as u64);
            f.writeBytes(WAVBUF as void*, (WAV_N * 2) as u64);
            f.close();
            Console.println("emu: wrote ps1_spu_capture.wav (10 s of raw SPU output)");
        } else {
            Console.println("emu: could not write ps1_spu_capture.wav");
        }
    }
}

// ---- debug: replaces the PS1 sound with a plain 441 Hz triangle wave on its way to OpenAL ----
// The SPU capture is clean, so this separates the data path (staging, queueing) and the OpenAL device from the SPU:
// a clean tone = data path fine; clicks / warble / dull tone = the fault is in audio_al.os or the OpenAL device / driver.
let TONE_TEST: bool = false;      // set to false once the test is done
let TONEBUF: i16[4096];
let TONE_PH: int = 0;

function toneFill(frames: int) => int {
    let n: int = frames;
    if (n > 2048) { n = 2048; }
    for (let i: int = 0; i < n; i = i + 1) {
        let pos: int = TONE_PH % 100;
        let v: int = 0;
        if (pos < 50) { v = pos * 320 - 8000; } else { v = (100 - pos) * 320 - 8000; }
        TONEBUF[i * 2] = v as i16;
        TONEBUF[i * 2 + 1] = v as i16;
        TONE_PH = TONE_PH + 1;
    }
    return n;
}

// Writer thread for the PS1 Auto state (see ps1AutoState). Keeps running until the program quits and the last job is written.
function asWriteJob() => void {
    let t0: u64 = Time.monotonicNs();
    let sp: Str.String;
    statePath(AS_SLOT, 0, false, &sp);
    let f: IO.File;
    let ok: bool = false;
    if (f.open(sp.cstr(), IO.MODE_WRITE)) {
        f.writeBytes(PS1.ps1StatePtr() as void*, AS_SN as u64);
        f.close();
        ok = true;
    }
    if (ok) {
        let tp: Str.String;
        statePath(AS_SLOT, 0, true, &tp);
        let g: IO.File;
        if (g.open(tp.cstr(), IO.MODE_WRITE)) {
            let pp: u8* = &PTHB[0];
            g.writeBytes(pp as void*, 76800 as u64);
            g.writeBytes(TSTAMP2 as void*, 4 as u64);
            g.close();
        }
    }
    AS_WRMS = ((Time.monotonicNs() - t0) / 1000000) as int;
}

function asWriter(arg: void*) => u32 {
    let c: EmuCtx* = arg as EmuCtx*;
    while (c.quit.load() == 0 || AS_BUSY != 0) {
        if (AS_BUSY == 1) {
            asWriteJob();
            if (LOG_EMU && c.log.load() != 0) {
                Console.print("emu: Auto state snapshot ");
                Console.print(AS_SNAPMS);
                Console.print(" ms on the emulation thread, files written in ");
                Console.print(AS_WRMS);
                Console.println(" ms on the writer thread");
            }
            AS_BUSY = 0;
        } else {
            Thr.sleepMs(10);
        }
    }
    return 0;
}
