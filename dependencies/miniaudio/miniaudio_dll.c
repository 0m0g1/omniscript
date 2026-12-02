// dependencies/miniaudio/miniaudio_dll.c
// Builds miniaudio.h (same folder) into a shared library with every ma_* function exported.
//
//   MSVC (x64 Native Tools prompt):  cl /nologo /O2 /LD miniaudio_dll.c /Fe:miniaudio.dll
//   MinGW-w64:                       gcc -O2 -shared -o miniaudio.dll miniaudio_dll.c
//   Linux:                           gcc -O2 -shared -fPIC -fvisibility=hidden -o libminiaudio.so miniaudio_dll.c -ldl -lm -lpthread
//   Android (NDK):                   <ndk>/toolchains/llvm/prebuilt/<host>/bin/<triple><api>-clang -O2 -shared -fPIC \
//                                        -fvisibility=hidden -o libminiaudio.so miniaudio_dll.c -ldl -lm
//
// miniaudio loads the platform audio APIs at runtime (WASAPI, ALSA/PulseAudio, AAudio/OpenSL ES),
// so no audio library is linked at build time.

#if defined(_WIN32)
#define MA_API __declspec(dllexport)
#else
#define MA_API __attribute__((visibility("default")))
#endif
#define MINIAUDIO_IMPLEMENTATION
#include "miniaudio.h"