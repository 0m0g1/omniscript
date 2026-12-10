<!-- C:\dev\omniscript\omniscript\docs\PACKAGES.md -->
# OmniScript packages

## Use a package
    os pkg init app
    os pkg add json github:alice/json@v1.2.0     # leave out @tag for the newest
    os pkg install                               # download what is missing, write omni.lock.json

    module Json = import "json";                 // preferred
    import json                                  // also works, the JS homage

Commit `omni.json` and `omni.lock.json`; ignore `.omni/`.

## Publish a package
First time (create an empty GitHub repo first):

    os pkg init mylib --lib
    git init
    git add .
    git commit -m "first version"
    git remote add origin https://github.com/<you>/mylib.git
    os pkg publish 0.1.0

Later: commit your changes, then `os pkg publish` (patch), `publish minor`, `publish major` or `publish 2.0.0`.
`--dry-run` runs the checks and changes nothing. Only publishing needs git.

## Commands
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
