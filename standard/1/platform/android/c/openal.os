// standard/1/platform/android/c/openal.os  (Android overlay of standard/1/c/openal.os)
// The part of OpenAL that PCM streaming needs (one source, queued buffers), implemented on AAudio (API 26+, libaaudio is
// linked automatically). Same names and signatures as the desktop file, so audio_al.os runs unchanged.
// A queued buffer counts as "processed" once all of it has been written into the AAudio stream. There is no audio
// callback: data moves forward whenever the source is queried, queued or played, which a streaming caller does every frame.
// Not thread safe: serialise calls (the emulator holds ctx.am).

module CMem = import "standard/1/c/mem.os";

extern "C" fn AAudio_createStreamBuilder(builder: void**) => int;
extern "C" fn AAudioStreamBuilder_setFormat(b: void*, format: int) => void;
extern "C" fn AAudioStreamBuilder_setChannelCount(b: void*, n: int) => void;
extern "C" fn AAudioStreamBuilder_setSampleRate(b: void*, rate: int) => void;
extern "C" fn AAudioStreamBuilder_openStream(b: void*, stream: void**) => int;
extern "C" fn AAudioStreamBuilder_delete(b: void*) => int;
extern "C" fn AAudioStream_setBufferSizeInFrames(s: void*, frames: int) => int;
extern "C" fn AAudioStream_requestStart(s: void*) => int;
extern "C" fn AAudioStream_requestStop(s: void*) => int;
extern "C" fn AAudioStream_close(s: void*) => int;
extern "C" fn AAudioStream_write(s: void*, buf: void*, frames: int, timeoutNanos: i64) => int;
extern "C" fn AAudioStream_getFramesRead(s: void*) => i64;
extern "C" fn AAudioStream_getFramesWritten(s: void*) => i64;

let stream: void* = nullptr;
let rate: int = 0;
let chans: int = 0;
let state: int = 0x1011;          // AL_INITIAL (0x1012 playing, 0x1014 stopped)
let store: u8[98304];             // 12 buffers x 8192 bytes
let bytesIn: int[12];             // bytes held by each buffer
let ring: u32[12];                // queued buffer ids, oldest first
let head: int = 0;
let count: int = 0;               // buffers queued (processed ones included)
let done: int = 0;                // of those, fully written to the stream
let offset: int = 0;              // frames already written from the buffer being sent
let dummy: u8[8];

function closeStream() => void {
    if (stream != nullptr) {
        AAudioStream_requestStop(stream);
        AAudioStream_close(stream);
        stream = nullptr;
    }
}

function openStream() => void {
    let b: void* = nullptr;
    if (AAudio_createStreamBuilder(&b) != 0) return;
    AAudioStreamBuilder_setFormat(b, 1);                 // PCM 16-bit
    AAudioStreamBuilder_setChannelCount(b, chans);
    AAudioStreamBuilder_setSampleRate(b, rate);
    if (AAudioStreamBuilder_openStream(b, &stream) != 0) stream = nullptr;
    AAudioStreamBuilder_delete(b);
    if (stream != nullptr) {
        AAudioStream_setBufferSizeInFrames(stream, 3072);   // about 70 ms: small keeps the delay short
        AAudioStream_requestStart(stream);
    }
}

// Writes as much queued audio as the stream will take without blocking.
function pump() => void {
    if (state != 0x1012 || stream == nullptr) return;
    let go: bool = true;
    while (go && done < count) {
        let id: int = ring[(head + done) % 12] as int;
        let fsize: int = chans * 2;
        let total: int = bytesIn[id - 1] / fsize;
        let at: int = (id - 1) * 8192 + offset * fsize;
        let n: int = AAudioStream_write(stream, &store[at] as void*, total - offset, 0 as i64);
        if (n < 0) {                                     // device changed (headphones): open a new stream
            closeStream();
            openStream();
            go = false;
        } else {
            offset = offset + n;
            if (offset >= total) { done = done + 1; offset = 0; } else { go = false; }
        }
    }
}

function clearQueue() => void { head = 0; count = 0; done = 0; offset = 0; }

function alcOpenDevice(name: char*) => void* { return &dummy[0] as void*; }
function alcCreateContext(dev: void*, attrs: int*) => void* { return &dummy[1] as void*; }
function alcMakeContextCurrent(ctx: void*) => int { return 1; }
function alcDestroyContext(ctx: void*) => void { }
function alcCloseDevice(dev: void*) => int { closeStream(); return 1; }
function alGetError() => int { return 0; }

function alGenBuffers(n: int, bufs: u32*) => void {
    for (let i: int = 0; i < n && i < 12; i = i + 1) { bufs[i] = (i + 1) as u32; }
}
function alDeleteBuffers(n: int, bufs: u32*) => void { }
function alBufferData(buf: u32, fmt: int, data: void*, size: int, freq: int) => void {
    let id: int = buf as int;
    if (id < 1 || id > 12) return;
    let ch: int = 2;
    if (fmt == 0x1101) ch = 1;                           // AL_FORMAT_MONO16
    if (ch != chans || freq != rate) { closeStream(); chans = ch; rate = freq; }
    if (stream == nullptr) openStream();
    let n: int = size;
    if (n > 8192) n = 8192;
    CMem.memcpy(&store[(id - 1) * 8192] as void*, data, n as u64);
    bytesIn[id - 1] = n;
}

function alGenSources(n: int, srcs: u32*) => void { *srcs = 1 as u32; state = 0x1011; clearQueue(); }
function alDeleteSources(n: int, srcs: u32*) => void { clearQueue(); }
function alSourcei(src: u32, param: int, v: int) => void {
    if (param == 0x1009 && v == 0) clearQueue();         // AL_BUFFER 0: drop the queue
}
function alSourcef(src: u32, param: int, v: float) => void { }
function alGetSourcei(src: u32, param: int, v: int*) => void {
    pump();
    if (param == 0x1016) {                               // AL_BUFFERS_PROCESSED
        *v = done;
    } else if (param == 0x1010) {                        // AL_SOURCE_STATE: stopped once everything has been heard
        if (state == 0x1012 && done == count) {
            if (stream == nullptr) { state = 0x1014; }
            else if (AAudioStream_getFramesRead(stream) >= AAudioStream_getFramesWritten(stream)) { state = 0x1014; }
        }
        *v = state;
    }
}
function alSourcePlay(src: u32) => void { state = 0x1012; pump(); }
function alSourceStop(src: u32) => void { state = 0x1014; done = count; offset = 0; }
function alSourcePause(src: u32) => void { state = 0x1013; }
function alSourceQueueBuffers(src: u32, n: int, bufs: u32*) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        if (count < 12) { ring[(head + count) % 12] = bufs[i]; count = count + 1; }
    }
    pump();
}
function alSourceUnqueueBuffers(src: u32, n: int, bufs: u32*) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        if (done > 0) {
            bufs[i] = ring[head];
            head = (head + 1) % 12;
            count = count - 1;
            done = done - 1;
        }
    }
}
function alListenerf(param: int, v: float) => void { }
