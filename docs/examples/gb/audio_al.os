// audio_al.os
// General purpose PCM stream output on OpenAL Soft (standard/1/c/openal.os), shared by every emulator core.
// Signed 16-bit samples, mono or stereo (stereo is interleaved L, R, L, R ...). One "frame" = one sample per channel.
//
// Usage:
//     let out: Audio.PcmOut;
//     out.open(44100);                  // stereo, the default every core uses today
//     out.openEx(32000, 2, 1024);       // rate, channels (1 or 2), frames per chunk (64 .. 2048)
//     out.push(samples, frames);        // returns how many frames were accepted
//     out.flush();                      // drop everything queued (use on reset, load state, game change)
//     out.close();
//
// Cores differ in rate (GB/GBA 44100, NES/SNES 32000 or 48000 ...) and in how they produce audio, so this module
// knows nothing about any of them: the core hands over a pointer and a frame count, and push() queues it.
//
// How it works: samples are collected into chunks, each chunk is copied into one of 12 OpenAL buffers and queued on a
// single source. Finished buffers are reclaimed on every call and go to the BACK of a first-in-first-out free list, so a
// buffer is never refilled right after OpenAL gave it back. While the source is not playing (start, underrun, flush) chunks are
// held back; playback (re)starts once 3 chunks are ready.
module AL = import "standard/1/c/openal.os";

let AL_FORMAT_MONO16: int = 0x1101;
let AL_FORMAT_STEREO16: int = 0x1103;
let AL_SOURCE_STATE: int = 0x1010;
let AL_PLAYING: int = 0x1012;
let AL_BUFFERS_PROCESSED: int = 0x1016;
let AL_BUFFER: int = 0x1009;

// Debug switch: ask OpenAL Soft for direct channels / no spatialization on the source (see openEx). Set to false to test whether
// those two source properties are responsible for errors or for a change in sound.
let USE_DIRECT: bool = true;

let MAX_CHUNK: int = 2048;  // largest chunk in frames (stereo: 4096 samples)
let NBUF: int = 12;         // buffers in flight
let STAGE: i16[4096];       // MAX_CHUNK * 2 samples
let BUFS: u32[12];          // all buffer ids
let FREE: u32[12];          // free list, used as a ring: first-in-first-out
let PRE0: i16[4096];        // pre-roll: first chunk held back while the source is not playing
let PRE1: i16[4096];        // pre-roll: second chunk
let PRE2: i16[4096];        // pre-roll: third chunk
let ALERRS: i64[8];         // debug: OpenAL errors per call site (1 processed query, 2 unqueue, 3 bufferData, 4 queue, 5 play, 6 detach, 7 state query)

struct PcmOut {
    dev: void* = nullptr;
    ctx: void* = nullptr;
    src: u32 = 0;
    rate: int = 44100;
    channels: int = 2;
    chunk: int = 1024;      // frames per buffer (about 23 ms at 44100 Hz)
    stageN: int = 0;        // frames waiting in STAGE
    freeN: int = 0;         // buffers in the free ring
    fHead: int = 0;         // ring position of the oldest free buffer
    preN: int = 0;          // chunks held in PRE0..PRE2 waiting for playback to (re)start
    plays: int = 0;         // debug: how many times alSourcePlay was called
    errN: int = 0;          // debug: OpenAL errors seen
    lastErr: int = 0;       // debug: last OpenAL error code (0xA001 invalid name, 0xA002 invalid enum, 0xA003 invalid value, 0xA004 invalid operation)
    errSite: int = 0;       // debug: call site of the last error (see ALERRS)
    errDirect: int = 0;     // debug: error from enabling direct channels at open (0xA002 = extension missing)
    errSpat: int = 0;       // debug: error from disabling spatialization at open
    isOpen: bool = false;

    // Stereo output at `rate` Hz with the default chunk size.
    open(rate: int) => bool {
        return this.openEx(rate, 2, 1024);
    }

