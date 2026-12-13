// standard/1/Zip.os: read .zip files held in memory (stored and deflate entries). No external library.
// Not supported: zip64, encryption, other compression methods, .7z, .rar.
//   let e: Zip.Entry;
//   for (let i: int = 0; i < Zip.count(data, n); i = i + 1)
//       if (Zip.entry(data, n, i, &e)) { let out: u8* = Zip.extract(data, n, &e, cap, &len); ... CMem.free(out); }
module CMem = import "standard/1/c/mem.os";

include "standard/1/Inflate.os";

struct Entry {
    name: [260]char;
    method: int;
    flags: int;
    crc: u32;
    csize: u64;
    size: u64;
    local: u64;        // offset of the entry's local header
}

function le16(p: u8*) => u64 { return (p[0] as u64) | ((p[1] as u64) << 8); }
function le32(p: u8*) => u64 { return le16(p) | (le16(&p[2]) << 16); }

// Offset of the end-of-central-directory record, or -1.
function findEnd(d: u8*, n: u64) => i64 {
    let found: i64 = -1 as i64;
    if (n >= (22 as u64)) {
        let pos: i64 = (n as i64) - (22 as i64);
        let stop: i64 = pos - (65535 as i64);        // the archive comment is at most 64 KB
        if (stop < (0 as i64)) stop = 0 as i64;
        while (pos >= stop && found < (0 as i64)) {
            if (le32(&d[pos]) == (0x06054b50 as u64)) found = pos;
            pos = pos - (1 as i64);
        }
    }
    return found;
}

// Number of entries; 0 when the data is not a zip.
function count(d: u8*, n: u64) => int {
    let end: i64 = findEnd(d, n);
    if (end < (0 as i64)) return 0;
    return le16(&d[end + (10 as i64)]) as int;
}

// Reads directory entry i. False when there is no such entry or the archive is damaged.
function entry(d: u8*, n: u64, i: int, e: Entry*) => bool {
    let end: i64 = findEnd(d, n);
    if (end < (0 as i64) || i < 0 || i >= count(d, n)) return false;
    let pos: u64 = le32(&d[end + (16 as i64)]);
    let k: int = 0;
    let ok: bool = true;
    while (ok && k <= i) {
        if (pos + (46 as u64) > n || le32(&d[pos]) != (0x02014b50 as u64)) {
            ok = false;
        } else if (k < i) {
            pos = pos + (46 as u64) + le16(&d[pos + 28]) + le16(&d[pos + 30]) + le16(&d[pos + 32]);
        }
        k = k + 1;
    }
    if (!ok) return false;
    let len: u64 = le16(&d[pos + 28]);
    if (pos + (46 as u64) + len > n) return false;
    e.flags = le16(&d[pos + 8]) as int;
    e.method = le16(&d[pos + 10]) as int;
    e.crc = le32(&d[pos + 16]) as u32;
    e.csize = le32(&d[pos + 20]);
    e.size = le32(&d[pos + 24]);
    e.local = le32(&d[pos + 42]);
    if (len > (259 as u64)) len = 259 as u64;
    let j: u64 = 0;
    while (j < len) { e.name[j] = d[pos + (46 as u64) + j] as char; j = j + 1; }
    e.name[len] = 0 as char;
    return true;
}

function crc32(p: u8*, n: u64) => u32 {
    let table: u32[256];
    let i: int = 0;
    while (i < 256) {
        let c: u32 = i as u32;
        let k: int = 0;
        while (k < 8) {
            if ((c & 1) != 0) c = 0xEDB88320 ^ (c >> 1); else c = c >> 1;
            k = k + 1;
        }
        table[i] = c;
        i = i + 1;
    }
    let crc: u32 = 0xFFFFFFFF;
    let j: u64 = 0;
    while (j < n) { crc = table[((crc ^ (p[j] as u32)) & 0xFF) as int] ^ (crc >> 8); j = j + 1; }
    return crc ^ 0xFFFFFFFF;
}

// The entry's contents, checked against its CRC. Returns a malloc'd buffer (CMem.free) or nullptr.
// Entries larger than maxSize are refused.
function extract(d: u8*, n: u64, e: Entry*, maxSize: u64, outLen: u64*) => u8* {
    if ((e.flags & 1) != 0 || e.size == (0 as u64) || e.size > maxSize) return nullptr;
    if (e.local + (30 as u64) > n || le32(&d[e.local]) != (0x04034b50 as u64)) return nullptr;
    let start: u64 = e.local + (30 as u64) + le16(&d[e.local + 26]) + le16(&d[e.local + 28]);
    if (start + e.csize > n) return nullptr;
    let out: u8* = nullptr;
    let got: u64 = 0;
    if (e.method == 0 && e.csize == e.size) {
        out = CMem.malloc(e.size) as u8*;
        if (out != nullptr) { CMem.memcpy(out as void*, &d[start] as void*, e.size); got = e.size; }
    } else if (e.method == 8) {
        out = inflateRaw(&d[start], e.csize, e.size, &got);
    }
    if (out == nullptr) return nullptr;
    if (got != e.size || crc32(out, got) != e.crc) { CMem.free(out as void*); return nullptr; }
    outLen[0] = got;
    return out;
}
