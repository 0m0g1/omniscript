// examples/systems/mini_os/uefi.os
// uefi.os - firmware wrappers. Everything goes through raw function pointers read from firmware tables.
// Slot numbers = byte offset / 8 in EFI_BOOT_SERVICES (UEFI spec). bs[40] LocateProtocol is proven by m3_input.os;
// the others come from the spec and are UNPROVEN until the first run: check the serial lines "uefi: ...".
//   SystemTable: +48 ConIn, +96 BootServices          ConIn: +8 ReadKeyStroke
//   BS slots: 5 AllocatePages, 7 GetMemoryMap, 29 ExitBootServices, 31 Stall, 40 LocateProtocol
//   GOP: +24 Mode -> Mode: +8 Info, +24 FrameBufferBase;  Info: +4 HRes, +8 VRes, +12 PixelFormat, +32 PixelsPerScanLine
//   Absolute pointer: +8 GetState, +16 Mode (+24 AbsoluteMaxX, +32 AbsoluteMaxY); state = u64 X, Y, Z, u32 buttons
//   Simple pointer:   +8 GetState; state = i32 dX, dY, dZ, u8 left, u8 right
// Files (M6, done): see the FILES section. HOW TO EXPAND: GetTime via RuntimeServices (ST + 88), file write (+40 Write, mode 3).

let U_ST: u64 = 0;
let U_BS: u64 = 0;
let U_CONIN: u64 = 0;
let U_ABS: u64 = 0;
let U_REL: u64 = 0;
let GOP_FB: u64 = 0;
let GOP_W: int = 0;
let GOP_H: int = 0;
let GOP_PITCH: int = 0;
let ABS_MAXX: u64 = 0;
let ABS_MAXY: u64 = 0;
let KEY_UNI: int = 0;
let KEY_SCAN: int = 0;
let U_ABS_ST: int = 0;      // low byte of the last EFI_STATUS from the absolute GetState (0 ok, 6 not ready, 7 device error)
let U_REL_ST: int = 0;      // same for the relative pointer

let U_TMP: u64[4];
let U_KEY: u32[2];
let U_AST: u64[4];
let U_RST: u32[4];
let G_GOP: u32[4];
let G_ABS: u32[4];
let G_REL: u32[4];
let G_SFS: u32[4];
let G_LIMG: u32[4];
let U_IMAGE: u64 = 0;       // set by main.os (efi_main image handle)

// FILES (M6) state, used by uefiInit and the FILES section below
let FILE_NAME: u8[2048];    // 32 entries x 64 bytes, zero terminated
let FILE_DISP: u8[2048];
let FILE_SIZE: int[32];
let FILE_DIR: int[32];
let FILE_COUNT: int = 0;
let U_PATH: u8[128];
let U_PATH_LEN: int = 1;
let U_PATH_DISP: u8[128];
let U_N16: u8[512];         // UTF-16 path for Open
let N16_LEN: int = 0;
let U_DIRBUF: u8[1024];
let U_ROOT: u64 = 0;
let U_SFS_L: u64[1];
let U_FBUF: u64 = 0;        // last loaded file (AllocatePages memory)
let U_FLEN: int = 0;
let U_EDIT_N16: u8[512];    // UTF-16 path of the file staged for / saved by the editor (M7)
let U_EDIT_NAME: u8[128];   // same path, uppercase ASCII for display
let U_EDIT_HAS: int = 0;    // 1 = U_EDIT_N16 holds a path
let U_EDIT_REQ: int = 0;    // 1 = U_FBUF/U_FLEN should be loaded into the editor
let U_FS_ERR: int = 0;      // 0 ok, 1 no fs, 2 open failed, 3 read failed, 4 alloc failed, 5 write failed


function peek64(a: u64) => u64 {
    let p: u64* = a as u64*;
    return p[0];
}

function peek32(a: u64) => u32 {
    let p: u32* = a as u32*;
    return p[0];
}

function addrU64(p: u64*) => u64 {
    return p as u64;
}

function addrU32(p: u32*) => u64 {
    return p as u64;
}

