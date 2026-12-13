// standard/1/platform/android/c/openal.os  (Android overlay of standard/1/c/openal.os)
// OpenAL Soft is not built for Android yet: alcOpenDevice returns nullptr, so audio_al.os's open() returns false
// and the emulator runs silent. Same names and signatures as the Windows file, so nothing else changes.
// Replace these bodies with real bindings once OpenAL Soft is compiled with the NDK and linked into the .so.

function alcOpenDevice(name: char*) => void* { return nullptr; }
function alcCloseDevice(dev: void*) => int { return 0; }
function alcCreateContext(dev: void*, attrs: int*) => void* { return nullptr; }
function alcMakeContextCurrent(ctx: void*) => int { return 0; }
function alcDestroyContext(ctx: void*) => void { }
function alGetError() => int { return 0; }
function alGenBuffers(n: int, bufs: u32*) => void { }
function alDeleteBuffers(n: int, bufs: u32*) => void { }
function alBufferData(buf: u32, fmt: int, data: void*, size: int, freq: int) => void { }
function alGenSources(n: int, srcs: u32*) => void { }
function alDeleteSources(n: int, srcs: u32*) => void { }
function alSourcei(src: u32, param: int, v: int) => void { }
function alSourcef(src: u32, param: int, v: float) => void { }
function alGetSourcei(src: u32, param: int, v: int*) => void { }
function alSourcePlay(src: u32) => void { }
function alSourceStop(src: u32) => void { }
function alSourcePause(src: u32) => void { }
function alSourceQueueBuffers(src: u32, n: int, bufs: u32*) => void { }
function alSourceUnqueueBuffers(src: u32, n: int, bufs: u32*) => void { }
function alListenerf(param: int, v: float) => void { }
