<!-- C:\dev\omniscript\omniscript\docs\OMNISCRIPT_PACKAGE_MANAGER_HANDOFF.md -->
# OmniScript package manager handoff (v25, 2026-12-10)

## Rules
- Keep this file current and SHORT: edit in place, no history log; bump the version.
- Claude can't build or run OmniScript on Windows. The author builds and pastes output.
- "Verified" only with pasted output. Put a path comment at the top of delivered files.
- Repo `C:\dev\omniscript\omniscript`; exe `bin\Release-windows-x86_64\Osengine.exe` (`os` in docs).
- Build: `premake5 gmake` then `make config=release -j7`. User docs: `docs\PACKAGES.md`.

## Files
| File | Holds |
|---|---|
| `src/PkgCli.cpp`, `include/omniscript/PkgCli.h` | `os pkg` commands (hooked in `Engine.cpp parseArguments`) |
| `src/PkgFetch.cpp`, `include/omniscript/PkgFetch.h` | https (libcurl), tar.gz (zlib), store, tree hash |
| `src/Modules/ModuleResolver.cpp` (+ `.h`) | import resolution |
| `src/Modules/PackageManifest.cpp` | `omni.json` (JSONC) reader |
| `src/Modules/Lockfile.cpp` | `omni.lock.json` read/write |
| `src/Parser/ParseModulesAndImports.cpp` | import syntax |
| `premake5.lua`, `scripts/get_zlib.ps1` | zlib static lib in `dependencies/zlib`; libcurl DLL from `dependencies/libcurl/lib/dll-release-x64` |
| `docs/examples/probes/pkg/` | probes pk01-pk15 (`run_probes.ps1 -Path .\pkg -ShowOutput`) |

## Design decisions
- Preferred syntax `module X = import "name"`; `import name` stays (JS homage). Tool output suggests the former. `module X = import {..} from "json2"` binds `X.parse` and `parse`.
- Resolution: `std`/`standard` names are reserved; `./`, `../`, absolute = file only; unquoted = own package, then dependencies; other quoted = package/dependency, else local file, and both matching is an error.
- Strict visibility: a package sees itself and its direct dependencies. File search stops at the package root. Package entry is `src/mod.os` (`main` ignored).
- Two folders with one `name@version` = error.
- Per-project only: downloads go to `<project>/.omni/packages/<hash32>/`. No registry server; publishing = pushing a git tag. git needed only for `publish`.
- Path deps: hash = omni.json + src/** (CRLF as LF), checked only by `install --locked`. Url deps: hash = all unpacked files, checked on every load. No install scripts.
- Downloaded packages need a top-level `omni.json` and cannot use path deps.

## Commands
`init [name] [--lib]`, `add <alias> --path|--url|github:user/repo[@tag]`, `remove`, `update <alias> [tag]`, `install [--locked]`, `tree`, `publish [patch|minor|major|x.y.z] [--dry-run]`

## Status
**Verified on Windows:** `init`, `add --path`, `remove`, `tree`, `install`, running a path dependency, cache invalidation on omni.json change, lockfile write and `--locked`, zlib + libcurl build, https download.

**Written, not verified on Windows:** url dependency loading in ModuleResolver (never compiled), `github:`, `update`, `publish`, `init --lib` (its `mod.os` import untested), pk05/pk06 `from` parser fix (probes not rerun since 13/15).

## Next
1. Author: build, rerun probes (expect 15/15), publish a test library to GitHub, add it from an app, then `update`.
2. Fix what that shows.

## Known gaps
- `devDependencies` not resolved; registry and plain git sources unsupported; no version ranges or solver.
- Packages are pure OmniScript: no way to ship native header/lib files.
- `add`/`remove`/`update` rewrite `omni.json` and drop comments (`.bak` saved); `publish` keeps them.
- A file imported both by path and by package name loads twice.
- `module X = import * from "f"` does not bind `X.` if `f` declares no module.
- Private GitHub repos unsupported.