function call1(fp: u64, a: u64) => u64 {
    let f: fn(u64) => u64 = fp as fn(u64) => u64;
    return f(a);
}

function call2(fp: u64, a: u64, b: u64) => u64 {
    let f: fn(u64, u64) => u64 = fp as fn(u64, u64) => u64;
    return f(a, b);
}

function call3(fp: u64, a: u64, b: u64, c: u64) => u64 {
    let f: fn(u64, u64, u64) => u64 = fp as fn(u64, u64, u64) => u64;
    return f(a, b, c);
}

function call4(fp: u64, a: u64, b: u64, c: u64, d: u64) => u64 {
    let f: fn(u64, u64, u64, u64) => u64 = fp as fn(u64, u64, u64, u64) => u64;
    return f(a, b, c, d);
}

function g32(hi: int, lo: int) => u32 {
    return ((hi as u32) << 16) | (lo as u32);
}

function bsSlot(i: int) => u64 {
    return peek64(U_BS + (i as u64) * 8);
}

function uefiInit(st: u64) => void {
    U_ST = st;
    U_BS = peek64(st + 96);
    U_CONIN = peek64(st + 48);
    // GUID layout: u32 data1, u16 data2 | u16 data3 << 16, then 8 data4 bytes as two little-endian u32
    G_GOP[0] = g32(0x9042, 0xa9de);   // 9042a9de-23dc-4a38-96fb-7aded080516a
    G_GOP[1] = g32(0x4a38, 0x23dc);
    G_GOP[2] = g32(0xde7a, 0xfb96);
    G_GOP[3] = g32(0x6a51, 0x80d0);
    G_REL[0] = g32(0x3187, 0x8c87);   // 31878c87-0b75-11d5-9a4f-0090273fc14d
    G_REL[1] = g32(0x11d5, 0x0b75);
    G_REL[2] = g32(0x9000, 0x4f9a);
    G_REL[3] = g32(0x4dc1, 0x3f27);
    G_ABS[0] = g32(0x8D59, 0xD32B);   // 8D59D32B-C655-4AE9-9B15-F25904992A43
    G_ABS[1] = g32(0x4AE9, 0xC655);
    G_ABS[2] = g32(0x59F2, 0x159B);
    G_ABS[3] = g32(0x432A, 0x9904);
    G_SFS[0] = g32(0x964e, 0x5b22);   // 964e5b22-6459-11d2-8e39-00a0c969723b SimpleFileSystem
    G_SFS[1] = g32(0x11d2, 0x6459);
    G_SFS[2] = g32(0xa000, 0x398e);
    G_SFS[3] = g32(0x3b72, 0x69c9);
    G_LIMG[0] = g32(0x5b1b, 0x31a1);  // 5b1b31a1-9562-11d2-8e3f-00a0c969723b LoadedImage
    G_LIMG[1] = g32(0x11d2, 0x9562);
    G_LIMG[2] = g32(0xa000, 0x3f8e);
    G_LIMG[3] = g32(0x3b72, 0x69c9);
    U_PATH[0] = 92 as u8;             // "\"
    U_PATH_LEN = 1;
}

// Returns the address of `pages` 4 KB pages, or 0 on failure. (AllocateAnyPages, EfiLoaderData)
function uefiAllocPages(pages: int) => u64 {
    U_TMP[0] = 0;
    let r: u64 = call4(bsSlot(5), 0, 2, pages as u64, addrU64(U_TMP));
    if (r != 0) {
        return 0;
    }
    return U_TMP[0];
}

function uefiStall(us: int) => void {
    call1(bsSlot(31), us as u64);
}

// LocateProtocol(guid, registration = 0, &interface); returns the interface address or 0.
function uefiLocate(guid: u64) => u64 {
    U_TMP[0] = 0;
    let r: u64 = call3(bsSlot(40), guid, 0, addrU64(U_TMP));
    if (r != 0) {
        return 0;
    }
    return U_TMP[0];
}

