// fileio.os -- read / write whole files as bytes, on top of the pieces that already work in OmniBrowser
// (Fs.fileSize + CFile.fopen/fread/fclose for reading, CFile.fopen("wb")/fwrite for writing).
//   let rom: [4096]u8;   let n: i64 = IO.readBytes("emu/roms/ibm.ch8", &rom[0], 4096);   // bytes read, or -1
//   IO.writeBytes("out.bin", &rom[0], n as u64);                                           // true on success
module Fs = import "standard/1/fs.os";
module CFile = import "standard/1/c/file.os";

// reads at most `cap` bytes into dst; returns the number of bytes, or -1 (missing file, too big, cannot open)
function readBytes(path: char*, dst: u8*, cap: u64) => i64 {
    let size: u64 = 0;
    if (!Fs.fileSize(path, &size)) return -1;
    if (size > cap) return -1;
    let f: void* = CFile.fopen(path, "rb");
    if (f == nullptr) return -1;
    CFile.fread(dst as void*, 1, size, f);        // same call as browser/net/loader.os readLocal (it ignores the return value too)
    CFile.fclose(f);
    return size as i64;
}

function writeBytes(path: char*, src: u8*, n: u64) => bool {
    let f: void* = CFile.fopen(path, "wb");
    if (f == nullptr) return false;
    if (n > 0) CFile.fwrite(src as void*, 1, n, f);
    CFile.fclose(f);
    return true;
}
