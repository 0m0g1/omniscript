// standard/1/c/console.os  (Linux / macOS variant)
// fdopen on fds 0/1/2 avoids platform-specific stdout symbols
// (glibc: stdout, macOS: __stdoutp). Handles are cached.

extern "C" fn fdopen(fd: int, mode: char*) => void*;

let _stdin: void* = nullptr;
let _stdout: void* = nullptr;
let _stderr: void* = nullptr;

function stdin()  => void* { if (_stdin  == nullptr) { _stdin  = fdopen(0, "r"); } return _stdin; }
function stdout() => void* { if (_stdout == nullptr) { _stdout = fdopen(1, "w"); } return _stdout; }
function stderr() => void* { if (_stderr == nullptr) { _stderr = fdopen(2, "w"); } return _stderr; }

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
