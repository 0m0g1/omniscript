<!-- C:\dev\omniscript\omniscript\docs\OMNISCRIPT_PACKAGE_MANAGER_HANDOFF.md -->
# OmniScript package manager: planning handoff (v16, 2026-12-10)

## 0. Rules for every chat
- **Keep this file current.** When a decision, file location, patch, test result or open question changes, update this file in the same reply, bump the version, add a log line.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`) and pastes output.
- Mark things VERIFIED only after pasted output shows it. "Read from source" means read, not run. Say UNCONFIRMED when unsure.
- Put a file path comment at the top of delivered files. Repo root: `C:\dev\omniscript\omniscript`.
- Status now: **P2 (`os pkg init|add|remove|tree|install`, local path deps only) WRITTEN v16: new `include/omniscript/PkgCli.h`, `src/PkgCli.cpp` (premake globs `src/**.cpp`, rerun premake5), 2-line hook + include in `Engine.cpp` `parseArguments`; compiled with -Wall -Wextra and run end-to-end on Linux with the real PackageManifest/BuildCache/Sha256 (all cases pass); NOT yet built in the real project (Engine.cpp hunk not compiled).** Earlier: **P0 probes run by the author (v15, jit): 13 of 15 PASS** (pk01-04, 07-15; negatives show the intended messages, incl. ambiguity, strict visibility, duplicate name@version, walk stops at root). **pk05 and pk06 FAILED** (`import { x } from json2`, `import * from json2`): the lexer only emits the `from` keyword before a string literal; before a bare name it is an Identifier. Fix written (v15, `ParseModulesAndImports.cpp`, `eatFrom` accepts an identifier spelled `from`), NOT yet rebuilt or rerun. P0a manual test (omni.json edit invalidates cache) still not reported. P0c was syntax-checked and unit-tested on Linux against stub headers (14 cases pass, see below). P0a: `src/Modules/PackageManifest.cpp` (`findManifest`). P0b: `src/Parser/ParseModulesAndImports.cpp`. No other package-manager code written.

## 1. Files to upload in a new chat
Always: this file, `OMNISCRIPT_SYNTAX_GUIDE.md` (§3 imports, §11 FFI, §13 docs matter here).
Read so far (re-upload if changed): `ParseModulesAndImports.cpp`, `ModuleAndImportStatements.{cpp,h}`, `ModuleResolver.cpp`, `PackageManifest.cpp`, `BuildCache.{h,cpp}`, `Engine.cpp`, `Engine.h`, `Http.os`, `Fs.os`, `standard/1/Compress.os`, `Application.cpp`, `main.cpp`.
Read in earlier chats but NOT in this one (needed to write the P0 patch): `ModuleResolver.h`, `ModuleSource.h` (ModuleRequest), `PackageManifest.h`, `ModuleId.h`, `Lockfile.h`, `Sha256.h`.
Still needed:
| Topic | Files |
|---|---|
| P0 | the headers above; one existing probe from `docs\examples\probes\` (for the `EXPECT-*` header style) |
| P2 CLI | the `runFormatCli` source file and header (precedent for `runPkgCli`); the real binary name (`os`, `osengine`, `omniscript`? the docs use all three) |
| P3 network | the build script that generates the Makefile (premake5.lua or similar) and `dependencies/deps.json`: does the C++ engine link libcurl and zlib? UNCONFIRMED |
Note: `Config` lives in `EngineConfigs.h`, not `Engine.h`. Not needed: the `pkg` hook runs before `Config` exists.

## 2. What exists today (read from source, not run)
**Manifest `omni.json`** (JSONC). `readManifestFile` / `findManifest` (walks up from the entry file's folder; nullopt + empty error = script mode; nullopt + error = broken manifest).
- Fields: `name` (required), `version`, `edition` (default "1"), `main` (default `src/main.os`), `dependencies`, `devDependencies`. `root` = manifest folder. Unknown keys are ignored silently (good for forward compatibility).
- **`main` default is applied inside `readManifestFile` (`if (m.main.empty()) m.main = "src/main.os"`), so a set `main` and a defaulted one cannot be told apart afterwards.**
- Dependency value: a version string, or an object `{package, version, path | url | git, integrity}`. Only one of path/url/git. `url` requires `integrity`. Alias must be non-empty and contain no `.`.
- Kinds: `Registry` (default), `Path`, `Url`, `Git`.

**Resolver** (`ModuleResolver.cpp`). Source order: **Std, Path, Package, Dependency**.
- `PathSource`: only when `req.isPath`. Candidates: cwd, then importer dir and every ancestor of it; if the name has no extension, `<candidate>.os` is also tried. A dotted string like `"json2.parser"` has an extension (`.parser`), so no `.os` is appended. Id = `{"path", "", canonical path}`.
- `PackageSource`: only non-path. `<manifest.name>.rest` -> `<root>/src/rest.os` or `.../rest/mod.os`.
- `DependencySource`: only non-path. `alias.rest` -> `<root>/<dep.location>/src/<rest>.os` or `.../rest/mod.os`; bare `alias` -> `mod`. Only `Path` deps work. `lock_` stored but unused. Id `{package-or-alias, "path", rest}`.
- **Both `PackageSource` and `DependencySource` are built once from the ROOT manifest.** They never look at who the importer is. A file inside a dependency sees the root project's dependencies, and cannot see its own.
- `Sha256` + `hashContent` give `sha256-<hex>` per resolved module (`contentHash`), unused for verification.
- `ModuleResolver::global()` fallback looks for the manifest from the toolchain root; `Engine::configureModules` passes the right one (entry-file based) in normal runs.

**Import** (`ImportModule::express`): `isPath = isPathImport || pathLooksLikeFile` (`/`, `\` or ends in `.os`); loaded modules keyed by `ModuleId::registryKey()`, so one package under two ids loads twice. If the file declares several `module`s, one is picked by name (`moduleName` last component, case-insensitive), otherwise the file must declare exactly one. A file with no `module` is wrapped implicitly (named by alias, else the filename stem). `alias` + `importedAliases` together are already supported in `express`: the module is named by the alias AND the selected names are bound bare.

**Parser** (`ParseModulesAndImports.cpp`), isPath per form:
| Form | isPathImport | Dependency reachable today |
|---|---|---|
| `import a.b as X;` (unquoted) | false | yes |
| `import "a.b" as X;` (quoted, no `/`, no `.os`) | false | yes. **But PathSource is skipped too: `import "helpers" as H;` does NOT find a local helpers.os** |
| `import { A } from a.b;` | false | yes |
| `import { A } from "a";` / `import * from "a";` | true | no |
| `import { A } from "a" as X;` | true | no (the `as X` after a selective import already parses) |
| `module X = import "a";` | true | no |
| `module X = import { A } from "a";` | **syntax error today**: the branch accepts exactly one string literal | n/a |
| nested `module X = import "..."` inside a `module {}` body | reads the file with `readFile(path)` at parse time; file paths only | no |
- Top-level `module X = import "p"` builds `ImportModule(moduleName=X, alias=X, {}, p)`: it prefers a module named X in the file, else the single declared module.
- Std: `import std.console;` / `import "std/console"` / `import "standard/1/Console.os"` all reach `StdSource`.

**BuildCache** (`BuildCache.cpp`): `.oscache` next to the nearest `omni.json`. Records every file the resolver reads (`record`) and every candidate searched and missing (`recordMissing`). **`omni.json` is never recorded**: `findManifest` reads it directly, and `configureModules` runs AFTER `cache.load()` in `runImpl`. So a cached JIT/AOT build stays valid when only `omni.json` changes, e.g. a dependency alias re-pointed from `../json2-a` to `../json2-b`: the old recorded files are unchanged and still exist. UNCONFIRMED (read, reasoned, not run): needs a probe. This reverses the v2 "low risk" call. Fix is small: `BuildCache::global().record(<manifest path>)` for every manifest read, later also the lockfile and dependency manifests.

**Lockfile** (`Lockfile.h` only): `omni.lock.json`, `lockVersion`, `packages` map `name@version` -> `{name, version, source, integrity, dependencies[]}`. **No `Lockfile.cpp` exists (author confirmed): `read`/`write` are written from scratch.** `configureModules` always passes `std::nullopt` as the lock.

**Engine / CLI** (`Engine.cpp`): `parseArguments` is `noexcept` and intercepts `--format`/`--format-all` first (`std::exit(runFormatCli(...))`); `--setup` is handled in the option loop then `std::exit(code)`. Hook for `os pkg ...`: before `Config config;`, `if (argc > 1 && std::string_view(argv[1]) == "pkg") std::exit(runPkgCli(argc, argv));`. Once a source file is given, everything after belongs to the script, so `os main.os pkg` is unaffected. A script literally named `pkg` (no extension) would be shadowed; acceptable.

**Compress.os** (not run): has `gunzip` (first member, CRC and size checked), `inflateRaw` (pure OmniScript, `maxOut` cap), zlib `deflate`/`inflate`, `crc32`/`adler32`. Has NO tar reader and NO zip container reader. Everything in memory, bit-by-bit decoder (slow).

**Http.os** (not run): libcurl through `standard/1/c/curl.os`. `get/post/request/requestEx` fill a `Response` (status, body, headers, finalUrl, error). Follows redirects (needed for GitHub archive links), 30 s timeout, binary-safe body via `appendN`, whole response in memory, no size cap, no progress, no file output, no certificate options. Whether the C++ engine itself links libcurl is UNCONFIRMED.

**Fs.os** (not run): **Win32 only** (`GetFileAttributesA`, `FindFirstFileA`, ...; header says "PLATFORM: Win32"). A package tool written in .os would be Windows-only today. The C++ tool uses `std::filesystem`, which the engine already uses everywhere.

**Syntax guide / other**
- `extern "<header>", "<lib>" { }`: libclang reads the header, the library is linked, not compiled. Paths are launch-dir relative, so a package cannot name its own native files yet (gap 11).
- `dependencies/` + `deps.json` = the engine's own vendored C libraries. Keep it separate from the package system.
- `--doc-all` / `--doc-show` work on any root `.os` file: usable for package docs.
- The guide says imports resolve from the launch dir; `PathSource` actually tries cwd, then importer dir and ancestors. Guide may be outdated.

## 3. Gaps found
1. Registry, url and git kinds parse but never resolve.
2. Dependency's own `omni.json` never read: no transitive deps, `ModuleId.version` is just `"path"`.
3. Lockfile never loaded or written; integrity never checked.
4. No CLI to create/add/install/update packages.
5. `devDependencies` parsed, never used.
6. `PackageSource`/`DependencySource` ignore `main`; `main` default can't be told from explicit.
7. Same package under two aliases gets different ids -> loaded twice.
8. No version solving.
9. Two versions of one package: `registryKey()` includes version, untested.
10. No tar/zip reader.
11. A package cannot name its own native header/lib files.
12. Quoted imports (`from "x"`, `module X = import "x"`) never reach dependencies; the user wants these forms to work.
13. **`omni.json` (and later the lockfile) not recorded in BuildCache: stale cached builds possible.** UNCONFIRMED.
14. **Package/Dependency sources bound to the root manifest only: no per-package visibility, a dependency cannot import its own dependencies or itself by name.**
15. **`PathSource` walks importer ancestors, so a file inside a package can silently pick up a file from the parent project.** Needs a decision (stop the walk at the package root?).
16. **Bare quoted name without alias (`import "helpers" as H;`) skips `PathSource`, but `module H = import "helpers";` uses it.** Inconsistent.
17. `module X = import { ... } from "..."` is a syntax error today.
18. Fs.os is Win32 only (affects only a future .os rewrite of the tool).

## 4. Decisions
**Agreed by author**
- Per-project is the default. Imports resolve only from the project (`.omni/packages/` plus path deps). Nothing is ever resolved from a global location.
- Sharing packages with other people is a near-term goal.
- **No dependency on git.** Packages come from archive downloads (GitHub/GitLab tarballs and plain urls). Plain `git:` optional, later.
- **Integrity = hash over the extracted files** (sorted by relative path, hashing path + content), not the archive bytes. Line endings: raw bytes, no normalisation (UNCONFIRMED, decide when writing it).
- `Lockfile.cpp` is written as part of P1.
- **(v6) Import syntax: the author wants `module X = import { parse, ... } from "json2.os";`. `module` is a synonym of `import`, not tied to a module-declaring file: `module X = import ...` means the same as `import ... as X`.**

- **(v7) `module X = import { parse } from "json2"` binds BOTH `X.parse` and bare `parse`** (keep today's `ImportModule` behaviour). `import * from "json2"` is also allowed after `module X =`.
- **(v7, refined v8) Quoted names (with or without alias) try, in order: local file (`PathSource`), then package, then dependency.** A local file always wins over package/dependency. Fixes gap 16. **Std names are reserved: anything starting with `std` or `standard` (`std.x`, `"std/x"`, `"standard/1/X.os"`) goes to std only and is never looked up as a local file.** So a local file cannot shadow std, and bare `"console"` is never std.
- **(v7) Two folders claiming the same `name@version` = a clear error** that names both folders and says one must be removed or fixed (e.g. one package installed twice from different places).
- **(v7, v8) The root project's entry file is the file passed to the engine.** Manifest `main` is NOT used to choose an entry for running.
- **(v8) Strict visibility: yes.** Each file resolves package/dependency names through the `omni.json` of the package that owns it. A dependency's `path` is relative to that dependency's folder. Cycles = error.
- **(v8) `PathSource` ancestor walk stops at the owning package's root** (gap 15 closed). Files inside a package only search inside that package; the cwd candidate does not apply to them.
- **(v8) Import entry of a package = `src/mod.os`, always** (bare `import "json2"` / `import json2`). A package's `main` field is ignored for imports, so `mainExplicit` is dropped. `src/mod.os` is just the conventional library entry file (like Rust's `lib.rs` or Node's `index.js`): the file that loads when someone imports the package by its bare name. Other files are reached by path (`"json2/parser.os"`). Resolver already does this today (bare alias -> `mod`).
- **(v8) Treated as agreed unless the author objects:** real `name`/`version` in `ModuleId`; transitive path deps relative to the dependency folder.

**Proposed by Claude, awaiting author's yes**
- **(v6, replaces the v5 "stop forcing isPathImport" fix)** Do not touch `isPathImport`. Instead: (a) the parser's `module X = import ...` delegates to `parseModuleImport()` and then sets the alias, so every import form works after `module X =`; (b) `DependencySource` also accepts quoted/path requests, AFTER `PathSource` fails (a local file always wins). That leaves existing scripts untouched.
- Quoted-name mapping for dependencies: strip a trailing `.os`; split at the first `/` or `\`; first segment = alias, the rest = module path. `"json2"` and `"json2.os"` -> the package entry; `"json2/parser.os"` -> `src/parser.os`. Unquoted dotted names keep working as today.
- `ModuleId.version` for path deps = the dependency's real manifest `version`, `"path"` only when empty. `ModuleId.package` = the dependency manifest's `name`, not the alias. Two folders claiming the same `name@version` = error.
- Strict visibility: a package sees only its own direct dependencies and itself, found via the manifest that owns `importerFile`. A dependency's `path` is relative to that dependency's folder. Cycles = error.
- Record every manifest read in BuildCache.
- No registry server at first. Publishing = push to GitHub/GitLab and tag `vMAJOR.MINOR.PATCH`. Use: `os pkg add github:alice/json2@v1.2.0`.
- Source order: path -> github:/url: archives (hash required) -> plain `git:` (optional) -> static index repo (`omniscript-index`) with `os pkg search` -> ranges -> real registry only if needed.
- Download cache: skip in v1; reinstall = from lockfile, verifying sha256.
- Versions: exact pins in v1; `os pkg update` bumps. Ranges and solver later.
- CLI: `os pkg init|add|install|tree` as plain C++ in the engine (Fs.os is Win32-only, Http.os needs curl; the C++ tool uses std::filesystem). Engine self-update is a separate later updater. Rewriting in .os only after the C++ version works.
- Names: namespaced dotted package names (`alice.json2`); alias stays short with no dot; `std*` reserved.
- Security: lockfile hash checked on every install; no install/build scripts. Extraction: reject `..` and absolute paths, skip symlinks, strip top-level folder, size cap.

**Open (need author)**
1. Native/FFI deps: Claude proposes v1 = pure-OmniScript packages only (later stages).
2. Archive format for v1: tar.gz first (GitHub serves it) (later stages).
P0 has no open questions left.

## 5. Stages (UNCONFIRMED plan)
- **P0 Finish path deps + import syntax**: parser delegation for `module X = import ...`; `DependencySource`/`PackageSource` per importer package and quoted names; real name/version in `ModuleId`; ancestor walk stops at package root; BuildCache records manifests. (No `mainExplicit`: dropped in v8.) Files: ParseModulesAndImports.cpp, ModuleResolver.cpp, PackageManifest.{h,cpp}, Engine.cpp (record manifest).
- **P1 Lockfile**: `Lockfile::read/write`, load in `configureModules`, verify `contentHash` against `integrity`, record the lockfile in BuildCache.
- **P2 CLI skeleton**: `os pkg init`, `add --path`, `install`, `tree`; needs a JSON writer for `omni.json`.
- **P3 github:/url: archives**: download, verify, extract tar.gz, install into `.omni/packages/`, lock commit + hash.
- **P4 plain git:** (optional). **P5 static index + `os pkg search`.** **P6 ranges + solver, then registry if needed.**
**P0 is worked in sub-steps (v9), one per chat or reply, so only a few files are uploaded each time. Patches are small edits to the author's files (str_replace-style hunks or a patched copy), not whole-file rewrites.**
- **P0a BuildCache records manifests** (gap 13). **PATCH DELIVERED v10, UNVERIFIED:** in `findManifest`, `BuildCache::global().record(<omni.json>)` when found and `recordMissing(<candidate>)` for each folder walked without one; plus `#include <omniscript/BuildCache.h>`. `Engine.cpp` needs NO change: `cache.load()` runs before `configureModules`, but the manifest is recorded before `store()`, so the next `load()` checks it. Test: see §6. Files: `BuildCache.{h,cpp}`, `Engine.cpp` (only the `configureModules`/`runImpl` area), `PackageManifest.cpp`. Smallest, independent. Probe: omni.json edit invalidates the cache.
- **P0b Parser: `module X = import ...` delegates to `parseModuleImport()` then sets the alias** (gap 17). **PATCH DELIVERED v11, UNVERIFIED** (only `ParseModulesAndImports.cpp`; `Parser.h` and `ModuleAndImportStatements.{h,cpp}` unchanged): (1) top-level `module X = import <any form>`: `parseModuleImport()` parses it, then `alias = X`; if the target was a quoted path (`moduleName` empty) it sets `moduleName = X` and `isPathImport = true`, exactly what the old code did, so `module X = import "p"` behaves as before. Errors: `module X = import ... as Y` (alias twice), `module X = import "a.h"` (header). Span now starts at `module`. (2) **Semicolon optional**: `parseModuleImport()` now ends with `expectSemicolonOrNewLine()` for ALL import forms (was a strict `;` except bare `.h` imports), so `import a.b` without `;` also parses now. Nested `module X = import "f"` inside a module body also uses it. Not changed: the nested form still reads the file at parse time and takes only a quoted file path. Known limit (read, not run): `module X = import * from "f"` where f declares NO module is flattened by `ImportModule::express`, so `X.` is not bound (works when f declares a module). `expectSemicolonOrNewLine` source not read; its newline rule is UNCONFIRMED. Files: `ParseModulesAndImports.cpp` only (plus `ModuleAndImportStatements.{cpp,h}` if the alias must be set there). Probe: the new syntax forms.
- **P0c Resolver: PATCH DELIVERED v13, built only against stubs.** What it does: (1) `ModuleRequest.quoted` (set in `ImportModule::express` as `isPathImport || moduleName.empty()`), `ResolvedModule.packageRoot`. (2) `PackageIndex` (in `ModuleResolver.h`): nearest omni.json above the IMPORTING file, cached per folder; falls back to the root manifest when none is above. Package and Dependency sources use it, so a package sees only itself and its own direct dependencies (strict visibility; a dependency cannot see the app's deps). (3) `resolve()` rules: std names (`std`, `std.x`, `std/x`, `standard/..`) go to std only; path-shaped strings (`./`, `../`, absolute, drive letter) go to the file only; unquoted dotted names: own package then dependencies; other quoted names: package/dependency first (name normalised: strip `.os`, `/` and `\` become `.`), then local file, BOTH matching (different files) = error asking for `./name.os`. Plain `import "helpers"` now finds a local file (gap 16 closed). (4) `PathSource`: inside a package no cwd candidate, ancestor walk ends at the package root (gap 15). (5) Dependency identity: `ModuleId{real name, version}` read from the dependency's own omni.json via new `readManifestInDir()`; no manifest there => alias/`package`, version `"path"`. Own package without version => `"0"`. (6) Same `name@version` from two different folders = error (`ModuleResolver::claimPackage`). (7) Own package entry: `import app` -> `src/mod.os` (new). (8) `ImportModule::express` shows `found.error` when set. Unit test (stub headers, Linux): dotted dep entry/sub, own package, std, ambiguous `"json2.os"`, `"json2/parser.os"`, `"./json2.os"`, `"helpers"`, `../` above package, walk stops at root, `"std.os"` stays reserved, dependency importing itself, dependency cannot see app deps, duplicate name@version: all pass. NOT tested: Windows paths, the real engine, the cache, `--watch`. Known limits: a file imported by quoted path and also by package name loads twice (ids differ); `devDependencies` are not resolved yet; lockfile not checked (P1).
- **(old P0c plan, kept for reference)** per-package visibility, quoted names (order: path, package, dependency; `std*` reserved), real name/version in `ModuleId`, ancestor walk stops at the package root, duplicate `name@version` error (gaps 7, 12, 14, 15, 16). Files: `ModuleResolver.{h,cpp}`, `ModuleSource.h`, `ModuleId.h`, `PackageManifest.{h,cpp}`. Largest; may itself be split (c1 PathSource + std reservation, c2 per-package sources + ids).
- **P0d Probes: WRITTEN v14, NOT RUN.** Folder `docs\examples\probes\pkg\` (zip `probes_pkg.zip`): `app/` (omni.json `probeapp@1.0.0`, deps json2, other, bad, dupe; probes `src/pk01..pk15_*.os`; fixtures `util.os`, `helpers.os`, `json2.os` have NO `// PROBE:` header), `libs/json2-a` (acme.json@2.1.0), `libs/dupe` (acme.json@2.1.0 again), `libs/other` (acme.other, imports its own helper), `libs/bad` (imports json2 it did not declare), `outside.os`. Positive (EXIT 0 + OUT): pk01 dotted dep, pk02 dep submodule, pk03 own package, pk04 quoted dep `"json2/parser.os"`, pk05 `module J = import { version } from json2`, pk06 `import * from json2`, pk07 no semicolons, pk08 `import "helpers" as H`, pk09 `"./json2.os"` is the local file, pk11 dependency imports its own name, pk14 `"../../outside.os"`. Negative (EXPECT-EXIT 1, message only in a `// NOTE:` line, NOT checked): pk10 ambiguity, pk12 strict visibility, pk13 duplicate name@version, pk15 walk stops at package root. ASSUMPTIONS to confirm: the runner (`run_regressions.ps1`, not seen) runs each `.os` with a `// PROBE:` header and ignores fixtures; a compile error gives exit code 1; the probes run from any cwd.
Each stage gets probes in `docs\examples\probes\pkg\` (same `EXPECT-*` header style). P0 probes must cover: the new syntax; local file wins over a dependency; `"json2"`, `"json2.os"`, `"json2/parser.os"`; transitive path dep; omni.json edit invalidates the cache; same package under two aliases loads once; two folders claiming one `name@version`.

## 6. Next action
1. Author: apply `ParseModulesAndImports.cpp` (pk05/pk06 fix), add `include/omniscript/PkgCli.h` + `src/PkgCli.cpp`, patch `Engine.cpp`, rerun premake5, rebuild, rerun `.\run_probes.ps1 -Path .\pkg -ShowOutput` (expect 15/15), run the P0a manual test, then try `os pkg init demo`, `os pkg add`, `os pkg tree`, `os pkg install` in a scratch folder and paste output.
2. `os pkg` behaviour (v16): `init [name]` writes omni.json (+ src/main.os if missing; refuses if omni.json exists); `add <alias> --path <folder> [--package n]` (alias = identifier, not std; path stored relative to the manifest folder with `/`; refuses duplicates, missing folder, self; warns when the target has no src/ or omni.json); `remove|rm <alias>`; `tree|list` (ASCII tree; marks `(*)` repeats, MISSING, CYCLE, CONFLICT same name@version in two folders, unsupported kinds); `install` = same walk, prints a summary, exit 1 if problems (no download, no lockfile yet). Every manifest rewrite saves `omni.json.bak` first; comments and unknown fields are NOT kept (a note is printed when comments existed). devDependencies are kept but not shown/resolved. Exit codes 0 ok, 1 failure, 2 usage.
3. **P1 lockfile** (files now available: `Lockfile.h`, `Sha256.h`): needs `Lockfile.cpp` (read/write, JSON writer shared with PkgCli), `omni.lock.json` written by `os pkg install`, verified in `DependencySource` (integrity of path deps = hash of the package's files). Next after the author's results.
4. **P3 github:/url: archives** needs: confirm libcurl/zlib are linkable from the engine (premake links only LLVM/pthread/quadmath; `standard/` wraps curl as .os), or shell out to `curl`/`tar`.
5. Known small gaps: `devDependencies` not resolved; `omni.json` rewrite loses comments.

## Log
- v1 (2026-12-09): created from resolver, manifest, engine, module headers, syntax guide.
- v2: ImportModule/BuildCache findings, Compress.os findings, author decisions, proposals. No code changed.
- v3: git not assumed; hash over extracted files; Lockfile.cpp confirmed missing; CLI hook point found. No code changed.
- v4: syntax guide read; import examples corrected; native-library proposal corrected; gaps 11/12. No code changed.
- v5: import parser and ImportModule::express read; proposed forcing-isPath fix. No code changed.
- v6 (2026-12-09): re-read parser, resolver, manifest, ImportModule, BuildCache, Engine, Http.os, Fs.os. New: author wants `module X = import {..} from "json2.os"`; quoted `"json2.os"` is a file path and never reaches dependencies; v5 isPath fix withdrawn in favour of letting DependencySource accept quoted names after PathSource; omni.json not recorded in BuildCache (cache finding reversed); Package/Dependency sources bound to root manifest; `main` default not distinguishable; Fs.os Win32-only; Http.os details. No code changed.
- v7 (2026-12-09): author answered v6 open items: keep both `X.parse` and bare `parse`, `import *` allowed after `module X =`; quoted names try files, then std, package, dependency; same `name@version` in two folders = clear error; root entry comes from the engine. Gap-15 (ancestor walk) and strict visibility explained, awaiting yes/no. No code changed.
- v8 (2026-12-09): author decided: stop ancestor walk at package root; strict visibility; entry for the root is the file passed to the engine; dropped `mainExplicit`, package import entry is always `src/mod.os`; std names reserved so local files cannot shadow std. P0 fully specified, ready for the patch. No code changed.
- v9 (2026-12-09): P0 split into sub-steps P0a-P0d so each chat needs only a few files; next action = P0a. No code changed.
- v10 (2026-12-09): P0a patch written (PackageManifest.cpp `findManifest` records omni.json / missing candidates in BuildCache). Engine.cpp read: unchanged. Not built, not tested.
- v11 (2026-12-09): P0b patch written (`ParseModulesAndImports.cpp`): `module X = import <any form>` delegates to `parseModuleImport()`; semicolon optional for all imports and the nested module import. Not built, not tested.
- v12 (2026-12-09): P0c files read (ModuleResolver.{h,cpp}, ModuleSource.h, ModuleId.h, PackageManifest.h), probe format learned. Author questioned "local file first"; recommendation A/B/C recorded in section 6, awaiting decision. No code changed.
- v13 (2026-12-09): P0c written. Files changed: ModuleSource.h, ModuleResolver.{h,cpp}, PackageManifest.{h,cpp}, ModuleAndImportStatements.cpp (2 small hunks). Unit-tested against stubs only.
- v14 (2026-12-09): author reports no compile errors for P0a-P0c. P0d probes written (15 probes + fixtures). Nothing run yet.
- v15 (2026-12-10): probe run: 13/15 pass; pk05/pk06 failed because lexer gives `from` as Identifier before a bare name; parser fix written. Not rebuilt.
- v16 (2026-12-10): P2 written (PkgCli.{h,cpp}, Engine.cpp hook). Tested on Linux with real manifest/cache code. premake5.lua read: files = src/**.cpp, C++23, links LLVM + pthread + quadmath; no curl/zlib linked.
