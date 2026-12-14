<!-- OMNISCRIPT_SYNTAX_GUIDE.md -->
# OmniScript syntax guide (v0, compact; syntax frozen, compiler in beta)

Status (2026-12-13; audited against the source on this date, engine not rebuilt or run): compiler patches 1-23 verified; interfaces and `can as` (v1) verified on the 77 `conv` probes (JIT and AOT); everything here needs an engine rebuilt with the latest patches. The `safe` feature is partly built (§18). History is in `CHANGELOG.md`; bugs with repros are in `OMNISCRIPT_BUGS_AND_LIMITATIONS.md` (BUG-/LIM- ids). Regression suite `run_regressions.ps1` last recorded 47 of 47 probes behaving as expected before the class work (§7); the author reported it OK on 2026-12-09 after the interface work (count not recorded).

Version: 0.0.1 (README, `Engine::VERSION` and the installer scripts agree as of 2026-12-13). Missing files [code]: `OMNISCRIPT_OPEN_PROBES.md` and `run_regressions.ps1` are cited in this guide but are not in the repository, so `P<n>` ids cannot currently be looked up.

Packages: the package manager (`os pkg`, §19) is described from the author's `PACKAGES.md` and tagged `[author]`; none of it has a probe result yet (P26).

**This file holds only what is verified or stated by the author.** Anything unverified lives in `OMNISCRIPT_OPEN_PROBES.md` under a `P<n>` id; this guide points to it where it matters. Do not depend on a `P<n>` item until its probe has a recorded result. Safety work in progress (plan, open decisions, next steps) lives in `OMNISCRIPT_SAFETY_CONTEXT.txt`, which points back to this guide for verified behaviour; probe ids `sNN` (e.g. `S04g`, `s15b`) are safety probes recorded there.

Syntax is frozen: only new features and edge-case fixes, no breaking changes [author]. Class work (§7) is built [test, P25]. Interfaces and `can as` (v1) are built [test, conv probes, JIT and AOT] (§7).

## 0. What OmniScript is

One language, one toolchain, from a script to bare metal:
- **Script-like**: `os file.os` runs through the JIT; `--watch` restarts on change. No build system needed.
- **Native**: `os file.os --make -o out.exe` builds AOT through LLVM (`-O 0..3`). Targets: windows, linux, macos, android, ios, wasm, uefi.
- **C interop**: import a C or C++ header and call the library directly (libclang-based, §11). The standard library is built this way over sqlite, libcurl, Vulkan, OpenGL, GLFW, OpenAL, OpenSSL, ffmpeg and others.
- **Bare metal**: freestanding UEFI apps, inline `asm`, `interrupt`/`naked` functions, `packed`, `align`, `volatile` (§14).
- **Single language**: tools, tests, build steps and helper scripts are plain `.os` files run by the JIT. No `.py`, `.ps1` or Makefile layer.
- **Packages** [author]: `os pkg` adds, locks and publishes libraries straight from GitHub tags; no separate package tool (§19).
- **Speed** [author; Nov 2026 run, i7-1165G7, Windows 10]: geomean slowdown vs C is 1.20x (AOT) and 1.21x (JIT); Rust is 1.21x in the same run. Treat OmniScript as comparable to Rust on this suite, not faster. Beats Rust on nbody and spectral; sieve and fannkuch are faster than C. `trees` is slower than the GC languages (malloc/free, expected). An earlier run also listed Go 1.28x, Java 1.16x, .NET 1.18x, Node 1.85x; its setup was not recorded (P1). Weak case: `fib` (call-heavy recursion) at about 2.2-2.45x C. Harness: `benchmarks/`, run `run_bench.ps1` (§12). Do not quote these figures without the setup.
- Syntax is close to C++ and JavaScript, with C-like semantics: explicit types, pointers, manual memory with `defer`, `arena` and destructors.

Not production-stable: narrowing wraps with a warning (§4), classes are being finished (§7), and several gaps below are open. Windows is the primary tested platform.

## Start here

- Writing your first script: §2, §5, §10.
- Writing a server: §2 (`--watch`), §5, §12 (HttpServer).
- Windows, drawing, GUI, terminal UI: `OMNISCRIPT_UI_CANVAS_GUIDE.md` (Canvas, Ui, TitleBar, TUI).
- Wrapping a C library: §11 (header form first).
- Using or publishing a package (`os i`, `omni.json`, `os pkg publish`): §19.
- Targeting bare metal: §14.
- Using or checking `safe` blocks: §18.
- Interfaces and `can as` conversions (built, v1): §7 and `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`.
- Editor setup, formatting, debugging in VS Code: §17.
- You are an AI: §1, §13, then the section for the task.

## 1. Rules for the AI

