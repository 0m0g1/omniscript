// standard/1/platform/android/c/seek64.os  (Android overlay of standard/1/c/seek64.os)
// bionic has no _fseeki64 / _ftelli64. On arm64 and x86_64 (LP64) off_t is 64-bit, so fseeko / ftello are the 64-bit calls.
// 32-bit ABIs (armv7, x86): off_t is 32-bit unless _FILE_OFFSET_BITS=64 is set, so these would truncate there.

extern "C" fn fseeko(f: void*, offset: i64, origin: int) => int;
extern "C" fn ftello(f: void*) => i64;

function _fseeki64(f: void*, offset: i64, origin: int) => int { return fseeko(f, offset, origin); }
function _ftelli64(f: void*) => i64 { return ftello(f); }
