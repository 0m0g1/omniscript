/*
 * stb_impl.c - builds stb_image, stb_image_write and stb_truetype into one shared library,
 * plus om_alloc / om_free so the engine can free memory the library allocated.
 *
 *   Windows (MinGW):  gcc -O2 -shared -Wl,--export-all-symbols -o stb.dll stb_impl.c -I../include
 *   Linux:            gcc -O2 -shared -fPIC -fvisibility=hidden -o libstb.so stb_impl.c -I../include -lm
 *   Android (NDK):    <ndk>/toolchains/llvm/prebuilt/<host>/bin/<triple><api>-clang -O2 -shared -fPIC \
 *                         -fvisibility=hidden -o libstb.so stb_impl.c -I../include -lm
 *
 * Exports: the stb headers declare their functions with plain "extern" (stb_truetype.h does not
 * allow overriding STBTT_DEF), so they are exported by visibility instead of by a macro:
 *   - Windows: --export-all-symbols (MinGW stops auto-exporting as soon as one symbol carries
 *     __declspec(dllexport), which om_alloc / om_free do).
 *   - Linux / Android: the pragma below keeps everything the stb headers declare at default
 *     visibility even when the library is built with -fvisibility=hidden.
 */
#include <stdlib.h>

#if defined(_WIN32)
#define OM_EXPORT __declspec(dllexport)
#else
#define OM_EXPORT __attribute__((visibility("default")))
#pragma GCC visibility push(default)
#endif

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STB_TRUETYPE_IMPLEMENTATION
#include "stb_image.h"
#include "stb_image_write.h"
#include "stb_truetype.h"

#if !defined(_WIN32)
#pragma GCC visibility pop
#endif

OM_EXPORT void* om_alloc(unsigned long long n) { return malloc((size_t)n); }
OM_EXPORT void  om_free(void* p) { free(p); }