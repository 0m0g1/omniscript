// standard/1/platform/android/c/shaderc.os  (Android overlay)
// shaderc is not built for Android yet: every call fails cleanly (0 / nullptr) so programs that import this still link.
// Replace these bodies with the real bindings once the library is compiled with the NDK.

function shaderc_compiler_initialize() => void* { return nullptr; }
function shaderc_compiler_release(c: void*) => void { }
function shaderc_compile_into_spv(c: void*, src: char*, srcSize: u64, kind: int, fileName: char*, entry: char*, opts: void*) => void* { return nullptr; }
function shaderc_result_release(r: void*) => void { }
function shaderc_result_get_length(r: void*) => u64 { return 0; }
function shaderc_result_get_bytes(r: void*) => void* { return nullptr; }
function shaderc_result_get_compilation_status(r: void*) => int { return 0; }
function shaderc_result_get_error_message(r: void*) => char* { return nullptr; }
