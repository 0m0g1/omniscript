# OmniScript package manager: planning handoff (v1, 2026-12-09)

## 0. Rules for every chat
- **Keep this file current.** When a decision, file location, patch, test result or open question changes, update this file in the same reply, bump the version, add a log line.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`) and pastes output.
- Mark things VERIFIED only after pasted output shows it. Say UNCONFIRMED when unsure.
- Put a file path comment at the top of delivered files. Repo root: `C:\dev\omniscript\omniscript`.
- Status now: PLANNING ONLY. No package-manager code has been written in this effort.

## 1. Files to upload in a new chat
Always: this file, `OMNISCRIPT_SYNTAX_GUIDE.md`.
Already read this chat (re-upload if changed): `src/Modules/ModuleResolver.cpp`, `src/Modules/PackageManifest.cpp`, `src/Engine.cpp`, `include/omniscript/Modules/{ModuleId,ModuleResolver,ModuleSource,PackageManifest,Sha256,Lockfile}.h`.
Still needed, by topic:
| Topic | Files |
|---|---|
| Lockfile read/write | `src/Modules/Lockfile.cpp` (does it exist? UNCONFIRMED) |
| Import statement | the `ImportModule::express` file (calls `ModuleResolver::global()`) |
| Build cache | `BuildCache.h/.cpp` |
| Network (url/registry) | which std module to use: `Http.os`, `Compress.os`, `Fs.os`, `Process.os` |
| CLI subcommands | `main.cpp` / driver, `Toolchain/Toolchain.h` (`--setup` is the precedent) |

## 2. What exists today (read from source, not run)
**Manifest `omni.json`** (JSONC: comments, trailing commas, BOM ok). `readManifestFile` / `findManifest` (walks up from the entry file's folder; nullopt + empty error = script mode; nullopt + error = broken manifest, reported by `configureModules` in Engine.cpp).
- Fields: `name` (required), `version`, `edition` (default "1"), `main` (default `src/main.os`), `dependencies`, `devDependencies`. `root` = manifest folder.
- Dependency value: a version string, or an object `{package, version, path | url | git, integrity}`. Only one of path/url/git. `url` requires `integrity`. Alias must be non-empty and contain no `.`.
- Kinds: `Registry` (default), `Path`, `Url`, `Git`.

**Resolver** (`ModuleResolver`). Source order in the constructor: **Std, Path, Package, Dependency** (the header comment says path first; the code is the truth).
- `StdSource`: `std.x.y`, `std/x`, `standard/<ed>/x`; picks the latest edition on disk unless one is explicit; platform overlays first.
- `PathSource`: `import "./x.os"`; cwd, then importer dir and every ancestor, then `.os` appended.
- `PackageSource`: `<manifest.name>.util` -> `<root>/src/util.os` or `src/util/mod.os`.
- `DependencySource`: `alias.rest` -> `<root>/<dep.location>/src/<rest>.os` or `.../rest/mod.os`; bare `alias` -> `mod`. **Only `Path` deps work**; others push "not supported yet". `lock_` is stored but unused. TODO in code: read the dependency's own `omni.json` for real name/version and verify integrity through the lock.
- Module identity: `ModuleId{package, version, modulePath}`; path deps get `version = "path"`; `registryKey()` rewrites to identifiers; cycle detection by `toString()`.
- `Sha256` + `hashContent` give `sha256-<hex>` for every resolved module (`contentHash`), currently unused for verification.
- `--watch` records resolved files via `OMNISCRIPT_DEPS_FILE`.

**Lockfile** (`Lockfile.h` only): `omni.lock.json`, `lockVersion`, `packages` map `name@version` -> `{name, version, source, integrity, dependencies[]}`; `read`/`write` declared. Implementation not seen. `configureModules` always passes `std::nullopt` as the lock.

**Engine**: no package subcommands (`os add`, `os install`). Options are flags only; `--setup <android|linux>` is the one "install tools" precedent. Build cache key (`cacheSettings`) does not include the manifest or lockfile (UNCONFIRMED risk: changing a dependency location may not invalidate).

**Syntax guide says**: FFI is "not an ecosystem"; `dependencies/` + `deps.json` is vendoring, not resolution. Dotted `import std.console;` is described there as a literal path, but the resolver handles dotted names: UNCONFIRMED which one the parser does today.

## 3. Gaps found while reading
1. Registry, url and git kinds parse but never resolve.
2. Dependency's own `omni.json` is never read: no transitive deps, no real name/version, `ModuleId.version` is just `"path"`.
3. Lockfile never loaded or written; integrity never checked.
4. No CLI to create/add/install/update packages.
5. `devDependencies` parsed, never used.
6. `PackageSource` ignores `main`.
7. Same package reachable under two aliases gets different ids (alias vs package name) -> may load twice.
8. Cache invalidation for manifest/lock changes (see above).
9. No version solving (semver ranges are plain strings).
10. Two copies of one package at different versions: `registryKey()` includes the version, so possible, but untested.

## 4. Decisions needed (author) , none made yet
1. **Scope of v1**: path + git + url only (no registry server), or a registry from the start? Proposal: path first (finish it), then url+integrity, then git, registry last.
2. **Where packages live**: per-project `.omni/packages/` (like node_modules), or a global cache `~/.omni/cache/<name>@<ver>/` with the project pointing at it? Proposal: global cache + lockfile, nothing copied into the project.
3. **Version resolution**: exact pins only (simple, no solver) vs semver ranges with a solver. Proposal: ranges in `omni.json`, lockfile always exact, simple "highest satisfying, one version per package" first; conflict = error naming both.
4. **CLI shape**: `os pkg init|add|remove|install|update|tree|publish`, or separate `osp` tool written in OmniScript (fits "everything is a .os file")? Network and unzip needs `Http`, `Compress`, `Fs` from std.
5. **Package layout**: `src/` + `mod.os` (already assumed), `main`, `omni.json` of the dependency authoritative for name/version.
6. **Naming**: dotted package names (`acme.json`) vs alias rule (no `.` in alias). Keep alias vs package distinction?
7. **Std vs packages**: std stays reserved and unshadowable (already so).
8. **Integrity**: sha256 of what exactly: the archive, or a hash over the sorted source files? Needed for url deps and the lockfile.
9. **Native/FFI deps**: can a package ship `extern` headers and libs? How do `dependencies/` and `deps.json` relate to the new system?
10. **Security**: running build scripts: none in v1 (proposal).

## 5. Proposed stages (UNCONFIRMED plan, to be agreed)
- **P0 Finish path deps**: read dependency `omni.json`, real name/version in `ModuleId`, transitive path deps, de-dupe by canonical id, cache key includes manifest. Files: ModuleResolver.cpp, PackageManifest.cpp, Engine.cpp, BuildCache.
- **P1 Lockfile**: implement `Lockfile::read/write` (reuse the JSONC reader, sorted output), load in `configureModules`, verify `contentHash` against `integrity`.
- **P2 CLI skeleton**: `os pkg init`, `add --path`, `tree`; writes `omni.json` (needs a JSON writer).
- **P3 Url/git sources**: download to the global cache, verify integrity, unpack.
- **P4 Version ranges + solver.**
- **P5 Registry + publish.**
Each stage gets probes in `docs\examples\probes\pkg\` (same `EXPECT-*` header style as the other probes).

## 6. Next action
1. Author answers section 4 (at least 1, 2, 3, 4).
2. Upload the "still needed" files from section 1 (Lockfile.cpp if it exists, ImportModule::express, BuildCache).
3. Then write P0 patch + probes.

## Log
- v1 (2026-12-09): created from ModuleResolver, PackageManifest, Engine, Modules headers and the syntax guide. No code changed. Gaps and decisions listed.