// ReadKeyStroke: 1 = key read (KEY_UNI / KEY_SCAN set), 0 = none.
function uefiReadKey() => int {
    if (U_CONIN == 0) {
        return 0;
    }
    U_KEY[0] = 0;
    let r: u64 = call2(peek64(U_CONIN + 8), U_CONIN, addrU32(U_KEY));
    if (r != 0) {
        return 0;
    }
    KEY_SCAN = (U_KEY[0] & 0xFFFF) as int;
    KEY_UNI = (U_KEY[0] >> 16) as int;
    return 1;
}

// Fills GOP_* globals. 1 = ok.
function uefiGop() => int {
    let gop: u64 = uefiLocate(addrU32(G_GOP));
    if (gop == 0) {
        return 0;
    }
    let mode: u64 = peek64(gop + 24);
    let info: u64 = peek64(mode + 8);
    GOP_W = peek32(info + 4) as int;
    GOP_H = peek32(info + 8) as int;
    GOP_PITCH = peek32(info + 32) as int;
    GOP_FB = peek64(mode + 24);
    if (GOP_W <= 0 || GOP_H <= 0 || GOP_FB == 0) {
        return 0;
    }
    return 1;
}

function call5(fp: u64, a: u64, b: u64, c: u64, d: u64, e: u64) => u64 {
    let f: fn(u64, u64, u64, u64, u64) => u64 = fp as fn(u64, u64, u64, u64, u64) => u64;
    return f(a, b, c, d, e);
}

let U_ABS_L: u64[8];        // every EFI_ABSOLUTE_POINTER_PROTOCOL instance found (console splitter + raw USB devices)
let U_REL_L: u64[8];        // every EFI_SIMPLE_POINTER_PROTOCOL instance found
let U_ABS_C: int = 0;
let U_REL_C: int = 0;

// Equivalent of EfiBootManagerConnectAll: LocateHandleBuffer(AllHandles) (slot 39), then
// ConnectController(h, 0, 0, Recursive = TRUE) (slot 33) on each. Needed so the USB / PS2 mouse drivers actually bind.
function uefiConnectAll() => int {
    U_TMP[0] = 0;
    U_TMP[1] = 0;
    let r: u64 = call5(bsSlot(39), 0, 0, 0, addrU64(U_TMP), addrU64(U_TMP) + 8);
    if (r != 0) {
        return 0;
    }
    let n: int = U_TMP[0] as int;
    let buf: u64 = U_TMP[1];
    let i: int = 0;
    while (i < n) {
        let h: u64 = peek64(buf + (i as u64) * 8);
        call4(bsSlot(33), h, 0, 0, 1);
        i = i + 1;
    }
    return n;
}

// Collects the interface of `guid` from EVERY handle that has it (LocateHandleBuffer ByProtocol, slot 39;
// HandleProtocol, slot 19). Returns how many were stored in list[0..max-1].
function uefiCollect(guid: u64, list: u64*, max: int) => int {
    U_TMP[0] = 0;
    U_TMP[1] = 0;
    let r: u64 = call5(bsSlot(39), 2, guid, 0, addrU64(U_TMP), addrU64(U_TMP) + 8);
    if (r != 0) {
        return 0;
    }
    let n: int = U_TMP[0] as int;
    let buf: u64 = U_TMP[1];
    let c: int = 0;
    let i: int = 0;
    while (i < n && c < max) {
        let h: u64 = peek64(buf + (i as u64) * 8);
        U_TMP[2] = 0;
        let r2: u64 = call3(bsSlot(19), h, guid, addrU64(U_TMP) + 16);
        if (r2 == 0 && U_TMP[2] != 0) {
            list[c] = U_TMP[2];
            c = c + 1;
        }
        i = i + 1;
    }
    return c;
}

