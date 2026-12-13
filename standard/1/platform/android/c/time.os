// standard/1/platform/android/c/time.os
// Android overlay (bionic, 64-bit ABIs: arm64-v8a, x86_64) of standard/1/c/time.os: same names, implemented with POSIX.

extern "C" fn time(t: i64*) => i64;
extern "C" fn usleep(us: uint) => int;
extern "C" fn clock_gettime(clock: int, ts: i64*) => int;   // ts: {seconds, nanoseconds}

function _time64(t: i64*) => i64 { return time(t); }
function Sleep(ms: uint) => void { usleep(ms * 1000); }
function QueryPerformanceCounter(out: i64*) => int {
    let ts: i64[2];
    clock_gettime(1, &ts[0]);                               // CLOCK_MONOTONIC
    *out = ts[0] * 1000000000 + ts[1];
    return 1;
}
function QueryPerformanceFrequency(out: i64*) => int { *out = 1000000000 as i64; return 1; }
function GetTickCount64() => u64 {
    let ts: i64[2];
    clock_gettime(1, &ts[0]);
    return (ts[0] * 1000 + ts[1] / 1000000) as u64;
}
function GetSystemTimePreciseAsFileTime(out: u64*) => void {
    let ts: i64[2];
    clock_gettime(0, &ts[0]);                               // CLOCK_REALTIME
    *out = ((ts[0] + 11644473600) * 10000000 + ts[1] / 100) as u64;
}
