// standard/1/platform/android/c/os.os
// Android overlay of standard/1/c/os.os: same names, implemented with POSIX (bionic).

extern "C" fn getenv(name: char*) => char*;
extern "C" fn setenv(name: char*, value: char*, overwrite: int) => int;
extern "C" fn exit(code: int) => void;
extern "C" fn abort() => void;
extern "C" fn system(cmd: char*) => int;
extern "C" fn getcwd(buf: char*, size: u64) => char*;
extern "C" fn chdir(path: char*) => int;
extern "C" fn mkdir(path: char*, mode: uint) => int;
extern "C" fn rmdir(path: char*) => int;
extern "C" fn stat(path: char*, buf: u8*) => int;
extern "C" fn sysconf(name: int) => i64;

function _putenv_s(name: char*, value: char*) => int { return setenv(name, value, 1); }
function _getcwd(buf: char*, size: int) => char* { return getcwd(buf, size as u64); }
function _chdir(path: char*) => int { return chdir(path); }
function _mkdir(path: char*) => int { return mkdir(path, 493); }              // 0755
function _rmdir(path: char*) => int { return rmdir(path); }
// Existence check only (mode is ignored): the compiler cannot resolve access() yet.
function _access(path: char*, mode: int) => int {
    let info: [256]u8;                                   // larger than struct stat
    return stat(path, &info as u8*);
}
function GetActiveProcessorCount(group: uint) => uint { return sysconf(97) as uint; }   // bionic _SC_NPROCESSORS_ONLN (glibc uses 84)
