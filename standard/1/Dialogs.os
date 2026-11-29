// standard/1/Dialogs.os -- native Windows "open file", "save file" and "choose folder" dialogs. UNTESTED (see GUESS lines).
//   openFile("Open ROM", "Chip-8 ROMs", "*.ch8;*.rom")  -> full path, or "" if the user cancelled
//   saveFile("Save as", "Text", "*.txt")                -> full path, or ""
//   pickFolder("Choose a folder")                       -> folder path, or ""
// The dialogs are modal: the call returns when the user closes them (your frame loop pauses meanwhile).
module CMem = import "standard/1/c/mem.os";

// GUESS: a bare system DLL name loads through the normal Windows search path (your sqlite wrapper uses a relative path).
extern "comdlg32.dll" {
    fn GetOpenFileNameA(ofn: void*) => int;
    fn GetSaveFileNameA(ofn: void*) => int;
}
extern "shell32.dll" {
    fn SHBrowseForFolderA(bi: void*) => void*;
    fn SHGetPathFromIDListA(pidl: void*, path: char*) => int;
}
extern "ole32.dll" {
    fn CoTaskMemFree(p: void*) => void;
}

let OFN_OVERWRITEPROMPT: u32 = 0x2;
let OFN_NOCHANGEDIR: u32 = 0x8;
let OFN_PATHMUSTEXIST: u32 = 0x800;
let OFN_FILEMUSTEXIST: u32 = 0x1000;
let BIF_RETURNONLYFSDIRS: u32 = 0x1;
let PATH_CAP: int = 1024;

function put32(buf: u8*, off: int, v: u32) => void { let q: u32* = &buf[off] as u32*; q[0] = v; }    // GUESS: &buf[i] as T* and q[0] = v
function put64(buf: u8*, off: int, v: u64) => void { let q: u64* = &buf[off] as u64*; q[0] = v; }

function len(s: char*) => int { let n: int = 0; while ((s[n] as int) != 0) n++; return n; }

// "desc\0pattern\0All files\0*.*\0\0" built byte by byte (a string literal cannot hold NULs)
function buildFilter(desc: char*, pattern: char*) => char* {
    let cap: int = len(desc) + len(pattern) + 32;
    let f: u8* = CMem.malloc(cap as u64) as u8*;
    CMem.memset(f as void*, 0, cap as u64);
    let p: int = 0;
    let i: int = 0;
    while (i < len(desc)) { f[p] = desc[i] as u8; p++; i++; }
    p++;
    i = 0;
    while (i < len(pattern)) { f[p] = pattern[i] as u8; p++; i++; }
    p++;
    let all: char* = "All files";
    i = 0;
    while (i < len(all)) { f[p] = all[i] as u8; p++; i++; }
    p++;
    let star: char* = "*.*";
    i = 0;
    while (i < len(star)) { f[p] = star[i] as u8; p++; i++; }
    return f as char*;                                       // the rest of the buffer is already zero (double NUL end)
}

// OPENFILENAMEA on 64-bit Windows is 152 bytes: lStructSize@0 lpstrFilter@24 nFilterIndex@44 lpstrFile@48 nMaxFile@56
// lpstrTitle@88 Flags@96   (hwndOwner@8 stays null: the dialog has no parent window)
function fileDialog(title: char*, desc: char*, pattern: char*, save: bool) => char* {
    let ofn: u8* = CMem.malloc(152) as u8*;
    CMem.memset(ofn as void*, 0, 152);
    let path: u8* = CMem.malloc(PATH_CAP as u64) as u8*;
    CMem.memset(path as void*, 0, PATH_CAP as u64);
    let filt: char* = buildFilter(desc, pattern);
    put32(ofn, 0, 152);
    put64(ofn, 24, filt as u64);
    put32(ofn, 44, 1);
    put64(ofn, 48, path as u64);
    put32(ofn, 56, PATH_CAP as u32);
    put64(ofn, 88, title as u64);
    let flags: u32 = OFN_NOCHANGEDIR | OFN_PATHMUSTEXIST;
    if (save) flags = flags | OFN_OVERWRITEPROMPT; else flags = flags | OFN_FILEMUSTEXIST;
    put32(ofn, 96, flags);
    let ok: int = 0;
    if (save) ok = GetSaveFileNameA(ofn as void*); else ok = GetOpenFileNameA(ofn as void*);
    let res: char* = "";
    if (ok != 0) res = path as char*;                        // GUESS: the buffer is kept alive (small leak per call, fine for a picker)
    CMem.free(ofn as void*);
    CMem.free(filt as void*);
    return res;
}

function openFile(title: char*, desc: char*, pattern: char*) => char* { return fileDialog(title, desc, pattern, false); }
function saveFile(title: char*, desc: char*, pattern: char*) => char* { return fileDialog(title, desc, pattern, true); }

// BROWSEINFOA (64 bytes): hwndOwner@0 pidlRoot@8 pszDisplayName@16 lpszTitle@24 ulFlags@32
function pickFolder(title: char*) => char* {
    let bi: u8* = CMem.malloc(64) as u8*;
    CMem.memset(bi as void*, 0, 64);
    let name: u8* = CMem.malloc(PATH_CAP as u64) as u8*;
    CMem.memset(name as void*, 0, PATH_CAP as u64);
    put64(bi, 16, name as u64);
    put64(bi, 24, title as u64);
    put32(bi, 32, BIF_RETURNONLYFSDIRS);
    let pidl: void* = SHBrowseForFolderA(bi as void*);
    let res: char* = "";
    if (pidl != nullptr) {
        let path: u8* = CMem.malloc(PATH_CAP as u64) as u8*;
        CMem.memset(path as void*, 0, PATH_CAP as u64);
        if (SHGetPathFromIDListA(pidl, path as char*) != 0) res = path as char*;
        CoTaskMemFree(pidl);
    }
    CMem.free(bi as void*);
    CMem.free(name as void*);
    return res;
}