function uefiInitPointers() => void {
    let nh: int = uefiConnectAll();
    serialWrite(COM1, "uefi: connectAll handles=");
    serialWriteDec(COM1, nh as u64);
    serialWriteln(COM1, "");
    U_ABS_C = uefiCollect(addrU32(G_ABS), U_ABS_L, 8);
    U_REL_C = uefiCollect(addrU32(G_REL), U_REL_L, 8);
    serialWrite(COM1, "uefi: abs instances=");
    serialWriteDec(COM1, U_ABS_C as u64);
    serialWrite(COM1, " rel instances=");
    serialWriteDec(COM1, U_REL_C as u64);
    serialWriteln(COM1, "");
    U_ABS = 0;
    U_REL = 0;
    if (U_ABS_C > 0) { U_ABS = U_ABS_L[0]; }
    if (U_REL_C > 0) { U_REL = U_REL_L[0]; }
    ABS_MAXX = 32767;
    ABS_MAXY = 32767;
    let i: int = 0;
    while (i < U_ABS_C) {
        call2(peek64(U_ABS_L[i]), U_ABS_L[i], 0);     // Reset(this, FALSE)
        i = i + 1;
    }
    i = 0;
    while (i < U_REL_C) {
        call2(peek64(U_REL_L[i]), U_REL_L[i], 0);
        i = i + 1;
    }
}

// USB enumeration finishes AFTER the first ConnectAll (the bus polls its ports from a timer), so the tablet's
// handle only exists a moment later. input.os calls this a few times shortly after boot.
function uefiRescanPointers() => void {
    let nh: int = uefiConnectAll();
    U_ABS_C = uefiCollect(addrU32(G_ABS), U_ABS_L, 8);
    U_REL_C = uefiCollect(addrU32(G_REL), U_REL_L, 8);
    serialWrite(COM1, "uefi: rescan handles=");
    serialWriteDec(COM1, nh as u64);
    serialWrite(COM1, " abs=");
    serialWriteDec(COM1, U_ABS_C as u64);
    serialWrite(COM1, " rel=");
    serialWriteDec(COM1, U_REL_C as u64);
    serialWriteln(COM1, "");
}

// 1 = U_AST filled (X, Y, Z, buttons in U_AST[3] low bits); ABS_MAXX/Y set from the instance that answered.
function uefiAbsPoll() => int {
    let i: int = 0;
    while (i < U_ABS_C) {
        let p: u64 = U_ABS_L[i];
        let r: u64 = call2(peek64(p + 8), p, addrU64(U_AST));
        U_ABS_ST = (r & 0xFF) as int;
        if (r == 0) {
            // EFI_ABSOLUTE_POINTER_PROTOCOL: +0 Reset, +8 GetState, +16 WaitForInput, +24 Mode (MaxX +24, MaxY +32)
            let mode: u64 = peek64(p + 24);
            ABS_MAXX = peek64(mode + 24);
            ABS_MAXY = peek64(mode + 32);
            if (ABS_MAXX == 0 || ABS_MAXX > 0xFFFFFF) { ABS_MAXX = 32767; }
            if (ABS_MAXY == 0 || ABS_MAXY > 0xFFFFFF) { ABS_MAXY = 32767; }
            return 1;
        }
        i = i + 1;
    }
    return 0;
}

// 1 = U_RST filled (dX, dY, dZ as i32 bits in [0..2]; [3] low byte = left button)
function uefiRelPoll() => int {
    let i: int = 0;
    while (i < U_REL_C) {
        let p: u64 = U_REL_L[i];
        let r: u64 = call2(peek64(p + 8), p, addrU32(U_RST));
        U_REL_ST = (r & 0xFF) as int;
        if (r == 0) {
            return 1;
        }
        i = i + 1;
    }
    return 0;
}

// ---------------- FILES (M6): EFI_SIMPLE_FILE_SYSTEM_PROTOCOL ----------------
// SFS: +8 OpenVolume(this, &root).  EFI_FILE_PROTOCOL: +8 Open(this, &new, name16, mode, attr), +16 Close, +32 Read(this, &size, buf)
// Reading a directory returns one EFI_FILE_INFO per Read (size 0 = end): +0 Size, +8 FileSize, +72 Attribute (0x10 = dir), +80 CHAR16 name.
// Current directory = U_PATH (ASCII, "\\" = root). Names are kept as-is for opening; FILE_DISP holds an uppercase copy for the font.
function addrU8(p: u8*) => u64 {
    return p as u64;
}

