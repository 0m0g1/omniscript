// standard/1/c/seek64.os  (PLATFORM: Win32 / UCRT)
// 64-bit stdio seek and tell. Windows names; platform/android/c/seek64.os (and any POSIX overlay) provides the same two
// functions on top of fseeko / ftello. IO.os calls these through this module so it holds no platform-specific symbol.
extern "C" fn _fseeki64(f: void*, offset: i64, origin: int) => int;
extern "C" fn _ftelli64(f: void*) => i64;
