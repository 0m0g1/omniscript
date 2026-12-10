# Probe report 20261210-121240

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: jit   engine args:    probes: 25

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| helpers | RECORDED | 0 | 0.17 | 0/0 |  |
| json2 | RECORDED | 0 | 0.14 | 0/0 |  |
| pk01_dep_entry | PASS | 0 | 0.72 | 0/0 |  |
| pk02_dep_sub | PASS | 0 | 0.73 | 0/0 |  |
| pk03_own_package | PASS | 0 | 0.74 | 0/0 |  |
| pk04_quoted_dep | PASS | 0 | 0.91 | 0/0 |  |
| pk05_selective_alias | PASS | 0 | 1.11 | 0/0 |  |
| pk06_wildcard_alias | PASS | 0 | 0.81 | 0/0 |  |
| pk07_optional_semicolons | PASS | 0 | 0.76 | 0/0 |  |
| pk08_alias_local_file | PASS | 0 | 0.72 | 0/0 |  |
| pk09_explicit_path_wins | PASS | 0 | 0.78 | 0/0 |  |
| pk10_ambiguous_quoted | PASS | 1 | 0.26 | 0/1 |  |
| pk11_dep_own_name | PASS | 0 | 0.74 | 0/0 |  |
| pk12_strict_visibility | PASS | 1 | 0.19 | 0/1 |  |
| pk13_duplicate_name_version | PASS | 1 | 0.18 | 0/1 |  |
| pk14_up_with_dotdot | PASS | 0 | 0.71 | 0/0 |  |
| pk15_walk_stops_at_root | PASS | 1 | 0.2 | 0/1 |  |
| util | RECORDED | 0 | 0.14 | 0/0 |  |
| mod | RECORDED | 1 | 0.12 | 0/1 |  |
| mod | RECORDED | 0 | 0.14 | 0/0 |  |
| mod | RECORDED | 0 | 0.14 | 0/0 |  |
| parser | RECORDED | 0 | 0.14 | 0/0 |  |
| helper | RECORDED | 0 | 0.14 | 0/0 |  |
| mod | RECORDED | 0 | 0.16 | 0/0 |  |
| outside | RECORDED | 0 | 0.13 | 0/0 |  |

## helpers

status: **RECORDED**  exit: **0**  secs: 0.17  warnings/errors: 0/0

stdout:
```

```

## json2

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## pk01_dep_entry
_pk01_dep_entry - dependency entry, dotted_

status: **PASS**  exit: **0**  secs: 0.72  warnings/errors: 0/0

stdout:
```
OK 21
```

## pk02_dep_sub
_pk02_dep_sub - dependency submodule, dotted_

status: **PASS**  exit: **0**  secs: 0.73  warnings/errors: 0/0

stdout:
```
OK 7
```

## pk03_own_package
_pk03_own_package - own package module_

status: **PASS**  exit: **0**  secs: 0.74  warnings/errors: 0/0

stdout:
```
OK 42
```

## pk04_quoted_dep
_pk04_quoted_dep - quoted name reaches a dependency_

status: **PASS**  exit: **0**  secs: 0.91  warnings/errors: 0/0

stdout:
```
OK 7
```

## pk05_selective_alias
_pk05_selective_alias - module X = import { names } from dep_

status: **PASS**  exit: **0**  secs: 1.11  warnings/errors: 0/0

stdout:
```
OK sel
```

## pk06_wildcard_alias
_pk06_wildcard_alias - module X = import * from dep_

status: **PASS**  exit: **0**  secs: 0.81  warnings/errors: 0/0

stdout:
```
OK star
```

## pk07_optional_semicolons
_pk07_optional_semicolons - semicolons optional after import statements_

status: **PASS**  exit: **0**  secs: 0.76  warnings/errors: 0/0

stdout:
```
OK nosemi
```

## pk08_alias_local_file
_pk08_alias_local_file - quoted name without alias target resolves to a local file_

status: **PASS**  exit: **0**  secs: 0.72  warnings/errors: 0/0

stdout:
```
OK 5
```

## pk09_explicit_path_wins
_pk09_explicit_path_wins - ./ is a file, never a dependency_

status: **PASS**  exit: **0**  secs: 0.78  warnings/errors: 0/0

stdout:
```
OK local
```

## pk10_ambiguous_quoted
_pk10_ambiguous_quoted - bare quoted name matching a dependency AND a local file_

