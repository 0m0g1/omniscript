// standard/1/c/console.os  (Android variant)
// stdout is invisible on Android: use logWrite() to reach adb logcat.

extern "C" fn fdopen(fd: int, mode: char*) => void*;

let _stdin: void* = nullptr;
let _stdout: void* = nullptr;
let _stderr: void* = nullptr;

function stdin()  => void* { if (_stdin  == nullptr) { _stdin  = fdopen(0, "r"); } return _stdin; }
function stdout() => void* { if (_stdout == nullptr) { _stdout = fdopen(1, "w"); } return _stdout; }
function stderr() => void* { if (_stderr == nullptr) { _stderr = fdopen(2, "w"); } return _stderr; }

extern "liblog.so" fn __android_log_write(prio: int, tag: char*, text: char*) => int;

const ANDROID_LOG_INFO: int = 4;
const ANDROID_LOG_WARN: int = 5;
const ANDROID_LOG_ERROR: int = 6;

let logOnFlag: bool = true;
function logEnable(on: bool) => void { logOnFlag = on; }

function logWrite(prio: int, tag: char*, text: char*) => int {
    if (!logOnFlag) return 0;
    return __android_log_write(prio, tag, text);
}

extern "C" fn printf(fmt: char*, ...) => int;
extern "C" fn fprintf(f: void*, fmt: char*, ...) => int;
extern "C" fn snprintf(buf: char*, size: u64, fmt: char*, ...) => int;
extern "C" fn puts(s: char*) => int;
extern "C" fn putchar(c: int) => int;
extern "C" fn fputs(s: char*, f: void*) => int;
extern "C" fn fputc(c: int, f: void*) => int;
extern "C" fn fgetc(f: void*) => int;
extern "C" fn fgets(buf: char*, size: int, f: void*) => char*;
extern "C" fn fflush(f: void*) => int;
