// standard/1/platform/android/c/svg.os  (Android overlay)
// lunasvg is not built for Android yet: every call fails cleanly (0 / nullptr) so programs that import this still link.
// Replace these bodies with the real bindings once the library is compiled with the NDK.

function svg_size(data: char*, len: int, w: float*, h: float*) => int { return 0; }
function svg_rasterize(data: char*, len: int, w: int, h: int, rgb: u32, out: u8*) => int { return 0; }
