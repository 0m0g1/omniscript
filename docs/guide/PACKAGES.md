<!-- C:\dev\omniscript\omniscript\docs\guide\PACKAGES.md -->
# OmniScript packages

## Quick start: write a library, share it, use it
Author, in an empty folder (`os pkg init --lib` creates `src/mod.os`, the file other programs import):

    os pkg init greet --lib
    function answer() => int { return 42; }      // put this in src/mod.os
    os pkg publish 0.1.0                         // tags v0.1.0 and pushes it to GitHub

Anyone, in their own project:

    os pkg init app
    os i github:you/greet                        // `os i` adds and downloads; the repo name is the alias

    // src/main.os
    module Console = import "standard/1/Console.os";
    module Greet = import "greet";
    function main() => int {
        Console.println(Greet.answer());
        return 0;
    }

    os src/main.os

Ship a fix with `os pkg publish`, a feature with `publish minor`, a breaking change with `publish major`.
Users get it with `os pkg update greet`. Nothing else is needed: GitHub tags are the registry.

## Use a package
    os pkg init app
    os pkg add json github:alice/json@v1.2.0     # leave out @tag for the newest
    os pkg install                               # download what is missing, write omni.lock.json

    module Json = import "json";                 // preferred
    import json                                  // also works, the JS homage

Commit `omni.json` and `omni.lock.json`; ignore `.omni/`.

`add`, `remove` and `update` keep `omni.lock.json` in step with `omni.json`, and they edit only the dependency
entries that change: your comments and layout in `omni.json` stay. `install --locked` checks that the lockfile
matches (use it in CI).

A GitHub dependency can also be imported by `"owner/repo"`, which is useful when names clash:

    os i github:alice/chemistry
    os i bobchem github:bob/chemistry
    module A = import "alice/chemistry";
    module B = import "bob/chemistry";

## Private repositories
If GitHub answers "not found" for a repository you can see (a private one), `os` asks the GitHub CLI to fetch it
with your own sign-in. Install `gh` (https://cli.github.com) and run `gh auth login` once; nothing else changes:

    os i github:my-company/tools

`os` never reads or stores a token. In CI, set `GH_TOKEN` and `gh` uses it. Teammates need access to the
repository and `gh` signed in; downloaded files are still checked against the hash in `omni.json`.

## Version ranges
    os i "github:alice/json@^1.2"      # newest 1.x from 1.2.0 up
    os i "github:alice/json@~1.2.0"    # newest 1.2.x
    os pkg update                      # move every ranged dependency to the newest tag in its range

`^0.1.2` stays below `0.2.0`. The range is saved in `omni.json`; `install` keeps the tag already chosen until you
run `update`. `os pkg update json "^2"` moves one dependency to a new range; naming an exact tag
(`os pkg update json v1.4.0`) removes the range. Ranges apply to your own dependencies only:
there is no solver that merges the ranges of different packages.

## Publish a package
First time, in an empty folder:

    os pkg init mylib --lib
    os pkg publish 0.1.0

`publish` asks before it creates the git repository, installs GitHub CLI (`gh`, via winget),
signs you in or creates the public GitHub repository. You can also do those steps yourself.

Later: commit your changes, then `os pkg publish` (patch), `publish minor`, `publish major` or `publish 2.0.0`.
`--dry-run` runs the checks and changes nothing (it needs the repository to exist). Only publishing needs git.

## Native headers and libraries
Put them in the package (by convention under `native/`) and write paths relative to the package root:

    extern "native/include/mylib.h", "native/win64/mylib.dll", "native/linux64/libmylib.so" { }

Inside a package, a relative extern path is looked up next to the declaring file, then in the package root.
Commit the binaries (check `.gitignore`; Git LFS files are not downloaded). Limits: 50 MB download, 200 MB unpacked.

## Commands
Shortcuts: `os pckg` = `os pkg`. `os i` or `os install` installs. `os i github:user/repo[@tag]` adds, using the repo name as alias.

| Command | Does |
|---|---|
| `init [name] [--lib]` | new program or library |
| `add <alias> --path <folder>` | use a local folder |
| `add <alias> github:user/repo[@tag]` | use a GitHub tag |
| `add <alias> --url <https .tar.gz>` | use any archive |
| `remove <alias>` | drop a dependency |
| `update [alias] [tag or range]` | move GitHub dependencies: no alias = every ranged one, a range such as `"^2"` = new range |
| `install [--locked]` | fetch and lock; `--locked` only checks the lock |
| `tree` | show dependencies |
| `publish [version]` | bump, tag, push |

## Not supported yet
- `devDependencies` are read but not resolved.
- Sources other than GitHub tags, `--url` archives and local folders: no registry, no plain `git` URLs.
- No solver across packages: you pick the version of each of your own dependencies, and a package sees only its
  own direct dependencies.
- Native libraries: one set of files per package, no per-platform manifest or build step.
