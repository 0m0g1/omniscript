# Probe report 20261209-075331

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: jit   engine args:    probes: 17

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| c01_short_in_struct | PASS | 0 | 0.81 | 0/0 |  |
| c02_full_in_struct | PASS | 0 | 0.24 | 0/0 |  |
| c03_short_outside | PASS | 0 | 0.27 | 0/0 |  |
| c04_full_outside | PASS | 0 | 0.22 | 0/0 |  |
| c05_missing_hook | FAIL | 1 | 0.09 | 0/2 | output lacks: no conversion |
| c06_wrong_return | PASS | 1 | 0.08 | 0/2 |  |
| c07_two_targets | PASS | 0 | 0.23 | 0/0 |  |
| c08_parameter_given | FAIL | 0 | 0.24 | 0/0 | output lacks: argument |
| c09_pointer_source | PASS | 0 | 0.22 | 0/0 |  |
| c10_in_expression | PASS | 0 | 0.26 | 0/0 |  |
| i01_implicit_argument | FAIL | 1 | 0.08 | 0/3 | expected exit 0, got 1; stdout lacks: OK 42 |
| i02_explicit_only_no_implicit | PASS | 1 | 0.09 | 0/3 |  |
| i03_implicit_also_explicit | PASS | 0 | 0.25 | 0/0 |  |
| i04_exact_beats_conversion | PASS | 0 | 0.27 | 0/0 |  |
| i05_implicit_outside | FAIL | 1 | 0.09 | 0/3 | expected exit 0, got 1; stdout lacks: OK 42 |
| i06_implicit_wrong_return | FAIL | 1 | 0.09 | 0/3 | output lacks: returns |
| i07_two_args | FAIL | 1 | 0.1 | 0/5 | expected exit 0, got 1 |

## c01_short_in_struct
_c01 - short form inside the struct_

status: **PASS**  exit: **0**  secs: 0.81  warnings/errors: 0/0

stdout:
```
OK 42
```

## c02_full_in_struct
_c02 - full form inside the struct_

status: **PASS**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
OK 42
```

## c03_short_outside
_c03 - short form outside the struct_

status: **PASS**  exit: **0**  secs: 0.27  warnings/errors: 0/0

stdout:
```
OK 42
```

## c04_full_outside
_c04 - full form outside the struct_

status: **PASS**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
OK 42
```

## c05_missing_hook
_c05 - no hook defined_

status: **FAIL**  exit: **1**  secs: 0.09  warnings/errors: 0/2
failed: output lacks: no conversion
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
Not executing: 1 error(s) reported during IR generation
```

## c06_wrong_return
_c06 - full form with a different return type_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L12 type error: The conversion 'can as Int64' of 'Meters' returns 'Double', not 'Int64'

stdout:
```
type error: The conversion 'can as Int64' of 'Meters' returns 'Double', not 'Int64'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\c06_wrong_return.os:12:13-18
  11 |     let m: Meters;
  12 |     let n = m as i64;
     |             ^^^^^
  13 |     return 0;
help: To resolve this:
1. Make the hook return exactly the type after `as`
2. Or remove the `=> type` part and use the short form `can as T { ... }`
Not executing: 1 error(s) reported during IR generation
```

## c07_two_targets
_c07 - two conversions on one type_

status: **PASS**  exit: **0**  secs: 0.23  warnings/errors: 0/0

stdout:
```
OK both
```

## c08_parameter_given
_c08 - hook declared with a parameter_

status: **FAIL**  exit: **0**  secs: 0.24  warnings/errors: 0/0
failed: output lacks: argument

stdout:
```

```

## c09_pointer_source
_c09 - pointer source keeps the ordinary cast_

status: **PASS**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
OK pointer
```

## c10_in_expression
_c10 - the hook inside a bigger expression and as an argument_

status: **PASS**  exit: **0**  secs: 0.26  warnings/errors: 0/0

stdout:
```
OK 43
calls=1
```

## i01_implicit_argument
_i01 - implicit conversion of a call argument_

status: **FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/3
failed: expected exit 0, got 1; stdout lacks: OK 42
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L? type error: Argument 0 type mismatch

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
Not executing: 2 error(s) reported during IR generation
```

## i02_explicit_only_no_implicit
_i02 - a plain 'can as' is NOT used on its own_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/3
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L? type error: Argument 0 type mismatch

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
Not executing: 2 error(s) reported during IR generation
```

## i03_implicit_also_explicit
_i03 - an implicit hook also works with 'as'_

status: **PASS**  exit: **0**  secs: 0.25  warnings/errors: 0/0

stdout:
```
OK 42
```

## i04_exact_beats_conversion
_i04 - an exact overload wins over a conversion_

status: **PASS**  exit: **0**  secs: 0.27  warnings/errors: 0/0

stdout:
```
exact
```

## i05_implicit_outside
_i05 - implicit hook written outside the struct, short form_

status: **FAIL**  exit: **1**  secs: 0.09  warnings/errors: 0/3
failed: expected exit 0, got 1; stdout lacks: OK 42
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L? type error: Argument 0 type mismatch

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
Not executing: 2 error(s) reported during IR generation
```

## i06_implicit_wrong_return
_i06 - implicit hook with a different return type_

status: **FAIL**  exit: **1**  secs: 0.09  warnings/errors: 0/3
failed: output lacks: returns
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L? type error: Argument 0 type mismatch

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
Not executing: 2 error(s) reported during IR generation
```

## i07_two_args
_i07 - two converted arguments and one plain_

status: **FAIL**  exit: **1**  secs: 0.1  warnings/errors: 0/5
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L19 type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L19 type error: Argument 0 type mismatch
- L19 semantic error: Call to 'add(Int64,Int64,Int64)' failed in 'ifscope': Call: add(Int64,Int64,Int64)
- L19 semantic error: The lhs value is invalid
- L19 runtime error: Failed to generate code for condition #1

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
semantic error: Call to 'add(Int64,Int64,Int64)' failed in 'ifscope': Call: add(Int64,Int64,Int64)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\i07_two_args.os:19:9-22
  18 |     b.v = 10;
  19 |     if (add(a, 1, b) == 53) { Console.println("OK 53"); }
     |         ^^^^^^^^^^^^^
  20 |     return 0;
semantic error: The lhs value is invalid
runtime error: Failed to generate code for condition #1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\i07_two_args.os:19:22-23
  18 |     b.v = 10;
  19 |     if (add(a, 1, b) == 53) { Console.println("OK 53"); }
     |                      ^
  20 |     return 0;
```