status: **PASS**  exit: **1**  secs: 0.26  warnings/errors: 0/1
diagnostics (line, kind, message):
- L6 runtime error: Import "json2.os" is ambiguous: it matches the package module 'acme.json@2.1.0/mod' (C:/dev/omniscript/omniscript/docs/examples/probes/pkg/libs/json2-a/src/mod.os) and the local file C:/dev/omniscript/omniscript/docs/examples/probes/pkg/app/src/json2.os.

stdout:
```
runtime error: Import "json2.os" is ambiguous: it matches the package module 'acme.json@2.1.0/mod' (C:/dev/omniscript/omniscript/docs/examples/probes/pkg/libs/json2-a/src/mod.os) and the local file C:/dev/omniscript/omniscript/docs/examples/probes/pkg/app/src/json2.os.
To resolve this: write "./json2.os" for the file, or rename one of them.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\pkg\app\src\pk10_ambiguous_quoted.os:6:1-29
   5 | module Console = import "standard/1/Console.os";
   6 | module J = import "json2.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^
   7 | function main() => int { return 0; }
```

## pk11_dep_own_name
_pk11_dep_own_name - a dependency imports its own modules by its real name_

status: **PASS**  exit: **0**  secs: 0.74  warnings/errors: 0/0

stdout:
```
OK 11
```

## pk12_strict_visibility
_pk12_strict_visibility - a dependency cannot see the app's dependencies_

status: **PASS**  exit: **1**  secs: 0.19  warnings/errors: 0/1
diagnostics (line, kind, message):
- L2 runtime error: Module 'json2' not found.

stdout:
```
runtime error: Module 'json2' not found.
  --> C:/dev/omniscript/omniscript/docs/examples/probes/pkg/libs/bad/src/mod.os:2:1-24
   1 | // "bad" does not declare json2, so this import must fail (a package sees only its own dependencies)
   2 | module J = import json2;
     | ^^^^^^^^^^^^^^^^^^^^^^^
   3 | function f() => int { return J.version(); }
```

## pk13_duplicate_name_version
_pk13_duplicate_name_version - two folders claim the same name@version_

status: **PASS**  exit: **1**  secs: 0.18  warnings/errors: 0/1
diagnostics (line, kind, message):
- L? runtime error: Two different packages are both 'acme.json@2.1.0':

stdout:
```
runtime error: Two different packages are both 'acme.json@2.1.0':
  C:\dev\omniscript\omniscript\docs\examples\probes\pkg\libs\json2-a
  C:\dev\omniscript\omniscript\docs\examples\probes\pkg\libs\dupe
To resolve this: give one of them a different name or version in its omni.json.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\pkg\app\src\pk13_duplicate_name_version.os:7:1-23
   6 | module A = import json2;
   7 | module B = import dupe;
     | ^^^^^^^^^^^^^^^^^^^^^^
   8 | function main() => int { return 0; }
```

## pk14_up_with_dotdot
_pk14_up_with_dotdot - ../ may leave the package_

status: **PASS**  exit: **0**  secs: 0.71  warnings/errors: 0/0

stdout:
```
OK 3
```

## pk15_walk_stops_at_root
_pk15_walk_stops_at_root - the search for bare quoted files stops at the package root_

status: **PASS**  exit: **1**  secs: 0.2  warnings/errors: 0/1
diagnostics (line, kind, message):
- L5 runtime error: Module 'outside.os' not found.

stdout:
```
runtime error: Module 'outside.os' not found.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\pkg\app\src\pk15_walk_stops_at_root.os:5:1-31
   4 | module Console = import "standard/1/Console.os";
   5 | module O = import "outside.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
   6 | function main() => int { return 0; }
```

## util

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## mod

status: **RECORDED**  exit: **1**  secs: 0.12  warnings/errors: 0/1
diagnostics (line, kind, message):
- L2 runtime error: Module 'json2' not found.

stdout:
```
runtime error: Module 'json2' not found.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\pkg\libs\bad\src\mod.os:2:1-24
   1 | // "bad" does not declare json2, so this import must fail (a package sees only its own dependencies)
   2 | module J = import json2;
     | ^^^^^^^^^^^^^^^^^^^^^^^
   3 | function f() => int { return J.version(); }
```

## mod

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## mod

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## parser

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## helper

status: **RECORDED**  exit: **0**  secs: 0.14  warnings/errors: 0/0

stdout:
```

```

## mod

status: **RECORDED**  exit: **0**  secs: 0.16  warnings/errors: 0/0

stdout:
```

```

## outside

status: **RECORDED**  exit: **0**  secs: 0.13  warnings/errors: 0/0

stdout:
```

```

