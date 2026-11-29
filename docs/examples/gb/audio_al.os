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
// How it works: samples are collected into chunks, each chunk is copied into one of 8 OpenAL buffers and queued on a
// single source. Finished buffers are reclaimed on every call. Playback starts once 2 buffers are queued and
// restarts by itself after an underrun.
module AL = import "standard/1/c/openal.os";

let AL_FORMAT_MONO16: int = 0x1101;
let AL_FORMAT_STEREO16: int = 0x1103;
let AL_SOURCE_STATE: int = 0x1010;
let AL_PLAYING: int = 0x1012;
let AL_BUFFERS_PROCESSED: int = 0x1016;
let AL_BUFFER: int = 0x1009;

let MAX_CHUNK: int = 2048;  // largest chunk in frames (stereo: 4096 samples)
let NBUF: int = 8;          // buffers in flight
let STAGE: i16[4096];       // MAX_CHUNK * 2 samples
let BUFS: u32[8];           // all buffer ids
let FREE: u32[8];           // buffers not currently queued

struct PcmOut {
    dev: void* = nullptr;
    ctx: void* = nullptr;
    src: u32 = 0;
    rate: int = 44100;
    channels: int = 2;
    chunk: int = 1024;      // frames per buffer (about 23 ms at 44100 Hz)
    stageN: int = 0;        // frames waiting in STAGE
    freeN: int = 0;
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
        AL.alGenBuffers(NBUF, BUFS);
        for (let i: int = 0; i < NBUF; i = i + 1) { FREE[i] = BUFS[i]; }
        this.freeN = NBUF;
        this.stageN = 0;
        this.rate = rate;
        this.channels = ch;
        this.chunk = ck;
        this.isOpen = true;
        return true;
    }

    // Moves buffers OpenAL has finished playing back into the free list.
    reclaim() => void {
        let done: int = 0;
        AL.alGetSourcei(this.src, AL_BUFFERS_PROCESSED, &done);
        for (let i: int = 0; i < done; i = i + 1) {
            let b: u32 = 0;
            AL.alSourceUnqueueBuffers(this.src, 1, &b);
            FREE[this.freeN] = b;
            this.freeN = this.freeN + 1;
        }
    }

    // Sends the full stage chunk to OpenAL. Caller guarantees freeN > 0.
    submit() => void {
        this.freeN = this.freeN - 1;
        let b: u32 = FREE[this.freeN];
        let fmt: int = AL_FORMAT_STEREO16;
        if (this.channels == 1) { fmt = AL_FORMAT_MONO16; }
        AL.alBufferData(b, fmt, STAGE as void*, this.chunk * this.channels * 2, this.rate);
        AL.alSourceQueueBuffers(this.src, 1, &b);
        this.stageN = 0;
        let st: int = 0;
        AL.alGetSourcei(this.src, AL_SOURCE_STATE, &st);
        if (st != AL_PLAYING && (NBUF - this.freeN) >= 2) { AL.alSourcePlay(this.src); }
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
        this.reclaim();
        this.stageN = 0;
    }

    // Frames waiting to be played (accurate to one chunk) / frames that can still be pushed.
    queued() => int {
        if (!this.isOpen) { return 0; }
        this.reclaim();
        return (NBUF - this.freeN) * this.chunk + this.stageN;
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