    openEx(rate: int, channels: int, chunk: int) => bool {
        if (this.isOpen) { return true; }
        let ch: int = channels;
        if (ch < 1) { ch = 1; }
        if (ch > 2) { ch = 2; }
        let ck: int = chunk;
        if (ck < 64) { ck = 64; }
        if (ck > MAX_CHUNK) { ck = MAX_CHUNK; }
        this.dev = AL.alcOpenDevice(nullptr);
        if (this.dev == nullptr) { return false; }
        this.ctx = AL.alcCreateContext(this.dev, nullptr);
        if (this.ctx == nullptr) { AL.alcCloseDevice(this.dev); this.dev = nullptr; return false; }
        AL.alcMakeContextCurrent(this.ctx);
        let s: u32 = 0;
        AL.alGenSources(1, &s);
        this.src = s;
        // OpenAL Soft normally renders a stereo source through two virtual speakers and, with HRTF on (the default on headphones),
        // through the HRTF filters, which sounds dull and phasey for music. A PCM stream should reach the output untouched, so ask for
        // direct channels (AL_DIRECT_CHANNELS_SOFT 0x1033 = AL_REMIX_UNMATCHED_SOFT 2) and no spatialization (AL_SOURCE_SPATIALIZE_SOFT
        // 0x1214 = AL_FALSE). The error codes are kept for the debug line.
        AL.alGetError();
        if (USE_DIRECT) {
            AL.alSourcei(s, 0x1033, 2);
            this.errDirect = AL.alGetError();
            AL.alSourcei(s, 0x1214, 0);
            this.errSpat = AL.alGetError();
        }
        AL.alGenBuffers(NBUF, BUFS);
        AL.alGetError();
        this.resetFree();
        this.stageN = 0;
        this.preN = 0;
        this.rate = rate;
        this.channels = ch;
        this.chunk = ck;
        this.isOpen = true;
        return true;
    }

    // debug: remembers an OpenAL error (and the call site that was just made), if there is one
    chkAt(site: int) => void {
        let e: int = AL.alGetError();
        if (e != 0) {
            this.errN = this.errN + 1;
            this.lastErr = e;
            this.errSite = site;
            ALERRS[site] = ALERRS[site] + 1;
        }
    }

    // free ring: every buffer is free again
    resetFree() => void {
        for (let i: int = 0; i < NBUF; i = i + 1) { FREE[i] = BUFS[i]; }
        this.fHead = 0;
        this.freeN = NBUF;
    }

    // takes the OLDEST free buffer (caller guarantees freeN > 0)
    popFree() => u32 {
        let b: u32 = FREE[this.fHead];
        this.fHead = (this.fHead + 1) % NBUF;
        this.freeN = this.freeN - 1;
        return b;
    }

    // returns a buffer to the BACK of the ring
    pushFree(b: u32) => void {
        if (this.freeN < NBUF) {
            FREE[(this.fHead + this.freeN) % NBUF] = b;
            this.freeN = this.freeN + 1;
        }
    }

    // Moves buffers OpenAL has finished playing back into the free ring.
    reclaim() => void {
        let done: int = 0;
        AL.alGetSourcei(this.src, AL_BUFFERS_PROCESSED, &done);
        this.chkAt(1);
        for (let i: int = 0; i < done; i = i + 1) {
            let b: u32 = 0;
            AL.alSourceUnqueueBuffers(this.src, 1, &b);
            this.chkAt(2);
            this.pushFree(b);
        }
    }

