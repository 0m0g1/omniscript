// standard/1/platform/android/c/image.os  (Android overlay)
// stb_image is not built for Android yet: every call fails cleanly (0 / nullptr) so programs that import this still link.
// Replace these bodies with the real bindings once the library is compiled with the NDK.

function stbi_load(path: char*, w: int*, h: int*, ch: int*, want: int) => u8* { return nullptr; }
function stbi_load_from_memory(buf: u8*, n: int, w: int*, h: int*, ch: int*, want: int) => u8* { return nullptr; }
function stbi_failure_reason() => char* { return nullptr; }
function stbi_write_png(path: char*, w: int, h: int, ch: int, data: void*, stride: int) => int { return 0; }
function stbi_write_jpg(path: char*, w: int, h: int, ch: int, data: void*, q: int) => int { return 0; }
function stbi_write_bmp(path: char*, w: int, h: int, ch: int, data: void*) => int { return 0; }
function stbi_write_tga(path: char*, w: int, h: int, ch: int, data: void*) => int { return 0; }
function om_alloc(n: u64) => void* { return nullptr; }
function om_free(p: void*) => void { }
