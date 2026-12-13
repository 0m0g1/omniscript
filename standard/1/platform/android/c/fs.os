// standard/1/platform/android/c/fs.os
// Android overlay of standard/1/c/fs.os: the same Win32 names and struct layouts, implemented with POSIX (bionic).
// Fs.os reads WIN32_FIND_DATAA (attributes @0, cFileName @44) and WIN32_FILE_ATTRIBUTE_DATA (attributes @0,
// last write FILETIME @20, size high @28, size low @32) by byte offset, so this file writes those layouts.
// ARM64 ONLY: the struct stat offsets below (mode @16, size @48, mtime @88) are the aarch64 bionic layout. x86_64 differs.
// GAP (see GAPS.md): the proper fix is an Fs.os written against a small platform-neutral layer, not Win32 structs.

module CMem = import "standard/1/c/mem.os";
module CStr = import "standard/1/c/string.os";

extern "C" fn stat(path: char*, buf: u8*) => int;
extern "C" fn mkdir(path: char*, mode: uint) => int;
extern "C" fn rmdir(path: char*) => int;
extern "C" fn unlink(path: char*) => int;
extern "C" fn rename(src: char*, dst: char*) => int;
extern "C" fn opendir(path: char*) => void*;
extern "C" fn readdir(d: void*) => u8*;
extern "C" fn closedir(d: void*) => int;
extern "C" fn fopen(path: char*, mode: char*) => void*;
extern "C" fn fread(p: void*, size: u64, n: u64, f: void*) => u64;
extern "C" fn fwrite(p: void*, size: u64, n: u64, f: void*) => u64;
extern "C" fn fclose(f: void*) => int;
extern "C" fn mkstemp(templ: char*) => int;
extern "C" fn close(fd: int) => int;
extern "C" fn getenv(name: char*) => char*;

const INVALID_FILE_ATTRIBUTES: uint = 0xFFFFFFFF;
const FILE_ATTRIBUTE_DIRECTORY: uint = 0x10;
const FILE_ATTRIBUTE_REPARSE_POINT: uint = 0x400;

function badHandle() => void* {
    let b: u64 = 0xFFFFFFFFFFFFFFFF;
    return b as void*;
}

function GetFileAttributesA(path: char*) => uint {
    let st: [256]u8;
    if (stat(path, &st as u8*) != 0) return INVALID_FILE_ATTRIBUTES;
    let mode: u32 = 0;
    CMem.memcpy(&mode as void*, &st[16] as void*, 4);
    if ((mode & 0xF000) == 0x4000) return 0x10;           // S_IFDIR
    return 0x80;                                          // FILE_ATTRIBUTE_NORMAL
}

function GetFileAttributesExA(path: char*, level: int, data: void*) => int {
    let st: [256]u8;
    if (stat(path, &st as u8*) != 0) return 0;
    let mode: u32 = 0;
    let size: i64 = 0;
    let mtime: i64 = 0;
    CMem.memcpy(&mode as void*, &st[16] as void*, 4);
    CMem.memcpy(&size as void*, &st[48] as void*, 8);
    CMem.memcpy(&mtime as void*, &st[88] as void*, 8);
    let attrs: u32 = 0x80;
    if ((mode & 0xF000) == 0x4000) attrs = 0x10;
    let ft: u64 = ((mtime + 11644473600) * 10000000) as u64;     // seconds since 1970 -> FILETIME (100 ns since 1601)
    let hi: u32 = (size / 4294967296) as u32;
    let lo: u32 = (size % 4294967296) as u32;
    let d: u8* = data as u8*;
    CMem.memcpy(&d[0] as void*, &attrs as void*, 4);
    CMem.memcpy(&d[20] as void*, &ft as void*, 8);
    CMem.memcpy(&d[28] as void*, &hi as void*, 4);
    CMem.memcpy(&d[32] as void*, &lo as void*, 4);
    return 1;
}