function n16Add(c: int) => void {
    if (N16_LEN < 255) {
        U_N16[N16_LEN * 2] = (c & 0xFF) as u8;
        U_N16[N16_LEN * 2 + 1] = 0 as u8;
        N16_LEN = N16_LEN + 1;
    }
}

function n16End() => void {
    U_N16[N16_LEN * 2] = 0 as u8;
    U_N16[N16_LEN * 2 + 1] = 0 as u8;
}

function n16Path() => void {
    N16_LEN = 0;
    let i: int = 0;
    while (i < U_PATH_LEN) {
        n16Add(U_PATH[i] as int);
        i = i + 1;
    }
}

// HandleProtocol(handle, guid) -> interface or 0
function uefiHandleProto(h: u64, guid: u64) => u64 {
    U_TMP[2] = 0;
    let r: u64 = call3(bsSlot(19), h, guid, addrU64(U_TMP) + 16);
    if (r != 0) {
        return 0;
    }
    return U_TMP[2];
}

// Root directory of the boot volume (the ESP), opened once.
function uefiFsRoot() => u64 {
    if (U_ROOT != 0) {
        return U_ROOT;
    }
    let fs: u64 = 0;
    if (U_IMAGE != 0) {
        let li: u64 = uefiHandleProto(U_IMAGE, addrU32(G_LIMG));
        if (li != 0) {
            fs = uefiHandleProto(peek64(li + 24), addrU32(G_SFS));     // LoadedImage +24 DeviceHandle
        }
    }
    if (fs == 0) {
        if (uefiCollect(addrU32(G_SFS), U_SFS_L, 1) > 0) { fs = U_SFS_L[0]; }  // fallback: first file system
    }
    if (fs == 0) {
        serialWriteln(COM1, "uefi: no SimpleFileSystem");
        return 0;
    }
    U_TMP[3] = 0;
    let r: u64 = call2(peek64(fs + 8), fs, addrU64(U_TMP) + 24);
    if (r != 0) {
        serialWriteln(COM1, "uefi: OpenVolume failed");
        return 0;
    }
    U_ROOT = U_TMP[3];
    serialWriteln(COM1, "uefi: file system ok");
    return U_ROOT;
}

// Opens U_N16 relative to the root for reading; returns the file handle or 0.
function uefiOpenN16() => u64 {
    let root: u64 = uefiFsRoot();
    if (root == 0) {
        return 0;
    }
    n16End();
    U_TMP[3] = 0;
    let r: u64 = call5(peek64(root + 8), root, addrU64(U_TMP) + 24, addrU8(U_N16), 1, 0);
    if (r != 0) {
        return 0;
    }
    return U_TMP[3];
}

function uefiClose(f: u64) => void {
    if (f != 0 && f != U_ROOT) {
        call1(peek64(f + 16), f);
    }
}