- Write complete, runnable `.os` files. State assumptions in one line.
- Use only syntax and APIs in this guide. For anything else (a module's functions, a constant) do NOT guess: give the user the exact `--doc-show` command (§13) and wait for the output.
- Prefer the safe forms marked here. Do not rely on anything listed in `OMNISCRIPT_OPEN_PROBES.md`; say so or ask for the probe. `[bug]` is a known compiler defect: avoid depending on it, use the stated workaround and name its id.
- If the user pastes a compiler error, fix from the error text; messages name the problem, file and line.
- Unimplemented features give a compile error, never a silent skip. The author fixes the compiler, not the code: if valid-looking code fails, give a minimal repro and call it a compiler gap rather than contorting the code. When reporting a compiler bug, name the C++ source files the author should send. Workarounds here are temporary.
- Tell the user how to run what you wrote (§2), including `--watch` for servers.
- C libraries: import the C header with `extern "lib.h", "lib.dll" { }`. Hand-write `extern` declarations only when no header exists. Do not retype prototypes from documentation (§11).
- `safe` blocks and functions exist but are only partly implemented (§18). Never tell the user that code inside `safe` is memory-safe; check the §18 lists before claiming a check exists.
- Interfaces and `can as` v1 are built (§7). Use only the forms listed there. Interface inheritance is built (`interface B : A, C`, declared parents first) [test, `conv/p_iface_inherit`]: B has its parents' methods and `can B` also satisfies `A*`; converting a `B*` value to an `A*` is not built. Generic interfaces, statics, default bodies and generic bounds (`T can I`) are NOT built; say so instead of guessing. A downcast `I*` to `T*` is unchecked.
- Packages (§19): use only the `os pkg` commands listed there. Do not invent package names, versions or registry URLs; ask the user for the `github:owner/repo` they mean. To learn a package's API, give the user the `--doc-show` command on its `src/mod.os` (§13), do not guess. Tell the user to commit `omni.json` and `omni.lock.json` and to ignore `.omni/`.
- Text and input: read with `Console.input` / `readInt` / `readDouble` / `readChar` / `readYesNo` (§10); join text with `"Hello " + name` or a backtick template (§4); print a `Str.String` with `.cstr()` or `&s`. Do not write buffers by hand or `let x: string`.
- Closures: a nested function may use enclosing locals, and `closure(T) => R` is the callable type that carries them (§6) [test]. They capture by reference and cannot escape the creating function.

**Tags**: `[test]` verified by a probe or demo run · `[author]` stated by the language author · `[parser]` read from parser source, not run · `[old-doc]` from the older FFI document, not re-verified · `[draft]` spelling sketched with the author, not final and not built · `[bug]` probe-confirmed compiler defect or silent footgun · `P<n>` unverified, see `OMNISCRIPT_OPEN_PROBES.md`.

`[test]` means the behaviour was run and observed. If a claim is `[test]`, trust it over any doubt you have (on a build with patches 1-23).

## 2. Running the engine

Engine: `.\bin\Release-windows-x86_64\Osengine.exe` (below: `os`; the Windows installer puts an `os.cmd` wrapper on PATH). Run from the project root. A path given on the command line is relative to the launch folder (a leading `/` means the drive root); how `import` and `include` paths inside source resolve is in §3.
```
os file.os                      // run (JIT is the default)       os - < file.os   // source from stdin
os file.os --watch              // restart on change (also imports); use for servers. --watch-interval <ms>, --watch-no-clear
os file.os --make -o out.exe    // AOT build.  --dry = compile only.  --entry <fn>.  -O 0..3.  --target windows|linux|macos|android|ios|wasm|uefi
os file.os --target uefi --make -o out.efi --run   // freestanding UEFI app, then boot in QEMU (§14)
os a.os b.os                    // extra files are processed too
os --help | --version | --list-targets
os pkg <command> | os i github:user/repo[@tag]   // package manager, see §19 (`os pckg` = `os pkg`; `os i` = `os install`)
```
- Options go BEFORE the `.os` file; everything after it is passed to the script (`main(argc, argv)`).
- IR: `os --emit-ir -O 2 -o out.ll file.os` writes LLVM IR to the `-o` file. Also `--emit-assembly`, `--emit-staticlib`, `--emit-sharedlib`, `--log-final-code`.
- Parse errors stop everything ("nothing was compiled or executed"). Misspelled options get a "Did you mean" hint.
- `os --help` also lists `--target-os <os>`, `--target-arch <arch>` and `--target-triple <triple>` [test: seen in `--help`]. Use `--target`; whether `--target-os` behaves identically is P3.
- JIT needs host OS = target OS; AOT can cross-compile but may fail on platform-specific symbols (e.g. `CreateThread` on Linux) [old-doc].
- **Android** [code: `--help` text and `src/Driver/Engine`; the install-and-start output is [test]]. `os --target android --run file.os` builds an arm64 shared library, packs a signed debug APK at `<folder of file.os>/build/android/<name>.apk`, installs it with adb and starts it. Options go before the file: `--package <id>` (default `com.omniscript.<file name>`), `--app-name <label>`, `--toolchain <NDK root>` (or set `ANDROID_NDK_HOME`). `os --setup android [--status] [--accept-licenses] [--android-sdk <dir>]` finds or installs the SDK and NDK pieces. Only arm64 is verified [author]; 32-bit ABIs are untested.
  - The APK is a `NativeActivity` with `hasCode="false"` (no Java) and `debuggable="true"`, so `adb shell run-as <package>` works. The manifest requests `MANAGE_EXTERNAL_STORAGE` (plus the legacy read/write storage permissions up to API 32 / 29). That permission is not granted at install time: turn on "All files access" for the app in Android Settings, or for testing run `adb shell appops set <package> MANAGE_EXTERNAL_STORAGE allow`.
  - **API level** [code: `Toolchain.h`]: the library is compiled against, and the manifest requires, API 29 (Android 10) or newer: AAudio needs 26 and the engine's thread-local storage needs 29. `$ANDROID_API` overrides the compile level; below 26, a program that uses audio fails to link with `unable to find library -laaudio`. NDK libraries (`log android aaudio EGL GLESv2 vulkan mediandk camera2ndk OpenSLES` and others) are linked from the names of the functions you declare.
  - **Screen** [code: `EngineInternal.h`, `platform/android/Host.os`]: the activity follows the sensor in all orientations (`fullSensor`), and `Win` sizes change on rotation, so lay out from the current size each frame. The window is drawn at half the screen resolution and stretched (`RENDER_SCALE = 2`), so widgets appear twice as large and touch positions are in the same half-size units.
  - There is no stdout. `Console` output goes to logcat under the tag `omniscript` (`adb logcat -s omniscript`); `Console.setLogging(false)` silences it (§10). The window, input and thread code are the Android overlays in `standard/1/platform/android/` (§3). `Dialogs.os` has no Android picker: it returns `""`, so a program needs its own file browser (the Game Boy emulator in `examples/programs/gb/` has one).
  - A linkage-only `extern "C"` declaration is **not** checked against the host when the target is linux, android or macos [code: `IRGenExternFunctions.cpp`]. The symbol is declared as written and the target's linker either binds it or fails with `undefined symbol: <name>`. Library-qualified externs for NDK libraries still work, e.g. `extern "liblog.so" fn __android_log_write(...)`.
- The compiler keeps a global file-hash cache that skips recompiling unchanged files by default [author]. `--no-cache` always recompiles, `--clear-cache` deletes cached builds (with or without a source file), `--cache-dir <dir>` sets the folder [code, from `--help`].
- Other options in `--help` [code, not run]: `--max-errors <n>`, `--error-log <file>`, `-g` / `--debug-info` (§17), `--native` (AOT: tune for this CPU), `--setup <android|linux>`, `--incremental`, `--parallel-jobs <n>`, `--emit-object`, `--emit-bitcode`, `--emit-wasm`. The lint and quick-fix options (`--safety-check`, `--safety-warnings`, `--no-bounds-warnings`, `--fix`, `--diag-json`) are in §18.
- **Compiler debug log** [code: `--help`]: `--debug` / `-d` writes the compiler's log to `<cwd>/.omniscript/logs` and prints the path. `--log-dir <dir>` (or `OMNISCRIPT_LOG_DIR`) changes the folder, `--log-file <path>` names the file, `--debug-console` prints to the terminal instead.
- **Accepted but currently without effect** [code: no consumer found in `src/`]: `--gc`, `--heap-size`, `--stack-size`, `--enable-lto`, `--enable-pgo`, `--enable-inlining`, `--enable-tail-calls`, `--enable-ubsan`, `--enable-msan`, `--enable-tsan`, `--enable-parallel-gc`, `--enable-concurrent-gc`. `--safety <level>` is only recorded as a constant in the generated IR. Memory is manual (see `defer`, `arena`), so do not rely on `--gc`. Options with a backend consumer: `--enable-asan` (AOT), `--enable-stack-protection`, `--enable-cfi`, `--enable-vectorization` (-O2 and up), `--fast-math`, `-O`, `--parallel-jobs`.

## 3. Layout, imports, modules

```
include "standard/1/Ui/Api.os";                    // textual paste, ';' optional, no dedup, order matters
import "standard/1/Console.os";                    // namespaced under inferred name, ';' required
module Console = import "standard/1/Console.os";   // alias, names stay under Console
let LIMIT: int = 100;
function main() => int { return 0; }               // optional; runs automatically after top-level statements
```
- `main` returns `int` or `void`; params none or `(argc: int, argv: char**)`. `os file.os` gives argc=1, argv[0]=script path; `os file.os a b` gives argc=3 [test]. A file with no `main()` just runs its top-level code [test].
- **No hoisting**: declare types, then functions, then calling code. A plain forward call is `Callable 'b' not found`; a bodiless prototype `function b() => int;` before the call makes it work [test].
- Block `module Name { ... }` must be last in the file; the alias form `module X = import "..."` has no such limit. `include` is allowed in any block, including struct/class bodies.
- Comments `//` and nestable `/* /* */ */`. `///` is a doc comment shown by the `--doc*` tools (leading `///` lines at file top describe the module). Bare `{ }` is a scope block (§5).
- Relative `import` and `include` paths: see Imports below.
- Module aliases for clashing names: `HC` = Http (client), `HS` = HttpServer (both define `Response`).
- **Platform overlays** [code: `stdSearchDirs` in `ModuleResolver.cpp`; the files themselves are in the repository]. For a standard-library import the resolver looks in `standard/<edition>/platform/<folder>/` for each folder of the active target first, then in `standard/<edition>/`. So `standard/1/platform/android/c/fs.os` replaces `standard/1/c/fs.os` when you build for Android. An overlay replaces the whole file, it is not merged: it must define every name the original does, with the same signatures, or importers fail to compile. Pattern used for ports: keep the shared module (`IO.os`) free of platform symbols and put each platform-specific C call behind a small `c/<name>.os` that each platform provides (`c/seek64.os` has `_fseeki64` on Windows and `fseeko` wrappers on Android). Which folders a target uses is set by the engine (`setStdPlatforms`); the Android one is `android`.
  - File names are case-sensitive on Linux and Android hosts and case-insensitive on Windows. The standard library currently imports `standard/1/Fs.os` while the file is `fs.os`, and `Vulkan.os` while the file is `vulkan.os` [code]; this only works on a case-insensitive host. Match the real name in new code.

**Imports**
```
import "x.os" as X;   import { foo, bar as baz } from "x.os";   import * from "x.os";   // * flattens
```
- **Path resolution** [code: `ModuleResolver.cpp`, `ModuleAndImportStatements.cpp`; not run. BUG-014 probes X01-X05 for both forms matched]. `import "x.os"` tries, in order: the path as given (relative to the launch folder; skipped for files inside a package), then the importing file's folder, then each parent folder of it (stopping at the package root inside a package). A path with no extension also tries `.os`. First hit wins, so a file in the launch folder shadows one next to the importer. `include "x.os"` tries the path as given, then the importing file's folder; it does not walk up. `standard/...` and `std/...` resolve under the toolchain root. Package imports are the exception: a bare name or `"owner/repo"` resolves through `omni.json` (§19).
- Use string paths. Dotted `import std.console;` means the literal path "std.console". A bare `import json` is the package form [author] (§19); how it is told apart from a literal path is P26. `import "*.h"` alone silently becomes `include`; add `as` or a list to force an import.
- Inside `module {}` bodies use `module X = import "..."` (plain `import` there: P5). Members may take `public`/`private`.
- Package imports [author, P26]: `module Json = import "json";` (preferred), `import json`, or `module A = import "alice/chemistry";` when two packages share a name (§19).
- `M.COUNTER` reads and writes a global, and imported functions see the write [test]. `include` exposes globals/functions unqualified over the same shared globals.

## 4. Types

> **Literal and narrowing conversions wrap, and warn** [test; BUG-004/005/007]. The value is truncated as in C; the compiler prints a warning with file, line and a caret. Do not rely on wrapping. Declare narrow types with in-range values and cast explicitly when narrowing. Inside a `safe` region the covered cases are errors (§18); elsewhere they stay warnings (final policy outside `safe` undecided [author]).
> - Out-of-range literals wrap: `i8` 200 gives -56, `u8` 300 gives 44, `i16` 40000 gives -25536, `u32` 5000000000 gives 705032704, `let x: i8 = 100 + 100` gives -56. Warning text [test]: `Integer literal 300 does not fit in 'UInt8' (range 0 to 255); it wraps to 44`. Confirmed to warn: `let x: u8 = 300` and `let c: i8 = 200`; other contexts (parameter, return, field, array element, ternary, hex, folded sum) wrap and are expected to warn (P6).
> - Implicit narrowing of variables compiles, warns and truncates [test for `i64` to `i32`]: `Implicit narrowing of 'n' from 'Int64' to 'Int32' may lose data; write 'as Int32' if this is intended`. Also truncating: `double` to `float`, `u32` to `int`, float variable to `int` (3.7 gives 3), `int` 300 to `u8` gives 44 (warning text for these: P6).
> - Only a float LITERAL into an `int` is an error (`The specified type is 'Int32' but value is a float`).
> - `char` from an int LITERAL is treated as a code point and only the first UTF-8 byte is kept (`let c: char = 233` gives -61 [test]; BUG-007, undecided). From an int variable it truncates to 8 bits. Keep `char` literals in 0..127. `'A'` gives 65 and `let e: u8 = 233` gives 233.

- Ints: `int`=`i32`, `i8 i16 i64 i128 i256 i512 i1024`, `bigint`; unsigned `uint`=`u32`, `u8 u16 u64 u128..u1024`, `usize`=`size_t`.
- Floats: `half f16`, `float f32`, `double f64`, `f80`, `f128`. Other: `bool void char char16 char32`.
- Strings: use `char*` and `Str.String`. `string/utf8/utf16/utf32` are scaffolding; avoid.
- Type suffixes in source order: `T*` `T**` `T&` `T?` `T[N]`. Postfix `T[N]` and prefix `[N]T` both work. `char*[4]` = array of 4 pointers; `char[4]*` = pointer to array; N>0. Parentheses work, also for globals: `let T: (fn(int) => int)[2];`. Depth caps: 10 ptr, 10 ref, 5 optional.
- Fn pointer: `fn(int, char*) => void` (param names optional).
- Generics: `List<i64>`, `Map<string, List<i64*>>`; `int`≡`i32` (`List<int>` is `List<i32>`). `unique_ptr/shared_ptr/weak_ptr` parse only.
- `nullptr` is for any pointer/ref/fnptr; `null` only for `T?` (`let p: T* = null` is an error). `T?` has `.value`, `.valueOr(d)`, `== null`, and `opt ?? fallback` (same as `.valueOr(fallback)`; the fallback is always evaluated; the left side must be a `T?`, anything else is a type error) [test 2026-12-11]. Text to number gives a `T?`: `let n = s as int?; let v = (s as int?) ?? 7;`. `.value` on an empty `T?` returns 0 silently [test, S04g]. **[gap, S04c]** `let o: int? = null;` types `o` as `Int32` (`Method '<null>.valueOr' not found`); an `int?` parameter or `let o: int? = 5;` works [test, S04e, S04f].
- Implicit conversions: int to wider int, int to float, float to wider float, `char` as small int, `T[N]` to `T*`, `T` to `T?`. Narrowing is also accepted, with a warning (callout above).
- Literals: `0xFF`, `"a\nb"`, `r"raw"`, `'&'`. Bare int is `int`, bare float is `double`. An int literal starts as `i8` and is retyped by context (`let x: i8 = 200` is -56; use `int`), while `let y = 200;` infers `int`. **Two untyped literals in one expression**: if either is outside the `int` range the expression is `i64` [test: `3217031168 + 512` prints 3217031680]. Safest form for a large constant: `const K: i64 = 3217031168;` then `K + 512` [test, no warning]; `let b: i64 = ...` and `let c: u32 = ...` also compile without warning [test].
- Interpolation: backticks only, `` `n = ${n}` `` (`${n + 1}`, `${"str"}` work; `\${` prints a literal `${`). `"{n}"` does not interpolate. `"a" + "b"` concatenates literals and `==` compares contents [test]. Join text with `+` or a template: `"Hello " + name`, `name + "!"`, `a + b`, `"[" + a + "] " + b` and `` `Hello ${name}` `` all work with `Str.String` values [test]; a `+` with a text literal on either side becomes one template. Join numbers with a template (`` `n = ${n}` ``). `+` on two `char*` values is pointer arithmetic [test]: use a template. A text literal plus a number (`"n = " + 5`, `5 + "n"`) is a compile error, because `"text" + 5` would move the pointer 5 bytes into the literal and read past its end; write `` `n = ${5}` `` instead. A `char*` variable plus a number is still pointer arithmetic.
  - **[bug] footgun (partly fixed)**: a template used inline (as a call argument or inside a larger expression) still writes into one of 8 rotating 512-byte buffers, so print it at once or copy it into a `Str.String`; an older result is silently overwritten and long text is cut off. A template stored directly in a variable (`let s = `...`;`) or returned (`return `...`;`) is instead built in a heap block of exactly the right size [code: `createStringTemplate`, not run]: no cut-off and no overwrite, but it is never freed (call `free` on it if it matters), and it is still a `char*`, not a `Str.String`.
  - A backtick string works inferred and as `char*` [test: `let t: char* = `n = ${n}`;` prints `n = 7`]. `let x: string = "Bo"` fails [test]; use `char*`.
- Casts `x as T`, `sizeof(T)`. No heterogeneous arrays.
- Globals: zero-initialised; initialisers widen (`let G: i64 = BASE + 4;`), may call functions, run in file order. Arrays are zero-initialised and out-of-bounds access is unguarded (no bounds check): a constant index past the end compiles without a warning (an error inside `safe`, §18), and a variable or negative index silently reads stack contents [test, S03a-c]; a write past the end of a global array also compiles and runs silently [test, S03d]. `Str.String` indexing IS checked: an out-of-range index returns 0 [test, S03f]. `List<T>` indexing: P-pending. Locals are zero-initialised too [test, S02a].
- Pointer arithmetic: `p + n`, `p - n`, `n + p` scale by element size; `q - p` is an element count; `p[i]`, `*p`, `&B[3]` work. `p++`, `p--`, `++p`, `--p` step by one element [test, s15f]. All pointer arithmetic is an error inside `safe` (§18).
- **Null dereference is undefined** [test, S04]: a provably-null read folds to 0; an opaque-null read returned another object's value and an opaque-null write silently wrote elsewhere; a provably-null write ends with `uncaught exception`, exit 1, and cannot be caught; a method reading `this.x` on `nullptr` raises an access violation (0xC0000005, about 6 s on Windows). Nothing checks pointers for null yet.
- **Pointers to locals can escape** [test, S10a-d]: `return &x`, a pointer to a local inside a returned struct, a pointer to a local stored through an out-parameter, and a returned local array (decayed to a pointer) all compile. Using such a pointer is undefined.
- Integer semantics are C-like: `i32`/`u32` wrap; `as u8/i8/i16` truncate and sign-extend; `/` `%` truncate toward zero; `>>` is arithmetic on signed, logical on unsigned; `u32` vs `int` compares unsigned (`1 > -1` is false); `'0' + 5` = 53. Hex literals do not sign-extend against `i64`.
- **Integer UB is neither trapped nor diagnosed** [test, S08]: overflow wraps (`INT_MAX + 1` is `INT_MIN`, `uint` 0 - 1 is 4294967295, `char` 127 + 1 is -128); division or modulo by an opaque zero traps in hardware (exit code 0xC0000094 on Windows, about 6 s, no message) and `INT_MIN / -1` traps (0xC0000095); the constants `10 / 0`, `10 % 0`, `INT_MIN / -1`, shift counts >= 32 and `1e20` or NaN to int fold silently to 1; a variable shift count follows x86 masking; a `double` outside the `int` range (or NaN) converts to `INT_MIN`. Inside `safe` the constant cases are meant to become errors (not built yet, §18).

**Verified C-style rules**
- Unsigned widening zero-extends everywhere (`let x: u8 = 200; let v: i64 = x;` is 200).
- Operands narrower than `int` promote to `int` before an operator (`u8` 250 + `u8` 10 is 260). Storing back into a narrow variable truncates.
- Comparisons with literals use the literal's real value (`i8` 100 < 200 is true). For a narrow variable against a literal above `int` range, cast the variable first (`x as i64`; P7).
- Shifts: a narrow non-literal left operand widens to a wider expected integer type (`let c: u32 = b << 24;` with `b: u8` keeps the byte). With no expected type, 8/16-bit operands promote to `int`. Inside a larger expression an `int` shift stays 32-bit, so write `(u as i64) << 24`; `i64 | ((u as int) << 24)` is wrong by design.

## 5. Statements and operators

`let x: int = 5;` `let y = 5;` (inferred `int`). `const N: int = 5;`
Ops: `+ - * / %` `== != < <= > >=` `&& || !` `& | ^ << >> ~` `?:` `??` `+= -= *= /= %= |= &= ^= <<= >>= ++ --` `&x` `p.field` `p[i]`. Ints are truthy (`if (n)`, `n && m`). Unary minus works. `x++`, `x--`, `++x`, `--x` work as statements and inside expressions: postfix yields the old value, prefix the new one [test, s15j-p]; `a[i]++` and `s.f++` store the new value. A statement `x++;` is lowered to an assignment. The `while (ptr)` and `for (; ptr;)` forms with a bare pointer as condition are not probed and look broken (invalid condition type / raw pointer passed to the branch); compare with `!= nullptr`.

> **Differs from C:** there is no `->`; use `p.field` on pointers too.

**Precedence, high to low**: unary / `as`, `* / %`, `+ -`, `<< >>`, `&`, `^`, `|`, comparisons, `&&`, `||`, `??`, `?:`; all left-associative. Casting `&&`/`||` results works for bool and int operands.

> **Differs from C:** bitwise operators bind tighter than comparisons (as in Rust): `x & m == 0` is `(x & m) == 0`. Otherwise the same as C.

Control flow: `if/else while for(let i: int = 0; i < n; i = i + 1) do{}while switch/case/default break continue return`. `return` inside loops works.
- **`for-in`**: range loops are verified [test]: `for (i in a...b)` is inclusive, `for (i in a..<b)` exclusive; bounds may be expressions; empty ranges, nesting, `break` and `continue` work; `0..3` (two dots) is not valid. `for (x in collection)` over collections is supported [author, 2026-12-07]; accepted collection types and exact semantics are pending probe P24, so check the container's `--doc-show` output before using it. An empty or reversed range runs zero times (`5...1`, `5..<1`) [test, S07]. `0...(n-1)` with `uint` n = 0 runs zero times, but with `usize` n = 0 the subtraction wraps and the loop iterates a huge range; write `0..<n` [test, S07].
- **`match` as an expression** [test]: `let m = match (v) { 1 => 10, 2 => 20, _ => 0 };`. It uses the same patterns as the statement form and the `_` arm is required (`A match expression needs a default arm`). The value must be a variable or a field, not a literal or a call: `match (2)` or `match (f(1))` gives a syntax error with the help text "store the value first". Identifier and enum patterns, and match as a call argument or inside a lambda: P8.
- **`match` (statement form)** [test]:
  ```
  match (n) {
      1 => Console.println("one"),            // arms end with ',' or a line break
      2, 3 => Console.println("two or three")  // ',' before => lists alternatives ('|' is bitwise or)
      4...9 => { Console.println("4-9") }      // inclusive range; 10..<20 is exclusive
      _ => Console.println("other")            // default; must be last
  }
  ```
  `match` is a contextual keyword (only before `(`). The value is evaluated once. Unlike `switch`, a `break` or `continue` in an arm acts on the enclosing loop [test]. An arm is one statement or a `{ }` block; `break` and `continue` are allowed as arms. Errors: an arm after `_`, `_` mixed with other patterns, an empty match. A value matching no arm with no `_` does nothing (no exhaustiveness check outside `safe`, §18) [test, S09a/b]. Use literal patterns until P8 is probed.
- **`try` / `catch` / `throw`** [test, experimental]:
  ```
  try { throw "boom"; } catch (e: char*) { Console.println(e); }
  try { f(); } catch (e: int) { } catch (e: Err) { } catch { }     // clauses are tried in order; `catch { }` last
  ```
  - `throw <expr>;` throws any value. A catch clause matches when its declared type is the thrown value's type or, for a class, one of its base classes; a clause for a base class also catches a thrown derived class (`catch (e: Animal)` takes a thrown `Dog`; clauses are still tried in order, so put the derived clause first) [test, P25]. The caught variable is a copy of the base part only (sliced): no virtual dispatch to the derived type, and the thrown object's destructor does not run. Ancestors are matched up to 8 levels, by the spelled class name. `catch { }` catches anything and must be the last clause.
  - A throw may come from any depth of calls. With no matching clause the error goes to the next enclosing `try`, in the same function or in a caller.
  - A throw inside a catch block goes to the next `try` out. `defer` actions and destructors of the scopes it leaves run, in order (LIFO), on the way out. A thrown local is moved into the error, so its destructor does not run.
  - `try` and `throw` are contextual keywords: `throw = 1` and `throw[i]` stay ordinary names, and `try` is a keyword only before `{`.
  - **Limits** [test]: the thrown value must fit in 64 bytes (larger is a compile error). Throw a typed variable or a string literal; `throw 42;` is caught as `int`. A string literal matches `catch (e: char*)`; `catch (e: string)` does NOT match a thrown string literal (it falls to the catch-all): write `char*`. A newer probe, `tests/probes/closures/try01_catch_string_type.os`, expects `catch (e: string)` to take a thrown string literal, a `char*` and a `string` variable; it has not been run here, so treat this sentence as possibly outdated until it is. `catch (e)` with no type is a parse error; use `catch { }`. Probe coverage: 9 cases pass (string, struct and int payloads, clause order, catch-all, propagation through an unmatched inner `try`, a throw inside a catch, `defer` order on unwind). `try` inside threads and a throw across an `extern` callback: P18.
  - **Uncaught throw**: a user `main` that lets a throw escape prints `error: uncaught exception (a throw had no matching catch)` to stderr, and the process exit code is 1 [test, S01b]. `main`'s return value is the exit code (`return 7;` gives exit code 7) [test, S01a]. A script with no `main` exits 0 [test, S01c]. All three observed under the JIT; AOT is not probed yet.
  - The error state (`__omni_err_flag`, `_type`, `_buf`, `_chain`) is `thread_local` in native AOT builds (`--make`), so threads can use `try` independently there [code, untested]. Under the JIT, `--target uefi` and wasm it is one plain global and `try` is not thread-safe. A throw must be caught inside the thread entry function: one that escapes it is not reported. Every call to a non-intrinsic function checks the error flag afterwards (small cost).
  - Test script: `tests/misc/try_test.os` (15 cases; expected output is in its comments).
- `switch` works on `int`, `i64`, `u8`, enum values, `(o as int)`, and `char*` with string labels; const and hex labels work; bare enum labels (`case Run:`) work; stacked empty labels work; **no fall-through**. A `break` in a case leaves the switch; `continue` directly in a case is a compile error [parser].
- `defer stmt;` runs at scope exit, LIFO.
- **Bare blocks** `{ ... }` are a statement scope like an `if` body [test]: block locals are not visible after the block (`Symbol 'y' could not be resolved`), an inner `let x` shadows the outer `x`, and `defer` and destructors run at the closing brace. A statement-level `{` is never an object literal (object literals only appear in expressions).
- **Redeclaration is an error** [test]: `let x = 1; let x = 2;` in one scope gives `Variable 'x' is already declared in this scope`. Shadowing in an inner scope, the same name in sibling scopes, repeated `for` loop variables and repeated `catch (e: T)` variables are all legal. A `let` that redeclares a parameter: P12.
- Keywords are lowercase and case-sensitive (`FN`, `FZ` are valid names).
- `xor` is a keyword: logical exclusive or, written between two operands (`a xor b`) [parser; precedence not probed]. `namespace` and `variant` are also reserved words with no working feature behind them: do not use them, as names or otherwise [parser: `parseNamespace` builds nothing].
- **Parse errors** name file, line and column with a caret [test]. After a syntax error the parser recovers and keeps going, so one mistake gives one error, not a cascade. Nothing is compiled or run when any parse error was found.

## 6. Functions

```
function add(a: int, b: int) => int { return a + b; }
function f(a: char*, n: int = 2) => void { }       // default args; no `=> R` means void
let twice = function(x: int) => int { return x * 2; };   // lambda
function id<T>(v: T) => T { return v; }            // id(x) inferred, or id<i32>(x) explicit
function add<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }  // eagerly emits add_i32, add_i64, add_f32
extern "C" fn printf(fmt: char*, ...) => int;
intrinsic fn rsqrt(x: f32) => f32 { }
```
- **Generic inference** [test]: `f(x, y)` binds type parameters from the arguments; instances are created lazily.
  - Typed variables bind their declared type; `T*` binds from `&x`; `T[N]` decays; string literals bind `char*`.
  - A bare numeric literal defaults to `int`/`double` and never overrides a type another argument fixed (`pick(a64, 5)` is `i64`).
  - Two different types for one `T` is a compile error (`'T' would be both Int32 and Int64`); cast one argument or write `pick<i64>(..)`.
  - A type parameter no argument mentions needs `f<T>(..)`. Named arguments and method calls (`obj.m(..)`) are not inferred. Explicit `f<i32>(x)` always works.
- Constrained generics infer too (`add(5, 6)`). With a module-qualified callee, or an `i64` variable mixed with a literal, write `add<i64>(..)` (P9).
- `<T extends ...>` goes **after** the function name. Multiple constrained params give a cartesian product. If any param is unconstrained, constraints are not enforced and instantiation is lazy. Uncalled generics are not type-checked.
- Named args: `f(name: "x", count: 3)`; no positional after named; variadics cannot be named.
- **Overloads** pick by param types: exact (`int`≡`i32`) beats compatible (widening, decay, nullptr, `T` to `T?`) beats coerced. Ties go to the caller's module, then first-registered. A typed variable matches exactly; a bare literal `show(5)` ties `int` and `i64` and picks `int`. Ranking is skipped with named args.
  - **[bug] BUG-012** Return-type-only overloads are accepted: the LAST declared wins and the target type is ignored. Do not write them.
- Function pointers: pass by name (the target `fn` type picks the overload); call via `arr[i](v)`, `p.fn(v)`, `(*fp)(v)`. Tables work as global, local, struct field and paren form. Module-qualified functions work as values (`apply(M.twice, 4)`). As an HTTP handler or with an overloaded name, use a local wrapper (P10).
- **Lambdas** [test]:
  - Keyword form: `let add = function(x: int) => int { return x + 1; };` (needs `function` or `fn`, an explicit `=> R` and a `{ }` body).
  - Short block form: `let f = (x: int) => int { return x + 1; };` (no keyword, typed or empty parameters, explicit `=> R`, block body); also works as a call argument: `apply((x: int) => int { return x * 2; }, 4)`. `(1 + 2) * 3` and a match arm `(1) => ...` are unaffected.
  - Expression-bodied form `(x: int) => x + 1`: only in a `let` with a declared `fn(...) => R` or `closure(...) => R` type (`let c: closure(int) => int = (x: int) => x + 1;`, capturing locals works too). Anywhere else (`let f = (x: int) => x + 1;`, or as a call argument) it is a syntax error with a poor two-error message (`Expected token type: RightParen, found 'Colon'`, then `Unexpected token 'RightParen'`); use the block form there.
  - `fn(x: int) => x + 1` is read as the function TYPE `fn(x: int) => x` followed by `+ 1`. A lambda that uses enclosing locals is a closure (below). Untyped parameters `(x) => ...` are not built.
- Varargs: only `extern "C"`. User-defined variadics are a compile error; pass a `List<T>`.
- `T&` params: `f(b)` and `f(&b)` both work, writes go through; `T*` params work.

**Closures** [test]: two callable types. `fn(T) => R` is a single code address (C callbacks, thread entries, HTTP handlers, tables). `closure(T) => R` (`closure` is a soft keyword, only before `(` in a type) is a `{code, env}` pair. A plain `fn` converts to `closure`; the reverse is a compile error: passing a `closure` to a `fn` parameter reports `A closure cannot be converted to a plain function type (fn)...` first, followed by follow-on errors (`Argument 0 type mismatch`, `Call to 'useFn(...)' failed`, and a spurious `Non-void function must return a value`). Read the first one.
- **Capture**: a nested function that uses enclosing locals captures them **by reference** (no heap). Its hidden first parameter is the environment pointer.
- **Where a capturing function may go**: it can be called, passed as an argument to a `closure(T) => R` parameter, or stored in a closure local: `let c: closure(int) => int = addk; c(3);`. A plain function can be stored the same way, `c = g;` reassigns, and `apply(c, 3)` passes the local on. Short block lambdas that capture work the same way.
- **`move(a)` closures** [code, untested]: `move(a) function f(x: int) => int { ... }` copies the enclosing locals it uses into arena `a` when the declaration runs (`a` is an `Arena*` or an `Arena` variable). The copy lives as long as the arena, so the closure may be returned from the function that made it (take the arena as a parameter) and later changes to the original variable are not seen. Nothing is allocated unless you write `move(a)`.
  ```
  function makeAdder(a: Arena*, k: int) => closure(int) => int {
      move(a) function addK(x: int) => int { return x + k; }
      return addK;
  }
  ```
  A plain capturing function still cannot be returned (`Cannot return a closure that captures variables ... by reference`). Captured variables are copied bit for bit, so a captured struct with a destructor is not destroyed twice but is not destroyed by the closure either. A `move(a)` closure cannot yet be stored in a struct field or a global (those errors remain); declare the arena so it outlives every use. Both the statement form `move(a) function name(...)` and the expression form `let c: closure(int) => int = move(a) function(x: int) => int { ... };` parse (also with an inferred `let`, or returned through a local) [code: `Parser::factor`; probe `move08_expression_form` expects 15, 25, 7; not run]. `move` is a keyword only in the shape `move ( <identifier> ) function (`; elsewhere it is an ordinary name. Probes: `tests/probes/closures/move01..08` (`move04..07`: a throw out of a closure, `try` inside one, a throw through a caller, independent environments).
- **Compile errors** [test]:
  - Escaping a capturing function: `Closure 'addk' captures variables of '...' and cannot escape it`.
  - A closure type as a struct field: `Field 'f' of 'S' cannot have a closure type` (use a plain `fn` field). A closure-typed class field has no field span yet and falls back to the class.
  - A closure global (`let g: closure(int) => int = mk;` at top level): `Global 'g' cannot hold a closure: a closure points at its creator's stack frame and cannot escape it`.
  - Returning a plain capturing function from a function with a closure return type: `Cannot return a closure that captures variables of '...' by reference`. Returning a `move(a)` closure or a non-capturing function is allowed.
- **Limits** [author]: a method's `this` cannot be captured; a nested function that calls a later-declared sibling may fail (nested functions are generated at their creation point); variadic functions cannot become closures.

## 7. Structs and classes

```
struct Res {
    name: char*;                                // field needs a type or an initializer
    n: int = 0;
    constructor(n: char*) { this.name = n; }
    ~destructor() { }                           // literally "~destructor", not "~Name"
    show() => void { }                          // method
}
let a = Res("a");              // stack; destructor at scope exit
let p: Res* = new Res("h");    delete p;
let arr: Res* = new Res[2]("z");  delete[] arr;
```
- **Differs from C++:** the destructor is spelled literally `~destructor`, not `~TypeName`; the spelling is deliberate [author].
- Literals: `Pt { x: 1, y: 2 }`, `Pt { 1, 2 }`, `Pt(1, 2)`, `new Pt(1,2)`. With a constructor, args go to it; without, they initialise fields. Unset fields keep defaults.
- **Object literals without a type name** [test]: use these for one-off grouped values instead of declaring a throwaway struct.
  ```
  let player = { name: "Bo", score: 0 };    // the compiler creates the struct type
  player.score = 10;
  ```
  - This is a normal static struct, not a JavaScript object: fields and their types are fixed, and you cannot add a field later.
  - Without a type, every field needs a name. `{ 800, 600 }` works only where the type is already known (`let c: Config = { 800, 600 };`).
  - Declare a named `struct` when the type appears in a function signature or field, or needs methods.
  - It is not a dictionary. For keys known only at run time, use `Map` or `StrMap`.
- Default ctor/dtor are inserted independently. Destructors run on all exits in reverse order, members after owner; `List<T>` destroys elements.
- Returning a local by value is a move. Copying a struct with a destructor needs `constructor(o: Buf&)`, else pass a pointer.
- `arena a { let s: Str.String(a); let n: Res* = new(a) Res("x"); }` frees at block end.
  - The parser lowers `arena a { body }` to `let __arena_a: Arena; let a: Arena* = &__arena_a; defer __arena_a.destroy(); { body }` [parser]: `a` is an ordinary `Arena*`, there is no region type and no escape check (§7 destructor scopes, S05b). `new(a) T` takes zeroed memory from the arena (64 KB blocks) and records `T`'s destructor if it has one; `destroy()` runs recorded destructors newest-first, then frees the blocks. 50 000 allocations stay stable [test, S05c].
- Raw: `CMem.malloc(sizeof(T)) as T*` (defaults do not run; the memory is not zeroed), `CMem.free(p as void*)`. Raw `malloc`/`free` are errors inside `safe` (§18).
- Generic: `struct Box<T>`, `class Box<T> : Parent<T>`. Generic methods: `name<F>(v: T, x: F) => F`.
  - **Generic classes** [test, P25, 2026-12-08]: `class Box<T> { public v: T; public constructor(x: T) { this.v = x; } }`. Create with `Box<int>(3)` or `new Box<int>(3)` (`delete p;` works), nest as `Box<Box<int>>(Box<int>(4))`. A class may be generic with a plain base (`class D<T> : Animal`), non-generic with a generic base (`class E : Parent<int>`), or generic with a generic base (`class Child<T> : Parent<T>`, parent instantiated with the same arguments); virtual calls and overrides work through all three. Each distinct argument list is a separate instance (`Box_i32`).
  - **Generic class gaps**: a dotted generic base (`M.Parent<T>`) and several bases are not supported; pointer type arguments (`Box<int*>`) are not read in a call spelling; `Pair<int, int>()` with several arguments and static fields of a generic class are untested.
- **Struct vs class** [author]: only `class` has inheritance and access modifiers (`public private protected static const constexpr mutable thread_local extern virtual override final inline noexcept explicit = default` parse [parser]). A `struct` is a simple class with all-public members; `struct D : Base` and a modifier on a struct member are errors on purpose, not bugs. `class` members default private.
- Class constructors, `new C()` and class literals `C { n: 1 }` work. Write `this.n` inside a class constructor (a bare field name is `not declared in scope`). `constructor() = default;` and `destructor() = default;` parse; `= delete` is a syntax error until P17 is probed.
- BUG-011 (fixed, patch 23 [test]): `let x: T;` applies field defaults for a class and for a struct with a constructor.
- **Inheritance** [test, probes P25, 2026-12-08]: single inheritance only, `class D : B { }`. BUG-010 (a class did not inherit base members, `d.n` gave `Type 'D' has no member 'n'`) is fixed by this work.
  - Layout: the base is embedded as element 0 (`__base`), so a `D*` converts to `B*` implicitly with the same address. Members are found on the class first, then up the base chain; methods resolve by overload, own class first.
  - Constructors: a derived constructor calls the base constructor first (default ctor implicitly). An explicit parent call passes arguments to the base ctor. Destructors run derived first, then the embedded base.
  - Access: members are `private` unless marked `public`, `private` or `protected`. `protected` through a base pointer is deliberately not enforced.
  - `struct D : Base` stays an error by design.
  - **`super`** [test, `conv/p_super`, JIT and AOT]: `super.method(args)` calls the base class's version directly (no virtual dispatch), found up the whole base chain; `super.field` reads a base field. Only meaningful inside a class that has a base.
- **Modifiers go before the member**: `public private protected override virtual static final abstract`.
```
class Shape {
    public virtual area() => int { return 0; }
    public final id() => int { return 1; }
    public abstract side() => int;          // no body
}
class Sq : Shape {
    public override area() => int { return 4; }
}
class Counter {
    public static count: int = 0;           // one shared global, "Counter.count"
    public static make() => int { return 1; }
    public bump() { count = count + 1; }    // bare name, Counter.count, this.count and obj.count all reach it
}
```
  - **Virtual dispatch** [test, P25]: a call to a `virtual` method through `this`, a base pointer or a base reference runs the override of the object's real class (vtables; a hidden vptr is added to the first class that declares a virtual method). `delete` through a base pointer runs the derived destructor first when the base destructor is virtual (virtual destructors). A class with `virtual` methods is larger by one pointer.
  - **Static members** [test, P25]: `static` before a method or a field. A static method is called `Class.method(args)` (no receiver, no `this`); calling an instance method that way is an error. A static field is one global shared by the class and its subclasses: read and write it as `Class.field`, `obj.field`, `this.field`, or the bare name inside the class's own methods; a local or parameter of the same name wins. `+=` works on it. A subclass reaches the base's static the same way; `private` and `protected` apply.
  - **Semantic checks** [test, P25]: `override` needs a virtual method with the same name and parameter count in a base; a `final` base method cannot be redeclared; `abstract` only on methods and not with `final`; constructors cannot be `virtual`, `override`, `abstract` or `final`; a non-abstract class cannot declare an abstract method or leave an inherited abstract method unimplemented; virtual-ness propagates down the chain. Override matching ignores types (name and parameter count only). Redeclaring a virtual base method without `override` is allowed and counts as an override.
  - `abstract` token [test, 6a probe printed 7]: bodyless `abstract area() => int;` parses. A class with abstract methods is declared `abstract class X`. Known warning: the empty body of an `abstract` method prints `warning: Non-void function missing return`; harmless.
  - Instantiating an abstract class (`S()`, `new S()`, `let x: S;`) is a compile error [test]. A `static` method does not implement an inherited abstract method [test].
  - **Destructor scopes** [test, S05e]: `{ let s = Res("A"); }` and the typed form `{ let s: Res = Res("B"); }` each run the destructor once, at the closing brace. Locals and `new(a)` objects inside an `arena a { }` block are destroyed at the end of the arena block (before its memory is freed), also on `return` or `continue` inside it. A pointer from `new(a)` kept in an outer variable is NOT rejected: reading it after the block returns stale data [test, S05b].
  - **Known gaps, wrong or missing today**:
    - a `private` constructor is rejected for `P()` and `new P()` (the `new` message is poor);
    - `class B : private A` / `protected A` is parsed and ignored (everything is public inheritance);
    - a virtual call does not run a by-value struct copy constructor for its arguments, and does not handle closure environments;
    - top-level objects are not destroyed after an uncaught throw.
  - **Untested**:
    - brace literals and the implicit base ctor call;
    - function-pointer fields called as methods (unchecked);
    - destruction order of top-level objects at program end: verified under the JIT with no `main`; with `main` and under AOT not yet run;
    - classes in imported modules (vtables, generics across modules).
- `trait` does not parse today [test]; use `interface`. Smart pointer library types are planned, not built.

**Operator overloading**: `can <op> (params) => ret { }` inside the struct or free-form (`Num can * (o: Num*) => int {}`; for generics spell `T` as declared). Ops: `+ - * / %` `== != < > <= >=` `& | ^ << >>` `! ~` `++ --` `+= -= *= /= %=` `[]` `[]=`. `!=` derives from `==`; unary vs binary is by param count. Pass operands as pointers (`a + &b`). `can []= (i: int, v: int)` supports `a[i] += v`. `a + b` with `b` a value needs a by-value overload `can + (o: T)`; with only `T*` overloads write `a + &b`.

### Interfaces and `can as` (v1 built 2026-12-09 [author]; verified by `conv` probes, JIT and AOT)

Two additions to the `can` family, additive to the frozen syntax (§0). Probe ids (`c`, `e`, `i`, `f`, `g`, `h`, `j`, `m`, `n`) are in `tests\probes\conv`. A beginner's walkthrough is in `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`.

**`can as T`: user-defined conversion** [test, c01-c10, e01-e06]
```
Meters can as i64 { return this.v; }              // short form, free-form
Meters can as i64 () => i64 { return this.v; }    // full form; also allowed inside the struct as `can as i64 { ... }`
let n = m as i64;                                 // explicit use
Meters can implicit as i64 { return this.v; }     // also chosen by the compiler (below)
```
- No parameters (the value is `this`); a parameter is a syntax error. The return type must equal `T`, else a type error. One hook per (type, target): a duplicate is an error, inside or outside the struct.
- Applies to values only. Pointer casts keep their meaning (a pointer source works, c09). A hook whose target is a pointer type is rejected inside `safe` (§18).
- No hook for the target: error "no conversion `can as T` is defined for it".
- `can implicit as T` is the only form the compiler picks by itself, and only for **call arguments** (not assignments, `let`, `return` or operands) [author; test, i01-i07]. It also works with explicit `as`. A plain `can as T` is never used implicitly (error). An exact overload match beats a conversion. A wrong return type is an error.
- Failure: the hook decides what it returns; there is no language feature for a failing conversion [author].

**`interface` and `can I`: promise a method list** [test, f, m, n probes; the snippet below follows the probes' shape but is not itself a probe]
```
interface Shape { area() => i64; }                // signatures only; `interface` is a soft keyword
class Circle can Shape { public r: i64; public area() => i64 { return this.r * 3; } }
Dog can Shape;                                    // free-form promise, after the type
class Sq : Base can A, B { ... }                  // base class plus several interfaces
```
- Members are signatures only: a body is a syntax error (n04). Not in v1: interface inheritance, generic interfaces, statics, default bodies.
- Works for structs and classes. Conformance is exact: method name, parameter types and return type. Inherited methods count. Errors: missing method, wrong return type, wrong parameters, duplicate promise, undeclared interface (m01-m07).
- `trait` stays as it is (untested, known defects); interfaces have their own checker [author].

**`I*`: pointer to an interface** [test, f01-f06, g, h, j]
- Only `I*` exists; there are no interface values. It is a fat pointer { object pointer, method table }; `s.area()` dispatches through the table.
- Upcast `Circle*` to `I*` is implicit when the type promises `I`, in call arguments, `let`, reassignment and `return`, from `&c`, a variable or a parameter (g, h, j01-j03). `(&c) as Shape*` always works. A type that does not promise `I` gives "does not promise interface" (f05, g03, h07). Upcast is allowed inside `safe` (j03b).
- `nullptr` converts to `I*` (`return nullptr;` too, j01). `==` and `!=` work between `I*`, `T*` and `nullptr` (h05, h06). Calling through a null `I*` is undefined, as for any null pointer today.
- Downcast `s as Circle*` is an unchecked `as` (j04b) and is rejected inside `safe` (j04).

**Known gaps** (design decisions are made; these are unbuilt or unpolished):
- Not built: interface inheritance, generic interfaces, static members, default bodies, generic bound `T can I`.
- Two overloads that each need a conversion: the first is taken silently, no ambiguity error (e05).
- Module-qualified and generic type names are not matched by the interface registry. Generic hooks and imported types were only recorded as running (e03, e04). Struct by-value parameters through `I*` are untested.
- `return null;` compiles from `I*` functions (j01b) and from plain `T*` functions (author's probe, prints the expected `1`), although `null` is otherwise only for `T?` and `let p: T* = null` is an error (§4). So `return` does not apply the rule to any pointer; this is not specific to interfaces. Whether to reject `return null;` for pointers or leave it is undecided.
- The "Type mismatch" help text prints literal `%s` (h03d, h07). After the first error, follow-on errors can appear (f05, h07, j04).

The older `override` check still matches only name and parameter count (above); the interface conformance check is stricter.

## 8. Enums

`enum Color { Red, Green }`, `enum class State { Idle }`. Enumerators are int32 and the enum type is an alias of int32; values must be integer literals (`A = 5`, `A = -1`, hex, negative auto-increment work; `1 << 2` and a `const` give "Enum values must be compile-time integers"). Auto-increment continues from the last explicit value.
- Bare members of a plain `enum` resolve (`let x: int = Run;`); qualify (`Mode.Run`) if another symbol has the name. Two plain enums may share a member name: the first registered wins unqualified, the second is reachable qualified. `enum class` always needs qualification.
- `==`, `!=`, `as int`, use as a parameter type, and `switch` all work. Enum methods: P13.

## 9. Strings

```
module Str = import "standard/1/String.os";   let s: Str.String;
s.append("abc"); s.appendChar(c); s.appendInt(n); s.appendString(&o); s.appendN(p, len);
s.cstr(); s.len; s.set("x"); s.clear(); s.truncate(n); s.startsWith(..); s.endsWith(..); s.equalsC(..); s.free();
```
`s += "x"`, `s == "x"`, `s[i]` work. `StrView` (`standard/1/StrView.os`, no alloc): `SV.view(cstr)`, `.slice(a,b)`, `.trim()`, `.indexOf(..)`, `==`, `[]`. `res.html/text/json(char*)` copy their argument: pass `s.cstr()`, then free your own String. A backtick string is usable as `char*` [test]; its exact type name is P19.
More [author]: `toInt([fallback]) toLong toDouble parseInt(&v) parseDouble(&v) isInt isNumber trim toUpper toLower replace indexOf contains substr equalsIgnoreCase isEmpty copy() clone(&out)`, `s as i32`. Never assign a `String` with `=`. `+` returns a new String [test]: `s + "x"`, `s + t`, `"x" + s`. For 3 or more parts with no literal, or any number, use a template.

## 10. Console (`module Console = import "standard/1/Console.os"`)

```
Console.println(x) / print(x) / log(x)   // char*, ints, f32/f64, bool, char, Str.String* (&s) or Str.String by value; println() = empty line
Console.println(v, 2)                    // f64 with exactly 2 decimals (0-30); otherwise up to 10 digits
Console.info/warn/error(char*)  Console.setColor(on: bool)     // warn+error go to STDERR
Console.printString / printlnString / infoString / warnString / errorString (s: Str.String*)
Console.flush()  Console.clear()  Console.pause()  Console.out() / err() => void*
let name = Console.input("Name: ");      // prompt + one line, returns a Str.String [test]; print with name.cstr() or &name
Console.readLine() => Str.String         Console.readLine(&s) / Console.input(prompt, &s) => bool     // false = end of input
Console.readInt(p) / readInt(p, lo, hi) / readLong(p) / readDouble(p) / readChar(p) / readYesNo(p)   // [author] re-ask until valid; 0/false at end of input
Console.setLogging(false)                // [code] silence print/println/info/warn/error; default on. On Android it also silences the runtime's own logcat lines
Console.isLogging()                      // [code]
Console.setCapture(true)                 // [code] keep the last 256 lines (160 bytes each) in memory for an in-app log screen; off by default, no cost when off
Console.logCount() / logLine(i) / logSerial() / logClear()   // [code] kept lines, i = 0 is the oldest; logSerial() rises by one per finished line
```
No printf-style formatting: use `println(v, n)`, a backtick template or `Str.String`.

## 11. FFI: using C libraries

**Default: import the header** [author]. Point at the header; do not retype prototypes. `extern "<header>", "<lib>" { }` (header path, library path, empty body) reads the header with libclang and emits the declarations; the body is ignored and the library is linked. This is how the standard library wraps its dependencies (§0). C and C++ headers both parse.
```
extern "windows.h", "user32.dll" { }                      // header import: prototypes from the .h, link the given lib; body ignored
```
- Header suffixes: `.h .hpp .hxx .h++ .hh .inl .ipp`.

**Library paths (both forms)**
- Library suffix: `.dll` Windows, `.so` Linux, `.dylib` macOS, `.a/.lib` static, none = platform heuristic.
- Shorthands: `extern "C"` is the C runtime (`msvcrt.dll`, `libc.so`, `libSystem.dylib`); `extern "kernel32"` is `kernel32.dll` [old-doc]. If a shorthand fails, use the full path (`"C:/Windows/System32/msvcrt.dll"`).
- Several paths in one `extern` give one entry per platform format (`.dll`, `.a`, `.so`, `.dylib`). During JIT they verify that symbols exist; during AOT the path is only used for verification at compile time, and the library may live on the system path or beside the executable [old-doc].
- Callbacks to C are plain `fn` values: a function declared at file scope, passed by name.

**Fallback: hand-written `extern`**, only when no header exists. Do not retype prototypes from documentation.
```
extern "C" fn _stricmp(a: char*, b: char*) => int;        // "C"/"C++" = linkage, not a library
extern "libc.so" fn strlen(s: char*) => u64;
extern "libc.so" let errno: int;   extern "libc.so" const EOF: int = -1;
extern "kernel32.dll" { fn Sleep(ms: u32) => void; const MAX_PATH: int = 260; }   // ';' optional
```
- Declarations may be functions (`fn`), constants (`const`) and statics (`let`/`const`). Function-pointer statics such as GLAD's `glad_glClear` are loaded only after the loader runs [old-doc]:
```
extern "dependencies/glad/gl/bin/glad_gl.dll", "dependencies/glad/gl/bin/libglad_gl.a" {
    fn gladLoadGL(loader: void*) => int;
    const glad_glClear: fn(mask: uint) => void;
}
// after glfwMakeContextCurrent(window): gladLoadGL(GetProcAddress) must succeed before glad_glClear is usable
```
- **Types must match the C signature exactly** (hand-written form only). A wrong declaration crashes at run time, not compile time.
- **Android (bionic) notes** [code]: C functions that exist only in the Windows runtime (`_fseeki64`, `_ftelli64`, `__acrt_iob_func`, `_getcwd`, `_putenv_s`) have no Android symbol and fail at link time with `undefined symbol`. Wrap them in a platform overlay (§3). On arm64 `long` and `off_t` are 64 bits, so declare them `i64`; `struct stat` offsets used by `platform/android/c/fs.os` (`st_mode` at 16, `st_size` at 48, `st_mtime` at 88) and the `dirent` layout (`d_type` at 18, `d_name` at 19) are arm64 values. Streams are not globals: use `fdopen(fd, mode)`.

**AOT linking** [old-doc; check against current engine]
- Linker flags come from the library paths (`libcurl.a` gives `-lcurl`, or `libcurl.lib` for MSVC). Defaults: `-lm -ldl -lpthread` on non-Windows; `user32 gdi32 shell32 kernel32 ntdll` `.lib` on Windows.
- Linkers are tried in order: `clang++`, `g++`, and `link` on Windows. If all fail, the error lists the available linkers and the last error.
- Non-system dynamic libraries that the program needs are copied beside the output; system libraries (`kernel32`, `user32`, `msvcrt`, `ntdll`, `/lib`, `/usr/lib`, `libc`, `libm`, `libpthread`) are not. A copy is deleted again if static resolution succeeded, or dynamic resolution or resolver creation failed.
- A symbol table (globals, functions, aliases, with types and argument lists) is written to a file during AOT, which helps verify FFI declarations. Executable permissions are set on non-Windows.

**Bundled dependencies** [code, checked against the repository 2026-12-13]: `dependencies/` holds glad, glfw, libcurl, lunasvg, miniaudio, openal-soft, quest, sqlite, stb, webp and zlib. `deps.json` lists only the native shims built per target (stb, miniaudio, glfw). `THIRD_PARTY.md` also names ffmpeg, llvm, omivideo, openssl, toolchain and vk, which are not in the repository: `llvm`, `ffmpeg`, `openssl`, `toolchain` and `vk` are git-ignored (`.gitignore`) and `omivideo` is simply absent. `THIRD_PARTY.md` does not list zlib. Std wrappers: glfw=`CGlfw`, glad/OpenGL=`COpenGL`, vk=`CVulkan`, libcurl=`CCurl`, sqlite=`CSqlite`, openssl=`CSsl`, openal=`COpenAL`, ffmpeg=`CFfmpeg`. Wrappers for stb, lunasvg, webp and miniaudio: P15.

**C++ libraries**: templates and overloaded functions in imported C++ headers work [test]. Exceptions and non-trivial classes: P16; do not promise them until probed. A public list of libraries known to work is still to be written.

**FFI is not an ecosystem by itself** [author]. Header import removes the per-library binding cost. It does not give C++ behavioural interop: headers give signatures, not semantics (vtables, exceptions, ownership across the boundary). Sharing code is the package manager's job (§19, GitHub tags; no central registry). `dependencies/` + `deps.json` is the engine's own bundled C libraries (vendoring, not resolution) and is unrelated to a project's `omni.json`.

**Native files in a package** [author, P26]: put headers and binaries under `native/` and write `extern` paths relative to the package root, e.g. `extern "native/include/mylib.h", "native/win64/mylib.dll", "native/linux64/libmylib.so" { }`. Inside a package a relative extern path is looked up next to the declaring file, then in the package root. One set of files per package: no per-platform manifest or build step. Details and size limits: §19.

## 12. Standard library (`standard/1/<File>.os`)

- T0 raw C (`standard/1/c/*.os`): CMem CString CFile CConsole CMath CTime COs CStdioExtra CThread CNet CDl CGlfw CVulkan COpenGL COpenAL CCurl CSqlite CSsl CZlib CFfmpeg CImage CFont (file names can differ: `Canvas.os` imports `c/mem.os`, `c/glfw.os`, `c/opengl.os`, `c/vulkan.os`, `c/svg.os`)
- T1: Core Mem String StringView(StrView.os) Math Random Time Arena
- T2: List Collections Map Set Queue Stack Deque PriorityQueue Algo Iter
- T3: Text Regex Json Csv Toml Yaml Xml Binary
- T4: Console IO Sys Path Fs Process Log Cli
- T5: Thread Channel Tasks(Async.os) Net Http HttpServer Ws Tls
- T6: Crypto Compress Db Uuid DateTime Config
- T7: Window Input OpenGL Vk(Vulkan.os) Canvas Image Font Audio Video Gui
- T8: Ffi Reflect Test Bench Debug
- T0 files are lowercase in `standard/1/c/` [code]: console curl dl ffmpeg file font fs glfw headless image math mem miniaudio net omvideo openal opengl os shaderc sink sqlite ssl stdio stdio_extra string svg thread time tls vulkan webp zlib (each `.os`); the capitalised names above are module aliases.
- Also in `standard/1/` but not in the tiers above [code]: `Result` (generic struct `Result<T, E>` with `Result.ok<T, E>(v)`, `Result.err<T, E>(e)`, `isOk()`, `isErr()`, `unwrap()`, `unwrapErr()`; `E` cannot be inferred, so instantiate explicitly), `Vec`, `Spatial`, `Color`, `FileIo`, `FilePicker`, `Dialogs`, `Svg`, `StdExtra`, `ListF32` / `ListI64` / `ListU32` (the author plans to merge these into `List<T>` [author]), and the `Shaders/`, `Ui/` and `platform/` folders. Use `--doc-search` (§13) for signatures.
- Benchmarks (cited in §0): harness in `benchmarks/`, run `run_bench.ps1`.

Import pattern: `module X = import "standard/1/<File>.os";` then `X.Type`, `X.fn()`; method-style calls on structs (`db.open(..)`, `srv.get(..)`). Not yet: smart pointer library types. Signatures are NOT listed here; use `--doc-show` (§13).

**Behaviour notes** (what `--doc-show` cannot tell you)
- **HttpServer**: handler is `fn(req: HS.Request*, res: HS.Response*) => void`, a local function. Register `serveStatic("/", dir)` LAST (catch-all GET). `listen(port)` blocks and returns false on bind failure: always check (it fails silently otherwise). One thread per connection, so guard shared globals with a Mutex. `Http.Response.finalUrl` leaks (small).
- **Sqlite**: always `?` binds (1-based; columns 0-based), never build SQL from user text. `step()` returns `Sql.ROW`(100)/`Sql.DONE`(101)/error: check on writes. `colText` is valid only until the next `step/reset/finalize`: copy it. Wrap a request's DB work in `db.lock()`/`db.unlock()`. Money = integer cents.
- **List<T>**: `free()` releases the buffer, not element contents.
- **Thread**: entry must be `fn(void*) => u32` (local function). `Mutex` needs `init()` before use and `free()` after.
- **Fs / String**: out-params are pointers (`&out`). The caller frees any `Str.String` it receives.

## 13. Discovering APIs

```
os --doc-show standard/1/Console.os [--kind method]          // everything in ONE file: signature, summary, line
os --doc-search standard/1/std.os mutex [--kind k] [--limit n]  // <ROOT file> then <query>: searches the whole library
os --doc-list standard/1/std.os [--kind function] [-o -]     // one-line-per-item index
os --doc <module|file> [-o f.md] [--html]    os --doc-all standard/1/std.os [--split] [--html] [-o out]
```
- `--kind`: module function method struct class enum field constant variable type(=struct/class/enum) member(=method/field). What `--all` does: P14.
- Files without `///` comments print bare declarations. Signatures may use the file's aliases (`L.List`, `Str.String`). Paths are case-insensitive on Windows.
- For the AI: to document a module, ask for `--doc-show standard/1/<File>.os`; to check a name exists, ask for `--doc-search standard/1/std.os <n>`.

**Dumping APIs to a text file** (PowerShell; `$mods` takes subpaths such as `'Canvas/Types'`):
```
$os = ".\bin\Release-windows-x86_64\Osengine.exe"
$mods = 'IO','Time'
$mods | ForEach-Object {
  "===== $_ ====="
  & $os --doc-show "standard/1/$_.os" *>&1
} | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' } | Set-Content -Encoding utf8 apis.txt
```
- `file not found` (labelled `parse error:`) means not dumped; list real names with `Get-ChildItem -Recurse -Filter *.os <library folder>`.
- `0 items` does not mean no API. Print the source; if it only has `include` lines (e.g. `Canvas.os`), dump those files.
- Dumps give signatures, not behaviour. Send the function body (`:N` is its line) or run a probe. Do not paste signatures into this guide.

## 14. Bare metal / UEFI

Intended for kernels, firmware apps and drivers; x86 only where noted. Inside `safe` regions `asm` and `volatile` are errors and `packed` is not yet checked (§18); keep bare-metal code outside `safe`.

**Build and boot** [test: boots in QEMU]. `os --target uefi --make -o out.efi file.os --run` builds a PE32+ EFI application (entry via `--entry <fn>`, no C runtime, `/nodefaultlib`, no stack probes), writes `<folder of file.os>/esp/EFI/BOOT/BOOTX64.EFI`, and with `--run` boots it in QEMU (auto-finds `C:\Program Files\qemu` and edk2 firmware; override with `--qemu <exe>` and `--ovmf <file.fd>`). `--target uefi` defaults to `-O 0`. Needs `lld-link` (`--toolchain <folder>`, `$OMNISCRIPT_TOOLCHAIN/bin`, `<exe dir>/toolchain/bin`, `C:/Program Files/LLVM/bin`, or PATH).

**Layout checks** [test]
```
offsetof(Idtr, base)                       // int, compile-time
static_assert(sizeof(Idtr) == 10, "Idtr must be 10 bytes");   // message optional
packed struct Idtr { limit: u16; base: u64; }                 // no padding: sizeof 10 (plain struct = 16)
```
`packed` is contextual (only before `struct`). It works for non-generic and generic structs (`Box<u32>` with `a: u8; b: T` is 5 bytes); unaligned field access works.

**Variable alignment** [test]
```
let PAGE: u8[4096] align(4096);        // global
function f() => int { let buf: u8[64] align(64); buf[0] = 1; return buf[0] as int; }
```
`align(N)` goes after the type and before any `=`; N is a power of two from 1 to 65536 (else a syntax error; `align(0)` gives the unhelpful `Expected token type: RightParen`). It only raises alignment and is recorded by variable NAME, so every variable with that name gets it (over-aligned, never mis-aligned). Not for struct fields or types.

**Volatile** [test: correct at run time; `-O 2` IR has `load volatile` / `store volatile`]
```
let p: volatile u32* = addr as volatile u32*;    // loads/stores through p are volatile
function vw(p: volatile u32*, v: u32) => void { p[0] = v; }   // a plain u32* argument is accepted
let VX: volatile u32 = 0;                        // plain variable: its own loads/stores are volatile
```
- In a TYPE `volatile` is valid only on pointers (`volatile u32**` = pointer to pointer to volatile). On a `let`, `volatile T` marks the variable. In a parameter, return type or non-pointer field it is a type error. `volatile let x` also works.
- Intrinsics `volatile_load_<t>(p)` / `volatile_store_<t>(p, v)` (`u8 u16 u32 u64`) must be declared first with a matching pointee: `intrinsic fn volatile_load_u32(p: u32*) => u32;` and `intrinsic fn volatile_store_u32(p: u32*, v: u32) => void;` (the `;` and `{ }` forms both work). Undeclared use gives `Callable not found`. They work on plain `u32*`.

**Serial and port I/O**: `include "standard/1/Serial.os";` gives `outb/inb/outw/inw/outl/inl`, `ioWait`, and a 16550 driver: `serialInit(COM1[, divisor])` (false = no UART), `serialWrite/serialWriteln(port, char*)`, `serialWriteByte`, `serialWriteHex(port, u64)`, `serialWriteDec(port, u64)`, `serialReadByte`, `serialTryRead(port, u8*)`. x86 and privileged code only. Not yet run on QEMU: P20.

**Interrupt and naked functions** (x86): compile, but the generated IR is unchecked (P20).
```
interrupt function isr(frame: void*) { }            // x86_intrcc, byval frame, no red zone
interrupt function fault(frame: void*, code: u64) { }   // with an error code
naked function entry() { asm("hlt"); }
```
Attributes are tied to the function NAME (every overload; not methods or generics).

**Inline asm** [test]. Intel syntax by default; `asm att(...)` selects AT&T (a literal `$` is written `$$`); non-x86 targets force AT&T.
```
asm("cli");                                                         // statement, no operands
asm("out dx, al" : : "{al}"(val), "{dx}"(port));                    // template : outputs : inputs : clobbers
let v: u8 = asm("in al, dx" : "={al}"(u8) : "{dx}"(port));          // expression: the output carries its TYPE
asm att("movl $$5, %eax" : "={eax}"(int));
asm { code: "out dx, al"; in al: val; in dx: port; clobber memory; }   // structured block
let w: u64 = asm { code: "mov $0, cr3"; out r: u64; };
```
- Sections are `template : outputs : inputs : clobbers`; `::` is an empty section. **At most one output.** `return asm(..)` and `let r: int = asm(..)` both work.
- Block entries use a colon: `in dx: port;` `out al: u8;`. `in reg: expr` means `"{reg}"`; `out reg: type` means `"={reg}"`; a string instead of a register is a raw LLVM constraint. Clobbers are `memory`, `cc` or register names.
- Always has side effects and clobbers memory. Integer inputs are zero-extended or truncated to the register width; pointers go to 64-bit registers. An unknown register, a struct input, a second output, or a block without `code:` is a compile error.
- `asm` is a keyword only in the shapes `asm ( "..."`, `asm att|intel ( "..."` and `asm { code|in|out|clobber|dialect`; elsewhere it is an ordinary name.

**Compiler failures**: after a fatal error (target machine, linker, output file, module verification) the engine is meant to print one message and exit with code 1 instead of aborting with `terminate called after throwing an instance of 'std::runtime_error'`; the code is written but not yet rebuilt (P21).

## 15. Checks and caveats

- Uncalled non-generic functions and methods are type-checked; uncalled generics are not (lazy instantiation) [test]. Decided but not implemented [author]: uncalled functions will stop being checked, so do not rely on this (P23).
- `include` vs `import` path handling is not a bug (BUG-014 closed); import rules are in §3.
- `new T(arg)` without a constructor initialises fields.
- In PowerShell test runners, `RemoteException` is just PowerShell wrapping stderr, not a crash.
- Probes that print need `module Console = import "standard/1/Console.os";`.

**Proven working: Game Boy core** (`examples/programs/gb/gb.os`, `test_gb.os` passes: loadRom, LD/LDH/ADD/CALL/RET, serial capture, frame loop reaching VBlank). It relies on: global fixed storage `let ROM: u8[2097152];` and `let HEXD: char* = "...";`; one struct with ~70 scalar fields and ~70 methods calling each other as `this.m(..)`; `let gb: Mod.GameBoy;` default-constructing from another file; `switch (int)` with hex cases; ternaries in bit expressions; `x as u8`; `!(a && b)`; `~`; `i64` fields; `char*` `==`. `import "gb.os"` resolves from the launch folder first, then from the importing file's folder (§3).

**Showcase** [author-reported, not reproduced here]: a grep clone; a browser that renders the godotengine.org homepage and runs some JS and extensive CSS through the CSS-based UI library; emulators (GB, GBC, GBA, PS1, N64); a UEFI "OS" with mouse, GUI, terminal, text editor, file explorer and window management (kernel work in progress). Only the Game Boy core above is reproduced and documented; the other projects should get entries like it (P22 covers recording how each avoids unbuilt features).

## 16. Known bugs and gaps

Bugs (details in `OMNISCRIPT_BUGS_AND_LIMITATIONS.md`):
- BUG-004/005: out-of-range literals and implicit narrowing WARN but still wrap (error vs warning undecided).
- BUG-007: int literal into `char` keeps only the first UTF-8 byte (undecided).
- BUG-010 (fixed [test, P25]): classes did not inherit base members. What is built and what remains is in §7.
- BUG-012: return-only overloads accepted.
- Open safety-related defects (no BUG ids yet; tracked in `OMNISCRIPT_SAFETY_CONTEXT.txt`): `let o: int? = null;` types `o` as `Int32` [test, S04c]; `.value` on an empty `T?` returns 0 silently [test, S04g]; no escape check for pointers to locals (§4, S10); constant UB folds silently outside `safe` (§4, S08).
- Interface diagnostics (no BUG ids yet): literal `%s` in the "Type mismatch" help text; follow-on errors after the first error (§7).
- AOT exit codes (`main`'s return value, an uncaught throw) are not probed yet; under the JIT both reach the exit code (§5).
- Linux [author, release handoff 2026-12-13]: `standard/1/c/console.os` calls the Windows `__acrt_iob_func`, so Console (and anything that imports `Core`) fails on Linux today; `standard/1/platform/linux/console.os` exists but is not picked up. Time, OS, Net, dialogs, Canvas and most native-library wrappers are Windows-only until Linux bindings are added under `platform/linux/`.
- Owning values [author, release handoff 2026-12-13]: `let other = bag;` for a struct that holds a `List` shares the inner list (double free; generated copy constructors are not built); overwriting an owning field or element leaks the old value; `List<T>` does not destroy or deep-copy owning elements; a global initialised from another list is not copied.

**In progress [author]** (these are being worked on; use the workaround meanwhile, and do not report them as new bugs):
- Templates: `` `...` `` and every `"text" + x` work. A template stored with `let` or returned is now a heap block of exact size (no cut-off, no overwrite, never freed; §4). One used inline still lives in one of 8 rotating 512-byte buffers (longer text is cut off, and the result is overwritten after a few more templates). Workaround: print it at once, store it with `let`, or copy it into a `Str.String`. Planned: a stored template becomes an owned `String`.
- Error messages: the first error is correct. Follow-on errors (`Argument count mismatch`, `Failed to generate code for argument`; 107 from three bad lines once) and the spelling `* Char` / `Int64` (source spelling is `char*` / `i64`) are known; the help text ``value.to_* Char()`` names a method that does not exist. Read the first error only. Planned: no follow-on errors for an argument that already failed; source spelling.
- Text joining: `a + b`, `s + "x"`, `"x" + s` and `"a" + x + "b"` work. Not yet: `a + b + c` of three Strings with no literal (a method or operator cannot be called on a temporary, `Cannot take a reference to expression: Call`), a `char*` variable `+` a `String`, `"x" + 1.5` and `"ok: " + true` (these, and `"n = " + 5`, are now a compile error with a hint). Workaround: a template (`` `${a}${b}${c}` ``).

Fixed (kept for reference): BUG-001, 002, 003, 006, 008, 009, 011, 013, 015.

**Not yet built (packages, §19)**: `devDependencies` are read but not resolved; no sources other than GitHub tags, `--url` archives and local folders (no central registry, no plain `git` URLs); no solver across packages (you pick each of your own dependencies' versions, and a package sees only its own direct dependencies); no per-platform native manifest or build step; Git LFS files are not downloaded.

**Not yet built**: traits, interface inheritance / generics / statics / default bodies / generic bounds (§7; interfaces and `can as` v1 are built), smart pointer library types, untyped lambda parameters `(x) => ...`, `private`/`protected` inheritance (§7), runtime safety checks (bounds, null, divide, overflow) and most of the static `safe` rules (§18). `try/catch` is experimental (§5). Ranges, `match`, `for-in` and classes are built (§5, §7).

Everything else that is unverified is in `OMNISCRIPT_OPEN_PROBES.md`.

## 17. Editor tooling (VS Code extension: language server, formatter, debugger)

One extension (plain JavaScript, `package.json` v0.6.0), language id `omniscript`, files `.os`. It drives the engine; it does not replace it. Install: `npx @vscode/vsce package`, then `code --install-extension x.vsix --force`, then Developer: Reload Window.

**Engine lookup**: setting `omniscript.enginePath`, else walk up from the workspace for `bin/Release-*/Osengine(.exe)`, else PATH. Other settings: `engineRoot`, `stdlibRoot`, `lint` (`onSave`|`off`), `autoEntry`, `engineArgs`.

**Language server** [author: tested in VS Code, works]
- Diagnostics: instant local checks (unterminated strings/comments, bracket matching, `try`/`catch`/`match` shape, `struct D : Base`, a `match` expression without `_`, division by a literal 0, a constant index outside a fixed array) on every change; engine diagnostics on save via `os --dry -o <tmp> ...` (first error per line kept).
- Classes: `class D : B` and generic bases set the base class, so members are found up the chain; methods written without `function` (with `public static virtual override final abstract` modifiers) are indexed; `arena a { }` declares `a`; `for (i in a...b)` declares `i`; short lambdas `(x: int) => int { ... }` and `(x: int) => x + 1` are understood (closure when they capture, hover says by reference).
- Hover (signature + `///` docs), signature help, completion (keywords, types, snippets, `Alias.` and `var.` members from the stdlib index and from source), go to definition, find references, rename (refused for stdlib/`standard/` targets and clashing names), document highlight, outline, workspace symbols (Ctrl+T), semantic tokens, ctrl+click on `import`/`include` paths.
- Include fragments: a file that only works inside an entry file (e.g. `uefi.os` in `main.os`) is linted by compiling the single sibling `.os` that `include`s it. Override with `// @entry <path>` in the fragment; pass flags with `// @lint-args --target uefi` in the entry file (first 40 lines).
- Code lenses above `function main(`: Run, Run with --debug, Check (`--dry`), Debug; above `efi_main`: Build UEFI and boot / Build only. Setting `omniscript.codeLens`.
- Known limits: member lookup on an unknown receiver type can over-match on rename; references do not see files that merely include the current file. The local checks are token based: pointer and array checks look at names declared in the same file only.
- **`safe` in the editor** [author]: the language server also recognises `safe;`, `safe { }` and `safe function` and applies its own approximate checks. Where they differ from the engine, §18 is authoritative.

**Formatter** [author: built and in daily use for a long time, no breakage reported]
```
os --format <files|dirs|-> [--check] [--write] [--no-parser] [--generics keep|leading|trailing] [--semicolons keep|add]
os --format-all <root.os>
```
- `-` reads stdin, writes stdout. `--check` reports only; `--write` rewrites files.
- Token-based: comments are kept verbatim, line breaks are never moved by themselves. With the parser (default) it joins line breaks inside ONE statement; any parse error means nothing is joined (layout-only). `--semicolons add` appends a missing `;` to simple statements only; there is no `remove`.
- In VS Code: Format Document (whole file, no range formatting). Settings `omniscript.formatGenerics`, `formatUseParser` (default true), `formatSemicolons` (default keep).

**Debugger** [author: verified in VS Code on `examples/programs/gb/emu.os`]
- F5, the Debug code lens, or commands `omniscript.debugAot` / `debugJit` / `lensDebug`. Debug type `omniscript`. It builds `os ... -g --make -o %TEMP%\omniscript-debug\<n>.<ts>.exe`, then runs it under `lldb-dap` (shipped in `dependencies\toolchain\llvm-mingw\bin`; override with `omniscript.debuggerPath`). The temp exe is deleted when the session ends.
- Works: breakpoints (also in `include`d files), step in/out/over, call stack, locals, `this`, globals, typed pointers, expandable structs, `Str.String` shown as text, Watch expressions, editing integer values.
- "Debug (JIT)" is the same native `-g` build as AOT; there is no in-process JIT debugging.
- Launch options: `program` (a path not ending in `.os` is debugged as a ready exe), `args`, `cwd`, `console`, `stopOnEntry`, `env`, `sourceMap`, `toolchain`, `engineArgs`, `summaries` (default true).
- Known limits: a `let` shows garbage until its line has run (hoisted allocas); hidden class fields (vtable/parent) appear as `fieldN`; global names containing a dot cannot be used in Watch (use the Globals panel or `` `target variable N64.X ``); Watch uses C rules (`this->x`, not `this.x`); generic instance names are mangled. No UEFI or Android debugging, which is expected of a language toolchain and is not counted as a gap.

## 18. `safe` regions (partly implemented; NOT a safety guarantee yet)

Opt-in checking for chosen code. Honest label: **"these bug classes are checked"**, never "memory safe". It will not cover FFI, `asm`, `volatile`, or data races. Today only some static rules exist and there are no runtime checks, so `safe` code can still crash or misbehave. Plan, open decisions and next steps: `OMNISCRIPT_SAFETY_CONTEXT.txt`.

**Syntax** [test, s12a-c]
```
safe function f(a: int) => int { return a; }   // whole function
safe { let x: u8 = 5; }                          // block
```
- `safe` is a soft keyword: it counts only directly before `{` or `function`. Elsewhere it is an ordinary name. Nesting works; a `safe` function can be called from anywhere. Code outside `safe` behaves as before.
- **Not supported yet**: `safe` on a class method, `safe <T> function` (generic prefix), a newline between `safe` and `{`, file-level `safe;`, `--safe-all`, `unchecked { }`.
- Mechanism: the parser records the source span of each `safe` construct; checks ask whether a node's span starts inside a region. A node with no span is treated as outside (the check is silently skipped, never a false error).

**Compile errors inside `safe` today** [test]. The same code outside `safe` compiles and runs [test, s14b, s15d].

| Rule | Error when | Probe |
|---|---|---|
| Narrowing | out-of-range literal wraps, or implicit narrowing, in `let`/assignment (covered sites only) | s12a-c |
| Exhaustive match | statement `match` on an enum lacks members and has no `_` (`match is not exhaustive: missing Green, Blue`) | s12d |
| Constant index | constant index outside a fixed array, read or write, including -1 | s13e |
| Raw memory | `malloc`/`calloc`/`realloc`/`free` (extern or `CMem.*`) | s14a |
| `volatile` | a `volatile` variable or pointer declaration | s14a |
| Pointer arithmetic | `p + n`, `p - n`, `p += n`, `p++`, `p--` | s15a, e, g, h |
| Pointer casts | `as T*` from any source except `null`/`nullptr`, and except an upcast to `I*` from a type that promises `I`; an `I*` downcast is rejected (§7) | s15b, s15q, j03b, j04 |
| Conversion hook to a pointer | `x as T*` that would use a `can as T*` hook | e02 |
| `asm` | any inline `asm` | s15c |

Valid constant and variable indexes in `safe` produce no error [test, s13]. `CMem.malloc` inside `safe` is not separately verified.

**Known holes in the checks above**
- Narrowing is NOT yet an error in call arguments, `return`, array elements, ternaries and struct-field initialisers; those still warn and wrap.
- `match`: bare patterns (`Red =>`) are skipped silently, range patterns do not count as covering, `switch` is not checked.

**Not checked in `safe` yet** (each is undefined or silently wrong, see §4 and §16): pointer-to-local escapes, constant `/ 0`, `% 0`, `INT_MIN / -1` and over-wide shifts, `.value` on an empty `T?`, variable-index array bounds (only the `--safety-check` lint below looks at these), null dereference (including a call through a null `I*`), divide/shift traps, integer overflow, `double` to int range, `packed`, a backtick result stored in a `char*`, an unsigned `n - 1` range bound, `List<T>` and `Str.String` bad indexes, arena-pointer escapes.

**Static lint: `--safety-check`** [code: `--help`, `IndexAccessStatement.cpp`, `SafeRanges.h`; not run, no probe ids yet]. A separate compile-time pass, independent of the `safe` rules above:
- `--safety-check` warns about likely mistakes: null checks, `match` cases and array bounds. `--safety-warnings` runs the same check, but findings inside `safe` are errors (meant for use with `--diag-json`). `--no-bounds-warnings` skips the "might be out of bounds" warnings. `--fix` is a dry run that applies the available quick fixes to your files. `--diag-json` prints each diagnostic as one JSON object per line, for tools.
- Bounds: for a fixed-size array `T[N]` it reports a constant index outside `0..N-1` (`Index 5 is out of bounds for an array of 4 elements`) and an index that might be outside. It tracks ranges through a guard such as `if (i >= n) { return; }`, the true branch of `i < n ? a[i] : 0`, counted loops, and parameter ranges settled from the callers. Only fixed-size arrays are covered; pointers, `List<T>` and `Str.String` are not.
- Quick fixes it can generate: an `if` guard around a write or statement, a `cond ? a[i] : 0` guard on a numeric read, and an index-wrap fix. What the null and `match` checks cover is not documented here yet.

**Planned, not decided or built** (details in the context file): abort protocol for failed checks (flush stdout, message, nonzero exit); runtime bounds/null/divide/shift checks; a library `Slice<T>` with checked indexing; audit mode `--safe-audit` that treats all code as `safe`, logs would-be errors and would-be runtime-check sites as warnings, and changes no code generation.

## 19. Packages (`os pkg`) [author; none probed yet: P26]

GitHub tags are the registry. A package is a repository with `src/mod.os`, the file other programs import. Shortcuts: `os pckg` = `os pkg`; `os i` / `os install` installs; `os i github:user/repo[@tag]` adds a dependency using the repo name as its alias.

**Use a package**
```
os pkg init app
os pkg add json github:alice/json@v1.2.0     // leave out @tag for the newest
os pkg install                               // download what is missing, write omni.lock.json
```
```
module Json = import "json";                 // preferred
import json                                  // also works
```
- Commit `omni.json` and `omni.lock.json`; ignore `.omni/`.
- `add`, `remove` and `update` keep the lockfile in step and edit only the dependency entries that change (comments and layout in `omni.json` stay). `install --locked` only checks that the lock matches (use it in CI).
- Name clash: `os i github:alice/chemistry` and `os i bobchem github:bob/chemistry`, then `module A = import "alice/chemistry";` and `module B = import "bob/chemistry";`.
- Downloaded files are checked against the hash in `omni.json`.

**Write and publish a library**
```
os pkg init greet --lib                      // creates src/mod.os
function answer() => int { return 42; }      // in src/mod.os
os pkg publish 0.1.0                         // tags v0.1.0 and pushes to GitHub
```
- Later: commit, then `os pkg publish` (patch), `publish minor`, `publish major` or `publish 2.0.0`. Users get it with `os pkg update greet`.
- `publish` asks before it creates the git repository, installs GitHub CLI (`gh`, via winget), signs you in or creates the public GitHub repository. `--dry-run` runs the checks and changes nothing (the repository must exist). Only publishing needs git.

**Version ranges**: `os i "github:alice/json@^1.2"` (newest 1.x from 1.2.0), `"@~1.2.0"` (newest 1.2.x). `^0.1.2` stays below `0.2.0`. The range is saved in `omni.json`; `install` keeps the chosen tag until `update`. `os pkg update` moves every ranged dependency; `os pkg update json "^2"` gives one a new range; `os pkg update json v1.4.0` (exact tag) removes the range. Ranges apply to your own dependencies only.

**Private repositories**: if GitHub answers "not found" for a repository you can see, `os` asks the GitHub CLI to fetch it with your sign-in. Install `gh`, run `gh auth login` once. `os` never reads or stores a token. In CI set `GH_TOKEN`.

**Native headers and libraries**: see §11. Limits: 50 MB download, 200 MB unpacked. Commit the binaries (check `.gitignore`).

| Command | Does |
|---|---|
| `init [name] [--lib]` | new program or library |
| `add <alias> --path <folder>` | use a local folder |
| `add <alias> github:user/repo[@tag]` | use a GitHub tag |
| `add <alias> --url <https .tar.gz>` | use any archive |
| `remove <alias>` (alias `rm`) | drop a dependency |
| `update [alias] [tag or range]` | no alias = every ranged one; a range such as `"^2"` = new range |
| `install [--locked]` | fetch and lock; `--locked` only checks the lock |
| `tree` (alias `list`) | show dependencies |
| `publish [version]` | bump, tag, push |

**Not supported yet**: see §16 (Not yet built, packages).