// Writes the next directory entry into a WIN32_FIND_DATAA. False at the end of the directory.
function fillFind(d: void*, data: void*) => bool {
    let e: u8* = readdir(d);
    if (e == nullptr) return false;
    let t: int = e[18] as int;                            // dirent64.d_type
    let attrs: u32 = 0x80;
    if (t == 4) attrs = 0x10;                             // DT_DIR
    if (t == 10) attrs = 0x400;                           // DT_LNK -> reparse point (Fs.os never follows these)
    let out: u8* = data as u8*;
    CMem.memcpy(&out[0] as void*, &attrs as void*, 4);
    let n: u64 = CStr.strlen((&e[19]) as char*);          // dirent64.d_name
    if (n > 259) n = 259;
    CMem.memcpy(&out[44] as void*, &e[19] as void*, n);
    out[44 + n] = 0 as u8;
    return true;
}

// Fs.scan passes "<dir>/*". Only that form is supported: the pattern is the directory plus "/*".
function FindFirstFileA(pattern: char*, data: void*) => void* {
    let dir: [1024]char;
    let n: u64 = CStr.strlen(pattern);
    if (n > 1020) return badHandle();
    if (n <= 2) {
        if (n == 1) { dir[0] = 46 as char; } else { dir[0] = 47 as char; }   // "*" -> ".",  "/*" -> "/"
        dir[1] = 0 as char;
    } else {
        CMem.memcpy(&dir as void*, pattern as void*, n - 2);
        dir[n - 2] = 0 as char;
    }
    let d: void* = opendir(&dir as char*);
    if (d == nullptr) return badHandle();
    if (!fillFind(d, data)) {
        closedir(d);
        return badHandle();
    }
    return d;
}
function FindNextFileA(h: void*, data: void*) => int {
    if (fillFind(h, data)) return 1;
    return 0;
}
function FindClose(h: void*) => int { closedir(h); return 1; }

function CopyFileA(src: char*, dst: char*, failIfExists: int) => int {
    if (failIfExists != 0 && GetFileAttributesA(dst) != INVALID_FILE_ATTRIBUTES) return 0;
    let a: void* = fopen(src, "rb");
    if (a == nullptr) return 0;
    let b: void* = fopen(dst, "wb");
    if (b == nullptr) { fclose(a); return 0; }
    let buf: [8192]u8;
    let ok: int = 1;
    let go: bool = true;
    while (go) {                                          // no return inside the loop (compiler quirk noted in Fs.os)
        let n: u64 = fread(&buf as void*, 1 as u64, 8192 as u64, a);
        if (n == 0) {
            go = false;
        } else if (fwrite(&buf as void*, 1 as u64, n, b) != n) {
            ok = 0;
            go = false;
        }
    }
    fclose(a);
    fclose(b);
    return ok;
}

function MoveFileExA(src: char*, dst: char*, flags: uint) => int {
    if (rename(src, dst) == 0) return 1;                  // POSIX rename already replaces an existing target
    return 0;
}
function DeleteFileA(path: char*) => int { if (unlink(path) == 0) return 1; return 0; }
function CreateDirectoryA(path: char*, security: void*) => int { if (mkdir(path, 493) == 0) return 1; return 0; }   // 0755
function RemoveDirectoryA(path: char*) => int { if (rmdir(path) == 0) return 1; return 0; }

// Appends src to dst at position at; returns the new length.
function appendC(dst: char*, at: u64, src: char*) => u64 {
    let n: u64 = CStr.strlen(src);
    CMem.memcpy((&dst[at]) as void*, src as void*, n);
    dst[at + n] = 0 as char;
    return at + n;
}

// $TMPDIR if set, otherwise the current directory (App.os moves it into the app's private files folder). Ends with '/'.
function GetTempPathA(size: uint, buf: char*) => uint {
    let t: char* = getenv("TMPDIR");
    if (t == nullptr) t = ".";
    if (CStr.strlen(t) + 2 > (size as u64)) return 0;
    let n: u64 = appendC(buf, 0 as u64, t);
    n = appendC(buf, n, "/");
    return n as uint;
}

// Creates "<dir><prefix>XXXXXX" as an empty file and leaves its path in out. Non-zero on success.
function GetTempFileNameA(dir: char*, prefix: char*, unique: uint, out: char*) => uint {
    let n: u64 = appendC(out, 0 as u64, dir);
    n = appendC(out, n, prefix);
    n = appendC(out, n, "XXXXXX");
    let fd: int = mkstemp(out);
    if (fd < 0) return 0;
    close(fd);
    return 1;
}