    // Sends the full stage chunk to OpenAL. Caller guarantees freeN > 0.
    // While the source is PLAYING a chunk is simply queued. In every other state (first start, after an underrun, after flush) the
    // chunk is held back in PRE0..PRE2; once three are ready the source is wiped (AL_BUFFER 0), all are queued and alSourcePlay is called.
    // This never relies on what OpenAL reports for a STOPPED source: it marks every queued buffer as processed, so queueing onto a
    // stopped source made reclaim() throw each new buffer away and playback stayed silent for good.
    submit() => void {
        let st: int = 0;
        AL.alGetSourcei(this.src, AL_SOURCE_STATE, &st);
        this.chkAt(7);
        let fmt: int = AL_FORMAT_STEREO16;
        if (this.channels == 1) { fmt = AL_FORMAT_MONO16; }
        let n: int = this.chunk * this.channels;
        let bytes: int = n * 2;
        if (st == AL_PLAYING) {
            let b: u32 = this.popFree();
            AL.alBufferData(b, fmt, STAGE as void*, bytes, this.rate);
            this.chkAt(3);
            AL.alSourceQueueBuffers(this.src, 1, &b);
            this.chkAt(4);
            this.stageN = 0;
            return;
        }
        if (this.preN == 0) {
            for (let i: int = 0; i < n; i = i + 1) { PRE0[i] = STAGE[i]; }
        } else if (this.preN == 1) {
            for (let i: int = 0; i < n; i = i + 1) { PRE1[i] = STAGE[i]; }
        } else {
            for (let i: int = 0; i < n; i = i + 1) { PRE2[i] = STAGE[i]; }
        }
        this.preN = this.preN + 1;
        this.stageN = 0;
        // (re)start only with 3 chunks (about 70 ms) in hand: a restart with 2 left almost no cushion and underran again at once
        if (this.preN < 3) { return; }
        AL.alSourcei(this.src, AL_BUFFER, 0);
        this.chkAt(6);
        this.resetFree();
        let b0: u32 = this.popFree();
        let b1: u32 = this.popFree();
        let b2: u32 = this.popFree();
        AL.alBufferData(b0, fmt, PRE0 as void*, bytes, this.rate);
        this.chkAt(3);
        AL.alBufferData(b1, fmt, PRE1 as void*, bytes, this.rate);
        this.chkAt(3);
        AL.alBufferData(b2, fmt, PRE2 as void*, bytes, this.rate);
        this.chkAt(3);
        AL.alSourceQueueBuffers(this.src, 1, &b0);
        this.chkAt(4);
        AL.alSourceQueueBuffers(this.src, 1, &b1);
        this.chkAt(4);
        AL.alSourceQueueBuffers(this.src, 1, &b2);
        this.chkAt(4);
        this.preN = 0;
        AL.alSourcePlay(this.src);
        this.plays = this.plays + 1;
        this.chkAt(5);
    }

    // Queues up to `frames` frames (`channels` i16 per frame). Returns how many were accepted.
    push(samples: i16*, frames: int) => int {
        if (!this.isOpen) { return 0; }
        this.reclaim();
        let ch: int = this.channels;
        let pushed: int = 0;
        let stop: bool = false;
        while (pushed < frames && !stop) {
            let n: int = frames - pushed;
            let room: int = this.chunk - this.stageN;
            if (n > room) { n = room; }
            for (let i: int = 0; i < n * ch; i = i + 1) { STAGE[this.stageN * ch + i] = samples[pushed * ch + i]; }
            this.stageN = this.stageN + n;
            pushed = pushed + n;
            if (this.stageN == this.chunk) {
                if (this.freeN > 0) { this.submit(); } else { stop = true; }
            }
        }
        return pushed;
    }

    // Drops everything that is queued or staged. Use when the game is reset, a state is loaded or a new game starts,
    // so old sound does not play on top of the new one.
    flush() => void {
        if (!this.isOpen) { return; }
        AL.alSourceStop(this.src);
        AL.alSourcei(this.src, AL_BUFFER, 0);
        this.chkAt(6);
        this.resetFree();
        this.stageN = 0;
        this.preN = 0;
    }

    // debug: OpenAL source state (0x1012 = playing, 0x1013 = paused, 0x1014 = stopped, 0x1011 = initial)
    srcState() => int {
        if (!this.isOpen) { return 0; }
        let st: int = 0;
        AL.alGetSourcei(this.src, AL_SOURCE_STATE, &st);
        return st;
    }

    // debug counters
    playCount() => int { return this.plays; }
    errCount() => int { return this.errN; }
    lastError() => int { return this.lastErr; }
    lastSite() => int { return this.errSite; }
    siteErr(i: int) => int { return ALERRS[i] as int; }
    directErr() => int { return this.errDirect; }
    spatErr() => int { return this.errSpat; }

    // Frames waiting to be played (accurate to one chunk) / frames that can still be pushed.
    queued() => int {
        if (!this.isOpen) { return 0; }
        this.reclaim();
        return (NBUF - this.freeN) * this.chunk + this.preN * this.chunk + this.stageN;
    }
    space() => int {
        if (!this.isOpen) { return 0; }
        this.reclaim();
        return this.freeN * this.chunk + (this.chunk - this.stageN);
    }

    close() => void {
        if (!this.isOpen) { return; }
        AL.alSourceStop(this.src);
        AL.alSourcei(this.src, AL_BUFFER, 0);
        let s: u32 = this.src;
        AL.alDeleteSources(1, &s);
        AL.alDeleteBuffers(NBUF, BUFS);
        AL.alcMakeContextCurrent(nullptr);
        AL.alcDestroyContext(this.ctx);
        AL.alcCloseDevice(this.dev);
        this.ctx = nullptr;
        this.dev = nullptr;
        this.isOpen = false;
    }
}