// Lists U_PATH into FILE_* (skips "."). Returns the entry count.
function uefiFileList() => int {
    FILE_COUNT = 0;
    U_FS_ERR = 0;
    let dir: u64 = 0;
    if (U_PATH_LEN <= 1) {
        dir = uefiFsRoot();
        if (dir == 0) { U_FS_ERR = 1; return 0; }
    } else {
        n16Path();
        dir = uefiOpenN16();
        if (dir == 0) { U_FS_ERR = 2; return 0; }
    }
    let p: u8* = U_DIRBUF;
    while (FILE_COUNT < 32) {
        U_TMP[3] = 1024;
        let r: u64 = call3(peek64(dir + 32), dir, addrU64(U_TMP) + 24, addrU8(U_DIRBUF));
        if (r != 0) { U_FS_ERR = 3; break; }
        if (U_TMP[3] == 0) { break; }
        let fsz: u64 = peek64(addrU8(U_DIRBUF) + 8);
        let attr: u64 = peek64(addrU8(U_DIRBUF) + 72);
        let base: int = FILE_COUNT * 64;
        let k: int = 0;
        while (k < 63) {
            let c: int = (p[80 + k * 2] as int) | ((p[81 + k * 2] as int) << 8);
            if (c == 0) { break; }
            if (c > 126) { c = 63; }
            FILE_NAME[base + k] = c as u8;
            let d: int = c;
            if (d >= 97 && d <= 122) { d = d - 32; }
            FILE_DISP[base + k] = d as u8;
            k = k + 1;
        }
        FILE_NAME[base + k] = 0 as u8;
        FILE_DISP[base + k] = 0 as u8;
        let isDot: int = 0;
        if (k == 1 && (FILE_NAME[base] as int) == 46) { isDot = 1; }
        if (isDot == 0) {
            FILE_SIZE[FILE_COUNT] = fsz as int;
            FILE_DIR[FILE_COUNT] = 0;
            if ((attr & 0x10) != 0) { FILE_DIR[FILE_COUNT] = 1; }
            FILE_COUNT = FILE_COUNT + 1;
        }
    }
    uefiClose(dir);
    // uppercase copy of the path for display
    let j: int = 0;
    while (j < U_PATH_LEN) {
        let c2: int = U_PATH[j] as int;
        if (c2 >= 97 && c2 <= 122) { c2 = c2 - 32; }
        U_PATH_DISP[j] = c2 as u8;
        j = j + 1;
    }
    U_PATH_DISP[j] = 0 as u8;
    serialWrite(COM1, "uefi: list entries=");
    serialWriteDec(COM1, FILE_COUNT as u64);
    serialWrite(COM1, " err=");
    serialWriteDec(COM1, U_FS_ERR as u64);
    serialWriteln(COM1, "");
    return FILE_COUNT;
}

// Goes to the parent directory and relists.
function uefiFileUp() => void {
    if (U_PATH_LEN <= 1) { return; }
    let i: int = U_PATH_LEN - 1;
    while (i > 0 && (U_PATH[i] as int) != 92) { i = i - 1; }
    if (i == 0) { i = 1; }
    U_PATH_LEN = i;
    uefiFileList();
}

// Loads FILE entry idx into AllocatePages memory (U_FBUF, U_FLEN). 1 = ok.
function uefiFileLoad(idx: int) => int {
    n16Path();
    if (U_PATH_LEN > 1) { n16Add(92); }
    let base: int = idx * 64;
    let k: int = 0;
    while (k < 63 && (FILE_NAME[base + k] as int) != 0) {
        n16Add(FILE_NAME[base + k] as int);
        k = k + 1;
    }
    let f: u64 = uefiOpenN16();
    if (f == 0) { U_FS_ERR = 2; return 0; }
    let size: int = FILE_SIZE[idx];
    let pages: int = (size + 4095) / 4096;
    if (pages < 1) { pages = 1; }
    let buf: u64 = uefiAllocPages(pages);     // NOTE: never freed (M6 keeps it simple)
    if (buf == 0) { uefiClose(f); U_FS_ERR = 4; return 0; }
    U_TMP[3] = size as u64;
    let r: u64 = call3(peek64(f + 32), f, addrU64(U_TMP) + 24, buf);
    uefiClose(f);
    if (r != 0) { U_FS_ERR = 3; return 0; }
    U_FBUF = buf;
    U_FLEN = U_TMP[3] as int;
    serialWrite(COM1, "uefi: loaded bytes=");
    serialWriteDec(COM1, U_FLEN as u64);
    serialWriteln(COM1, "");
    return 1;
}

// Enter on entry idx: directory -> change into it (".." goes up), file -> load. 1 = dir changed, 2 = file loaded, 0 = error.
function uefiFileEnter(idx: int) => int {
    if (idx < 0 || idx >= FILE_COUNT) { return 0; }
    let base: int = idx * 64;
    if (FILE_DIR[idx] != 0) {
        if ((FILE_NAME[base] as int) == 46 && (FILE_NAME[base + 1] as int) == 46 && (FILE_NAME[base + 2] as int) == 0) {
            uefiFileUp();
            return 1;
        }
        if (U_PATH_LEN > 1 && U_PATH_LEN < 127) {
            U_PATH[U_PATH_LEN] = 92 as u8;
            U_PATH_LEN = U_PATH_LEN + 1;
        }
        let k: int = 0;
        while (k < 63 && (FILE_NAME[base + k] as int) != 0 && U_PATH_LEN < 127) {
            U_PATH[U_PATH_LEN] = FILE_NAME[base + k];
            U_PATH_LEN = U_PATH_LEN + 1;
            k = k + 1;
        }
        uefiFileList();
        return 1;
    }
    if (uefiFileLoad(idx) != 0) { return 2; }
    return 0;
}

