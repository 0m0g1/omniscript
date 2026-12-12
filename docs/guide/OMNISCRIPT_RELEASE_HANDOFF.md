# OmniScript release handoff (13 December 2026)

Repo: github.com/0m0g1/omniscript. Owner works on Windows, builds and pushes himself.
Goal: release v0.0.1, then market it.

**Working rules:** present changed files for the owner to apply. Ask before building the engine. Say clearly what has not been run.

## State

Confirmed by the owner on Windows:
- New `standard/1/List.os`: auto free, `append`, `prepend`, `remove`, `+=`, `+`, `-`, `-=`.
- `xs += 30` as first use of a list (fix in `ExpressionStatements.cpp`).
- `let p = { name: "Bo", score: 0 }` (fix in `ObjectLiteralStatement.h`, `Genericinstantiator.h`).
- `let b = a;`, `c = a;`, `a = a;`, `c = a + 9;` ran with no error.

Delivered but NOT confirmed:
- `IRGeneratorCodegen.cpp`, `IRGeneratorAccess.cpp`, `IRGenControlFlow.cpp`, `IRGenerator.h`: copy on field/element store and on return, plus an attempted generic-field fix that did **not** work. Rerun the a/b/c list test on them; roll back if it fails.
- `OMNISCRIPT_SYNTAX_GUIDE.md` `{ }` literal section (can now be tagged `[test]`).
- `omniscript_pch.h` Linux fix (`#if` plus a matching `#endif`). Check it was applied.

## `Bag` bug: fixed on Linux, confirm on Windows
Cause: queued generic instances are wrapped in a block, so `emitInstanceNamed` read empty names. Fix in `IRGeneratorCodegen.cpp`.
On a Linux build of the current files: struct with a list field prints `2 2`; the copy test prints `1 2 2`.

## Remaining memory gaps
- `let other = bag;` shares the inner list (double free). Needs generated copy constructors for structs/classes with owning fields.
- Overwriting a field or element leaks the old value.
- Lists do not destroy or deep-copy owning elements (test `List<Str.String>`).
- Globals initialised from another list are not copied.
- Test `List<T>` where `T` has no `==`.

## Before marketing
1. Fix class gaps: private constructor rejected, `: private B` ignored, bare `area()` in a method skips virtual dispatch.
2. Print every type: enums, structs, lists.
3. Run beginner projects by hand (`docs/internal/OMNISCRIPT_TESTING_PROJECTS.md`): #3 guess the number, #4 FizzBuzz and times tables, #6 word counter, #9 bank account; later #11 multi-file and #21 wrap a C library.
4. Run probes B1-B12: template overwrite/truncation, silent crashes, out-of-bounds, error cascades.
5. Linux build, then Linux Canvas without app code changes (below).
6. Install steps in README, one version number (`v0.0.1`; README says 0.1.0, docs say engine 1.0.0), tagged download tested on a clean machine.
7. Cleanup: stale README TODOs, stale bug doc statuses, `t6.ll`, `t6_user.txt`.

## Agreed features
- v0.0.1: `int[]` = growable `List<int>` (`int[3]` stays fixed), `[]` and `[1,2,3]`, auto-import of List; `can []` on List.
- v0.0.1: self-cleaning dictionary with `ages["Bo"] = 20` and copied string keys.
- v0.0.2: `let a = [];` type inferred from first add (same function only); `Map<int> = { "Bo": 20 }` literals.
- Lists: merge `ListI64`, `ListF32`, `ListU32` into `List<T>` (needs `indexOf`, `contains`, `sort`, `pushArray`, `byteSize`), update `Canvas.os` and `Canvas/Pen2D.os`, delete the three files.
- `obj + list` as prepend: wanted, needs compiler support.

## Linux and other devices

### Building the engine on Linux (built and linked, 13 December)
- LLVM 23 (conda-forge `llvmdev` + `libllvm23`, `libxml2-16` at run time); libcurl and libxml2 dev headers; g++ 13, `-std=c++23`.
- Link with: `-lLLVM-23 -lcurl -ldl -lpthread -lz -lxml2 -lquadmath`. `premake5.lua` probably lacks the last two on Linux.
- Source fixes: `omniscript_pch.h`, `Lexer.cpp` (`size_t`), `IRGenLiterals.cpp` (`emmintrin.h`), `IRGenExternFunctions.cpp` (`sys/stat.h`).
- Still to fix: include case mismatches. `GenericInstantiator.h` is included but the file is `Genericinstantiator.h`; `Backends/llvm/` is included for `IRGenerator.h`, `LLVMJITBackend.h`, `LLVMAOTBackend.h` but the folder on disk differs in case.

### Console does not work on Linux (top priority)
`standard/1/c/console.os` uses `__acrt_iob_func`, so hello world fails. `platform/linux/console.os` exists but was not picked up.
Also: environment/directory calls (`_putenv_s`, `_getcwd`, `_chdir`, `_mkdir`, `_rmdir`, `_access`) and `GetActiveProcessorCount` are Windows-only.
Importing `List` pulls these in through `Core`, plus glfw, glad, curl, openal, openssl and sqlite DLL paths, which fail the run even when unused.

### Running scripts (from reading `standard/1`)
| Area | Windows-only today | Linux needs |
|---|---|---|
| Time, Random seeding | kernel32 calls in `c/time.os` | POSIX bindings (`clock_gettime`, `nanosleep`) |
| OS calls | `c/os.os` | POSIX bindings |
| Net | `ws2_32.dll`, `bcrypt.dll` | libc sockets, another random source |
| Dialogs etc. | `shell32`, `ole32`, `comdlg32` | alternatives or "unsupported" |
| Canvas, window | `opengl32.dll`, `glfw3.dll` (MinGW), `C:/Windows/System32/vulkan-1.dll` | `libGL.so.1`, `libglfw.so.3`, `libvulkan.so.1` |
| Canvas extras | `lunasvg.dll`, `stb.dll`, `shaderc_shared.dll` | `.so` builds of each |
| Other modules | sqlite, libcurl, openssl, openal, miniaudio, webp, ffmpeg, `omvideo`, zlib DLLs | system `.so` packages; build miniaudio, stb, lunasvg, omvideo yourself |

`standard/1/platform/linux/` currently holds only `console.os`. The module resolver supports `platform/<folder>/` overlays, so add Linux bindings there to keep app code unchanged.

### Shipping to another machine
- The engine needs its LLVM shared libraries, the `standard/` folder and any `dependencies/` libraries its modules load.
- `--make` needs a linker toolchain (bundled llvm-mingw on Windows, system clang or gcc on Linux).
- Check which DLLs/`.so` files are copied beside a built program, and test on a machine with no dev tools or Vulkan SDK.
- Cross-building: test `os app.os --target linux --make -o app`, then run it on real Linux or WSL. The JIT only runs where host OS = target OS.
