// standard/1/Compress.os
// Tier 5: zlib one-shot compress/decompress, crc32/adler32, gzip/gunzip and a raw-deflate decoder written in
// OmniScript (so decompression needs no z_stream layout). Output buffers are malloc'd: CMem.free().
// No `return` inside loop bodies (compiler quirk noted in Canvas.os).
module Z = import "standard/1/c/zlib.os";
module CMem = import "standard/1/c/mem.os";

// level 0-9 (-1 default via 6). Returns malloc'd buffer + size.
function deflate(src: u8*, n: u64, level: int, outLen: u64*) => u8* {
    let cap: u64 = Z.compressBound(n);
    let buf = CMem.malloc(cap) as u8*;
    if (buf == nullptr) return nullptr;
    if (Z.compress2(buf, &cap, src, n, level) != 0) { CMem.free(buf as void*); return nullptr; }
    outLen[0] = cap;
    return buf;
}

// You must know (or store) the original size.
function inflate(src: u8*, n: u64, originalLen: u64, outLen: u64*) => u8* {
    let cap: u64 = originalLen;
    let buf = CMem.malloc(cap + 1) as u8*;
    if (buf == nullptr) return nullptr;
    if (Z.uncompress(buf, &cap, src, n) != 0) { CMem.free(buf as void*); return nullptr; }
    outLen[0] = cap;
    return buf;
}

function crc32(p: u8*, n: u64) => u32 { return Z.crc32(0, p, n as u32) as u32; }
function adler32(p: u8*, n: u64) => u32 { return Z.adler32(1, p, n as u32) as u32; }

// ---------------------------------------------------------------------------------------------------------------
// gzip (RFC 1952). Compression reuses zlib's one-shot compress2: a zlib stream is 2 header bytes + raw deflate data +
// 4 adler32 bytes, so the raw deflate part can be wrapped in a gzip header/trailer without a z_stream.
// ---------------------------------------------------------------------------------------------------------------
function putLE32(p: u8*, v: u32) => void {
    p[0] = (v & 0xFF) as u8;
    p[1] = ((v >> 8) & 0xFF) as u8;
    p[2] = ((v >> 16) & 0xFF) as u8;
    p[3] = ((v >> 24) & 0xFF) as u8;
}

function getLE32(p: u8*) => u32 {
    return (p[0] as u32) | ((p[1] as u32) << 8) | ((p[2] as u32) << 16) | ((p[3] as u32) << 24);
}

// level 0-9. Returns a malloc'd .gz file image (CMem.free it), nullptr on error.
function gzip(src: u8*, n: u64, level: int, outLen: u64*) => u8* {
    let zl: u64 = 0;
    let z = deflate(src, n, level, &zl);
    if (z == nullptr) return nullptr;
    if (zl < 6) { CMem.free(z as void*); return nullptr; }
    let dl: u64 = zl - 6;
    let out = CMem.malloc(dl + 18) as u8*;
    if (out == nullptr) { CMem.free(z as void*); return nullptr; }
    out[0] = 0x1F; out[1] = 0x8B; out[2] = 8; out[3] = 0;       // magic, deflate, no flags
    out[4] = 0; out[5] = 0; out[6] = 0; out[7] = 0;             // mtime unknown
    out[8] = 0; out[9] = 11;                                    // xfl, OS = NTFS
    CMem.memcpy(&out[10] as void*, &z[2] as void*, dl);
    putLE32(&out[10 + dl], crc32(src, n));
    putLE32(&out[14 + dl], (n & 0xFFFFFFFF) as u32);
    CMem.free(z as void*);
    outLen[0] = dl + 18;
    return out;
}

include "standard/1/Inflate.os";

// Decodes a .gz file image (first member only). Checks the CRC32 and size trailer. maxOut as for inflateRaw.
// Returns a malloc'd buffer (with a trailing NUL) or nullptr if the data is not valid gzip.
function gunzip(src: u8*, n: u64, maxOut: u64, outLen: u64*) => u8* {
    if (n < 18) return nullptr;
    if (src[0] != 0x1F || src[1] != 0x8B || src[2] != 8) return nullptr;
    let flg: int = src[3] as int;
    let pos: u64 = 10;
    if ((flg & 4) != 0) {                                    // FEXTRA
        if (pos + 2 > n) return nullptr;
        let xl: u64 = (src[pos] as u64) | ((src[pos + 1] as u64) << 8);
        pos = pos + 2 + xl;
    }
    if ((flg & 8) != 0) {                                    // FNAME (NUL-terminated)
        while (pos < n && src[pos] != 0) pos = pos + 1;
        pos = pos + 1;
    }
    if ((flg & 16) != 0) {                                   // FCOMMENT (NUL-terminated)
        while (pos < n && src[pos] != 0) pos = pos + 1;
        pos = pos + 1;
    }
    if ((flg & 2) != 0) pos = pos + 2;                       // FHCRC
    if (pos + 8 > n) return nullptr;
    let dl: u64 = n - pos - 8;
    let ol: u64 = 0;
    let out = inflateRaw(&src[pos], dl, maxOut, &ol);
    if (out == nullptr) return nullptr;
    let wantCrc: u32 = getLE32(&src[n - 8]);
    let wantSize: u32 = getLE32(&src[n - 4]);
    if (crc32(out, ol) != wantCrc || ((ol & 0xFFFFFFFF) as u32) != wantSize) {
        CMem.free(out as void*);
        return nullptr;
    }
    outLen[0] = ol;
    return out;
}