// ---------------- EDITOR SUPPORT (M7) ----------------
// After uefiFileLoad, U_N16 still holds the loaded file's path: copy it so the editor can save back to it.
function uefiEditStage() => void {
    let i: int = 0;
    while (i < 255) {
        let c: int = U_N16[i * 2] as int;
        U_EDIT_N16[i * 2] = U_N16[i * 2];
        U_EDIT_N16[i * 2 + 1] = 0 as u8;
        if (c == 0) { break; }
        if (i < 127) {
            if (c >= 97 && c <= 122) { c = c - 32; }
            U_EDIT_NAME[i] = c as u8;
        }
        i = i + 1;
    }
    if (i > 127) { i = 127; }
    U_EDIT_NAME[i] = 0 as u8;
    U_EDIT_HAS = 1;
    U_EDIT_REQ = 1;
}

// Default save path for a new buffer: \NOTE.TXT
function uefiEditDefaultPath() => void {
    N16_LEN = 0;
    n16Add(92); n16Add(78); n16Add(79); n16Add(84); n16Add(69); n16Add(46); n16Add(84); n16Add(88); n16Add(84);
    n16End();
    uefiEditStage();
    U_EDIT_REQ = 0;
}

// Opens U_N16 with an explicit mode (1 read, 3 read|write, | 1<<63 create).
function uefiOpenN16Mode(mode: u64) => u64 {
    let root: u64 = uefiFsRoot();
    if (root == 0) { return 0; }
    n16End();
    U_TMP[3] = 0;
    let r: u64 = call5(peek64(root + 8), root, addrU64(U_TMP) + 24, addrU8(U_N16), mode, 0);
    if (r != 0) { return 0; }
    return U_TMP[3];
}

// Replaces the file at U_EDIT_N16 with part1 (len1 bytes) followed by part2 (len2 bytes). 1 = ok.
// The old file is deleted first so a shorter text leaves no stale tail.
function uefiEditSave(p1: u64, len1: int, p2: u64, len2: int) => int {
    if (U_EDIT_HAS == 0) { uefiEditDefaultPath(); }
    let i: int = 0;
    while (i < 512) {
        U_N16[i] = U_EDIT_N16[i];
        i = i + 1;
    }
    let create: u64 = 1;
    create = (create << 63) | 3;
    let f: u64 = uefiOpenN16Mode(create);
    if (f == 0) { U_FS_ERR = 2; return 0; }
    call1(peek64(f + 24), f);                 // Delete (also closes the handle)
    f = uefiOpenN16Mode(create);
    if (f == 0) { U_FS_ERR = 2; return 0; }
    let ok: int = 1;
    if (len1 > 0) {
        U_TMP[3] = len1 as u64;
        if (call3(peek64(f + 40), f, addrU64(U_TMP) + 24, p1) != 0) { ok = 0; }
    }
    if (ok != 0 && len2 > 0) {
        U_TMP[3] = len2 as u64;
        if (call3(peek64(f + 40), f, addrU64(U_TMP) + 24, p2) != 0) { ok = 0; }
    }
    call1(peek64(f + 16), f);                 // Close (flushes)
    if (ok == 0) { U_FS_ERR = 5; }
    serialWrite(COM1, "uefi: save bytes=");
    serialWriteDec(COM1, (len1 + len2) as u64);
    serialWrite(COM1, " ok=");
    serialWriteDec(COM1, ok as u64);
    serialWriteln(COM1, "");
    return ok;
}

// ---------------- STUBS (called from app files so they are compiled) ----------------
function uefiTimeNow() => int {
    return 0;       // M9: RuntimeServices GetTime
}

function uefiExitBootServices() => int {
    return 0;       // M10: GetMemoryMap (slot 7) then ExitBootServices (slot 29) with the map key
}
