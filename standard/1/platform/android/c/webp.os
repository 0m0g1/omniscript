// standard/1/platform/android/c/webp.os  (Android overlay)
// libwebp is not built for Android yet: every call fails cleanly (0 / nullptr) so programs that import this still link.
// Replace these bodies with the real bindings once the library is compiled with the NDK.

function om_webp_check(buf: u8*, n: int) => int { return 0; }
function om_webp_decode(buf: u8*, n: int, w: int*, h: int*) => u8* { return nullptr; }
function om_webp_free(p: void*) => void { }
