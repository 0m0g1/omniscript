<!-- C:\dev\omniscript\omniscript\docs\PACKAGES.md -->
# OmniScript packages

## Use a package
    os pkg init app
    os pkg add json github:alice/json@v1.2.0     # leave out @tag for the newest
    os pkg install                               # download what is missing, write omni.lock.json

    module Json = import "json";                 // preferred
    import json                                  // also works, the JS homage

Commit `omni.json` and `omni.lock.json`; ignore `.omni/`.

A GitHub dependency can also be imported by `"owner/repo"`, which is useful when names clash:

    os i github:alice/chemistry
    os i bobchem github:bob/chemistry
    module A = import "alice/chemistry";
    module B = import "bob/chemistry";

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
| `update <alias> [tag]` | move a GitHub dependency to another tag |
| `install [--locked]` | fetch and lock; `--locked` only checks the lock |
| `tree` | show dependencies |
| `publish [version]` | bump, tag, push |