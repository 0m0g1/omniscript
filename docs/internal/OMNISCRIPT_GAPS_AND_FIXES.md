# OmniScript: gaps and fixes (to-do list)

Last updated 2026-12-13. Consolidated from the syntax guide (§15 to §18), `OMNISCRIPT_BUGS_AND_LIMITATIONS.md`, `OMNISCRIPT_RELEASE_HANDOFF.md` and a source audit done the same day. Nothing here was run: items marked **(verify)** need a build or probe run before you trust them.

Order inside each section is rough priority. `[x]` = already done.

## A. Blocks the v0.0.1 release

- [ ] **Linux: Console fails.** `standard/1/c/console.os` calls the Windows `__acrt_iob_func`. `standard/1/platform/linux/console.os` exists but the resolver does not pick it up. Importing `List` pulls Windows-only DLL paths in through `Core` (glfw, glad, curl, openal, openssl, sqlite) even when unused, which fails the run.
- [ ] **Linux: the rest of the standard library.** Windows-only today: Time and Random seeding (`c/time.os`), OS calls (`c/os.os`, `_putenv_s`, `_getcwd`, `_chdir`, ...), Net (`ws2_32`, `bcrypt`), dialogs (`shell32`, `ole32`, `comdlg32`), Canvas (`opengl32`, `glfw3`, `vulkan-1`), lunasvg, stb, shaderc. Add bindings under `platform/linux/`, or an explicit "unsupported" stub.
- [ ] **Linux: building the engine.** `premake5.lua` probably lacks `-lquadmath -lxml2`. Include case mismatches remain: `GenericInstantiator.h` vs the file `Genericinstantiator.h`, and `Backends/llvm/` vs the folder's case on disk.
- [ ] **Confirm on Windows** the delivered but unconfirmed files: `IRGeneratorCodegen.cpp`, `IRGeneratorAccess.cpp`, `IRGenControlFlow.cpp`, `IRGenerator.h` (copy on field/element store and on return). Re-run the a/b/c list test and roll back if it fails. The attempted generic-field fix did not work. Check the `omniscript_pch.h` Linux `#if`/`#endif` fix was applied.
- [ ] **Ownership gaps.** `let other = bag;` shares the inner list (double free; needs generated copy constructors for structs and classes with owning fields). Overwriting an owning field or element leaks the old value. `List<T>` does not destroy or deep-copy owning elements (test `List<Str.String>`). Globals initialised from another list are not copied. Test `List<T>` where `T` has no `==`.
- [ ] **Class gaps.** A private constructor is rejected, `: private B` is ignored, and a bare `area()` call inside a method skips virtual dispatch.
- [ ] **Print every type:** enums, structs and lists.
- [ ] **Run by hand:** beginner projects #3, #4, #6, #9 (`docs/internal/OMNISCRIPT_TESTING_PROJECTS.md`) and probes B1 to B12 (template overwrite and truncation, silent crashes, out-of-bounds, error cascades).
- [ ] **Release packaging.** Build the installer with 0.0.1, test a tagged download on a clean machine, then replace the "planned" line in the README Install section with the link.
- [ ] **Agreed v0.0.1 features** (handoff): `int[]` as a growable `List<int>` (`int[3]` stays fixed), `[]` and `[1,2,3]` literals, auto-import of `List`, `can []` on `List`, a self-cleaning dictionary with `ages["Bo"] = 20` and copied string keys. For v0.0.2: inferred `let a = [];`, `Map<int> = { "Bo": 20 }` literals, merge `ListI64`/`ListF32`/`ListU32` into `List<T>` (update `Canvas.os` and `Canvas/Pen2D.os`, delete the three files), `obj + list` as prepend.

## B. Compiler bugs and silent footguns

