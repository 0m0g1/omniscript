<!-- C:\dev\omniscript\omniscript\docs\OMNISCRIPT_PACKAGE_MANAGER_HANDOFF.md -->
# OmniScript package manager handoff (v32, 2026-12-10)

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
| `src/Parser/ParseFunctions.cpp` | `extern` parsing; `resolvePackagePath` |
| `docs/examples/probes/pkg/` | probes pk01-pk15 (`run_probes.ps1 -Path .\pkg -ShowOutput`) |

## Design decisions
- Preferred syntax `module X = import "name"`; `import name` stays (JS homage). Tool output suggests the former. `module X = import {..} from "json2"` binds `X.parse` and `parse`.
- Resolution: `std`/`standard` names are reserved; `./`, `../`, absolute = file only; unquoted = own package, then dependencies; other quoted = package/dependency, else local file, and both matching is an error.
- Strict visibility: a package sees itself and its direct dependencies. File search stops at the package root. Package entry is `src/mod.os` (`main` ignored).
- Two folders with one `name@version` = error, except two downloaded ones (later ones get `+2`).
- Quoted `"owner/repo"` resolves to that GitHub dependency. This and the clash rule: written, not run.
- Per-project only: downloads go to `<project>/.omni/packages/<hash32>/`. No registry server; publishing = pushing a git tag. git needed only for `publish`.
- `publish` offers (y/N each) to `git init`, install `gh` (winget), sign in and create a public repo. No tokens handled by `os`.
- Path deps: hash = omni.json + src/** + native/** (CRLF as LF, binaries as is), checked only by `install --locked`. Url deps: hash = all unpacked files, checked on every load. No install scripts.
- Native files ship inside the package (`native/` by convention); relative `extern` paths resolve from the declaring file, then the package root.
- Downloaded packages need a top-level `omni.json` and cannot use path deps.

## Commands
Aliases: `os pckg`; `os i`/`os install` (with a spec = add; `add github:...` may omit the alias). Written, not run.
`init [name] [--lib]`, `add <alias> --path|--url|github:user/repo[@tag]`, `remove`, `update <alias> [tag]`, `install [--locked]`, `tree`, `publish [patch|minor|major|x.y.z] [--dry-run]`

## Status
**Verified on Windows:** `init`, `add --path`, `remove`, `tree`, `install`, running a path dependency, cache invalidation on omni.json change, lockfile write and `--locked`, zlib + libcurl build, https download, `publish 0.1.0` with `gh` install, sign-in and repo creation (github.com/0m0g1/greet), patch `publish`, `add github:...@tag`, url dependency loading and running, `update` with no tag, `init --lib` with import, probes pk01-pk15 (15/15).

**Written, not verified on Windows:** `publish` minor/major and its `git init` step, quieter missing-repo message, `add` with no tag.

## Next
1. Author: build, test a package with a native header + DLL (`C:\dev\pkgtest\cadd`). First run: path resolution worked; module files rejected the header block, fix written.
2. Then version ranges, private repos.

## Known gaps
- `devDependencies` not resolved; registry and plain git sources unsupported; no version ranges or solver.
- Native: no per-platform manifest or build step; an absolute static-library path containing "mac"/"win" may be misclassified in header blocks.
- `add`/`remove`/`update` rewrite `omni.json` and drop comments (`.bak` saved); `publish` keeps them.
- A file imported both by path and by package name loads twice.
- `module X = import * from "f"` does not bind `X.` if `f` declares no module.
- Private GitHub repos unsupported.