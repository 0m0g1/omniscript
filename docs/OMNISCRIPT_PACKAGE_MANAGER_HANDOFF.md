<!-- C:\dev\omniscript\omniscript\docs\OMNISCRIPT_PACKAGE_MANAGER_HANDOFF.md -->
# OmniScript package manager: planning handoff (v8, 2026-12-09)

## 0. Rules for every chat
- **Keep this file current.** When a decision, file location, patch, test result or open question changes, update this file in the same reply, bump the version, add a log line.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`) and pastes output.
- Mark things VERIFIED only after pasted output shows it. "Read from source" means read, not run. Say UNCONFIRMED when unsure.
- Put a file path comment at the top of delivered files. Repo root: `C:\dev\omniscript\omniscript`.
- Status now: PLANNING ONLY. No package-manager code has been written in this effort.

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
Each stage gets probes in `docs\examples\probes\pkg\` (same `EXPECT-*` header style). P0 probes must cover: the new syntax; local file wins over a dependency; `"json2"`, `"json2.os"`, `"json2/parser.os"`; transitive path dep; omni.json edit invalidates the cache; same package under two aliases loads once; two folders claiming one `name@version`.

## 6. Next action
1. Author uploads: `ModuleResolver.h`, `ModuleSource.h`, `PackageManifest.h`, `ModuleId.h`, one probe from `docs\examples\probes\`, plus current `ParseModulesAndImports.cpp`, `ModuleAndImportStatements.{cpp,h}`, `ModuleResolver.cpp`, `PackageManifest.cpp`, `Engine.cpp`, `BuildCache.{h,cpp}` if changed since last read. (`Lockfile.h`, `Sha256.h` are P1.)
2. Claude writes the P0 patch + probes. Author builds and pastes output.

## Log
- v1 (2026-12-09): created from resolver, manifest, engine, module headers, syntax guide.
- v2: ImportModule/BuildCache findings, Compress.os findings, author decisions, proposals. No code changed.
- v3: git not assumed; hash over extracted files; Lockfile.cpp confirmed missing; CLI hook point found. No code changed.
- v4: syntax guide read; import examples corrected; native-library proposal corrected; gaps 11/12. No code changed.
- v5: import parser and ImportModule::express read; proposed forcing-isPath fix. No code changed.
- v6 (2026-12-09): re-read parser, resolver, manifest, ImportModule, BuildCache, Engine, Http.os, Fs.os. New: author wants `module X = import {..} from "json2.os"`; quoted `"json2.os"` is a file path and never reaches dependencies; v5 isPath fix withdrawn in favour of letting DependencySource accept quoted names after PathSource; omni.json not recorded in BuildCache (cache finding reversed); Package/Dependency sources bound to root manifest; `main` default not distinguishable; Fs.os Win32-only; Http.os details. No code changed.
- v7 (2026-12-09): author answered v6 open items: keep both `X.parse` and bare `parse`, `import *` allowed after `module X =`; quoted names try files, then std, package, dependency; same `name@version` in two folders = clear error; root entry comes from the engine. Gap-15 (ancestor walk) and strict visibility explained, awaiting yes/no. No code changed.
- v8 (2026-12-09): author decided: stop ancestor walk at package root; strict visibility; entry for the root is the file passed to the engine; dropped `mainExplicit`, package import entry is always `src/mod.os`; std names reserved so local files cannot shadow std. P0 fully specified, ready for the patch. No code changed.