- [ ] **BUG-012:** return-type-only overloads are accepted and the last declared wins.
- [ ] **`.value` on an empty `T?` returns 0** (S04g). Decide: trap, or require a `match`/`??`.
- [ ] **`let o: int? = null;` types `o` as `Int32`** (S04c): `Method '<null>.valueOr' not found`.
- [ ] **BUG-004 / 005 / 007 decisions.** Narrowing and out-of-range literals warn and wrap outside `safe` (error inside `safe` at covered sites only). An int literal into `char` keeps only the first UTF-8 byte.
- [ ] **Templates.** Inline use still goes through 8 rotating 512-byte buffers (cut-off, overwrite). A template stored with `let` or returned is a heap block that is never freed. Make a stored template an owned `String`.
- [ ] **Text joining gaps.** `a + b + c` of three `Str.String` values (`Cannot take a reference to expression: Call`); a `char*` variable `+` a `String`.
- [ ] **`catch (e: string)` vs a thrown string literal.** Guide §5 says it does not match; probe `tests/probes/closures/try01_catch_string_type.os` expects it to. **(verify)** and fix whichever is wrong.
- [ ] **`move(a)` closures** cannot yet be stored in a struct field or a global. A closure-typed class field has no field span.
- [ ] **`try` and threads.** The error state is `thread_local` only in native AOT builds; it is a plain global under the JIT, UEFI and wasm. A throw that escapes a thread entry is not reported. A throw across an `extern` callback is untested (P18).
- [ ] **AOT exit codes** (`main`'s return value, an uncaught throw) are not probed.
- [ ] **Fatal errors** (target machine, linker, output file, module verification) should print one message and exit 1 instead of `terminate called after throwing an instance of 'std::runtime_error'`. Written, not rebuilt (P21).
- [ ] **Unchecked code.** Uncalled generic bodies are never checked (LIM-007). Decided but not implemented: uncalled non-generic functions will stop being checked (P23).
- [ ] **LIM-005** user-defined variadics rejected. **LIM-006** enum values must be integer literals (`1 << 2` and `A = K` fail). **LIM-008** no forward call without a prototype (intended?).
- [ ] **`align(N)`** is recorded by variable name, so every variable with that name is over-aligned. Not available for struct fields.
- [ ] **Bare metal.** `interrupt` and `naked` functions compile but the IR is unchecked; Serial has not been run on QEMU (P20). `packed` is not checked inside `safe`.
- [ ] **Error messages.** Follow-on errors after the first (107 from three bad lines once); `* Char` and `Int64` instead of `char*` and `i64`; the help text ``value.to_* Char()`` names a method that does not exist; a literal `%s` in the "Type mismatch" help text; `align(0)` gives `Expected token type: RightParen`; BUG-013's message names no symbol.

## C. Not built yet

- [ ] Traits. Interface inheritance, generics, statics, default bodies and generic bounds. Untyped lambda parameters `(x) => ...`. `private` / `protected` inheritance. Smart pointer library types. Lambda forms are inconsistent (the expression-bodied one only works in a typed `let`).
- [ ] **`safe`.** Not supported on class methods, `safe <T> function`, a newline between `safe` and `{`, file-level `safe;`, `--safe-all`, `unchecked { }`. Missing checks: pointer-to-local escape, constant `/ 0` and over-wide shifts, null dereference, variable-index bounds (only the `--safety-check` lint looks at fixed arrays), integer overflow, `double` to int range, arena-pointer escape. Narrowing is not yet an error in call arguments, `return`, array elements, ternaries and field initialisers. `match`: bare patterns are skipped, range patterns do not count as covering, `switch` is not checked.
- [ ] **Runtime checks:** bounds, null, divide, shift. Planned: abort protocol, `Slice<T>`, `--safe-audit` mode.
- [ ] **Packages.** `devDependencies` are read but not resolved; no solver across packages; no sources besides GitHub tags, `--url` archives and local folders (no plain `git` URLs); Git LFS files are not downloaded; no per-platform native manifest. None of it has been probed (P26).

## D. Options and tooling

- [ ] **Twelve options are accepted and do nothing** (no consumer in `src/`): `--gc`, `--heap-size`, `--stack-size`, `--enable-lto`, `--enable-pgo`, `--enable-inlining`, `--enable-tail-calls`, `--enable-ubsan`, `--enable-msan`, `--enable-tsan`, `--enable-parallel-gc`, `--enable-concurrent-gc`. `--safety <level>` is only stored as an IR constant. Wire each up or remove it from `--help`. **(verify)** with a grep before deleting.
- [ ] **`--safety-check` lint.** Document what the null and `match` checks cover, add probes, and consider a preview or backup mode for `--fix`, which rewrites your source files.
- [ ] **`--target-os`, `--target-arch`, `--target-triple`** vs `--target`: do they behave the same (P3)?
- [ ] **VS Code extension source is not in the repository** (`/omniscript-language-server` is git-ignored). Guide §17 and the README point to it, so either add it or say where to get it.
- [ ] **Build docs.** `buildinstructions.md` and `gettingstarted.md` say `premake5.exe` and `make.exe` ship in `tools/scripts/`; they are not in the repository. Document the LLVM version and C++ compiler (the TODO in `buildinstructions.md`): `.gitattributes` tracks `libLLVM-20.dll`, while the Linux build used LLVM 23, so say which versions are supported.
- [ ] `run_regressions.ps1` is cited in the guide but does not exist. Restore it or drop the reference.

## E. Docs and repository hygiene

- [ ] Run `python tools/scripts/fix-mangled-paths.py`, then review `git diff`. It repairs 54 places in 27 files where a bad search-and-replace put an extra `tools` folder in front of the words "scripts", "installer" and "resources". One of them made `tools/installer/build-installer.ps1` call ISCC with a path that does not exist.
- [ ] Stop tracking scratch files (the new `.gitignore` entries only affect untracked files): `git rm -r --cached build t6.ll t6_user.txt benchmarks/*.exe benchmarks/bench_fib.manifest.res`.
- [ ] Recreate `docs/OMNISCRIPT_OPEN_PROBES.md`, or drop the `P<n>` ids. The guide cites P1 to P26 and the file does not exist.
- [ ] **THIRD_PARTY.md** TODO rows: `omivideo`, `quest`, `toolchain` (license and provenance); versions for ffmpeg, glad, openssl; add `zlib`; copy each upstream license file into `dependencies/<name>/`.
- [ ] **`benchmarks/bench_results.csv`** shows `AOT:build-failed` for every row and `JIT:WRONG` for nbody. Regenerate it or delete it before quoting any figure. Guide §0 quotes a 1.20x AOT geomean [author]; keep it consistent with a fresh run.
- [ ] **Older guides** in `docs/guide/` (`syntax.md`, `strings.md`, `optionals.md`, `datatypes.md`, `functions.md`, `classesandstructs.md`, `controlflow.md`, `operations.md`, `overview.md`, `intro.md`, `gettingstarted.md`, `ffi.md`, `externalbindings.md`, `ui-guide.md`, about 3,500 lines) are not linked and not audited. Their examples use `printf` externs instead of `Console`. Rewrite, link, or delete.
- [ ] `docs/compiler/api/*.markdown` call the language "OmniScript++ (OS)". Check the naming.
- [ ] After you confirm the `{ }` object-literal fix on Windows, tag that guide section `[test]`.
- [ ] Optional: `import` tries the launch folder before the importing file's folder, so a same-named file in the launch folder shadows the one next to the importer. Importer-first matches C++ `#include "..."` and Node.

## Done in this pass (2026-12-13)

- [x] Syntax guide brought in line with the source (§2, §3, §4, §5, §6, §11, §12, §15 to §18, §19, header).
- [x] README rewritten: Install, docs table, known issues, performance, contributing, license; no TODOs left.
- [x] Version set to 0.0.1 in `Engine.h`, the installer scripts, README and docs.
- [x] Bug list statuses reconciled (BUG-003/006/008/009/010/011/013 fixed, LIM-003 done); changelog entry added.
- [x] Testing-projects row B9 corrected; `.gitignore` extended.
- [x] `tools/scripts/fix-mangled-paths.py` written and tested on a clone (54 fixes, second run changes nothing).