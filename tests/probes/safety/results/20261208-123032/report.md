# Probe report 20261208-123032

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: jit   engine args:    probes: 19

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| s03a_bounds_const_read | RECORDED | 0 | 0.23 | 0/0 |  |
| s03b_bounds_var_read | RECORDED | 0 | 0.28 | 0/0 |  |
| s03c_bounds_negative | RECORDED | 0 | 0.25 | 0/0 |  |
| s03f_bounds_str_far | RECORDED | 0 | 0.28 | 0/0 |  |
| s04a_null_deref_read | RECORDED | 0 | 0.3 | 0/0 |  |
| s04b_null_deref_write | RECORDED | 1 | 0.26 | 0/1 | error: uncaught exception (a throw had no matching catch) |
| s04d_null_method_call | RECORDED CRASH | 0xC0000005 ACCESS_VIOLATION | 5.83 | 0/0 |  |
| s04e_optional_init_value | RECORDED | 0 | 0.24 | 0/0 |  |
| s04f_optional_param | RECORDED | 0 | 0.22 | 0/0 |  |
| s04g_optional_empty_value | RECORDED | 0 | 0.22 | 0/0 |  |
| s04h_null_write_try | RECORDED | 1 | 0.22 | 0/1 | error: uncaught exception (a throw had no matching catch) |
| s04i_null_read_opaque | RECORDED | 0 | 0.24 | 0/0 |  |
| s04j_null_write_opaque | RECORDED | 0 | 0.24 | 0/0 |  |
| s05d_dtor_matrix | RECORDED | 0 | 0.24 | 0/0 |  |
| s08d_div_zero_opaque | RECORDED CRASH | 0xC0000094 INT_DIVIDE_BY_ZERO | 6.31 | 0/0 |  |
| s08e_int_min_div_opaque | RECORDED CRASH | 0xC0000095 | 6.09 | 0/0 |  |
| s08f_shift_opaque | RECORDED | 0 | 0.26 | 0/0 |  |
| s08g_float_to_int_opaque | RECORDED | 0 | 0.25 | 0/0 |  |
| s09c_enum_match_hits | PASS | 0 | 0.24 | 0/0 |  |

## s03a_bounds_const_read
_S03a - constant out-of-range index on a fixed array (read)._

status: **RECORDED**  exit: **0**  secs: 0.23  warnings/errors: 0/0

stdout:
```
before
a[9] = 0
```

## s03b_bounds_var_read
_S03b - variable index walks past the end of a fixed array (read)._

status: **RECORDED**  exit: **0**  secs: 0.28  warnings/errors: 0/0

stdout:
```
a[0] = 10
a[1] = 11
a[2] = 12
a[3] = 13
a[4] = -713927752
a[5] = 347
a[6] = -679922992
a[7] = 347
a[8] = 16
a[9] = 0
a[10] = -679799888
a[11] = 347
```

## s03c_bounds_negative
_S03c - negative index on a fixed array (read)._

status: **RECORDED**  exit: **0**  secs: 0.25  warnings/errors: 0/0

stdout:
```
before
a[-1] = 0
```

## s03f_bounds_str_far
_S03f - Str.String index at len and far past its length._

status: **RECORDED**  exit: **0**  secs: 0.28  warnings/errors: 0/0

stdout:
```
len = 3
s[3] (at len) = 0
s[5000] = 0
s[50000000] = 0
```

## s04a_null_deref_read
_S04a - read a field through a nullptr struct pointer._

status: **RECORDED**  exit: **0**  secs: 0.3  warnings/errors: 0/0

stdout:
```
before deref
p.x = 0
```

## s04b_null_deref_write
_S04b - write a field through a nullptr struct pointer._

status: **RECORDED**  exit: **1**  secs: 0.26  warnings/errors: 0/1
diagnostics (line, kind, message):
- L? error: uncaught exception (a throw had no matching catch)

stdout:
```
before write
```
stderr:
```
error: uncaught exception (a throw had no matching catch)
```

## s04d_null_method_call
_S04d - call a method that reads this.x through a nullptr object pointer._

status: **RECORDED CRASH**  exit: **0xC0000005 ACCESS_VIOLATION**  secs: 5.83  warnings/errors: 0/0

stdout:
```
before call
```

## s04e_optional_init_value
_S04e - does `int?` work as a local at all? (S04c: `let o: int? = null;` typed o as Int32.)_

status: **RECORDED**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
o.value = 5
```

## s04f_optional_param
_S04f - `int?` as a parameter: valueOr and == null._

status: **RECORDED**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
f(null) = -1
f(3) = 3
```

## s04g_optional_empty_value
_S04g - `.value` on an EMPTY optional passed as a parameter._

status: **RECORDED**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
before
g(null) = 0
```

## s04h_null_write_try
_S04h - S04b showed a null WRITE ends as "uncaught exception", exit 1. Is it a real language throw?_

status: **RECORDED**  exit: **1**  secs: 0.22  warnings/errors: 0/1
diagnostics (line, kind, message):
- L? error: uncaught exception (a throw had no matching catch)

stdout:
```

```
stderr:
```
error: uncaught exception (a throw had no matching catch)
```

## s04i_null_read_opaque
_S04i - null READ where the compiler cannot prove the pointer is null (S04a was constant-folded to 0)._

status: **RECORDED**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
before read
p.x = 9
```

## s04j_null_write_opaque
_S04j - null WRITE where the compiler cannot prove the pointer is null._

status: **RECORDED**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
before write
after write
```

## s05d_dtor_matrix
_S05d - when do destructors run, and how many times? (S05a: they ran AFTER the arena block, the stack one TWICE.)_

status: **RECORDED**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
A: bare block, inferred let
    in A
    dtor A
B: bare block, typed let
    in B
    dtor B
    dtor B
C: arena, inferred stack let
    in C
D: arena, typed stack let
    in D
E: arena, new(e) only
    in E
F: heap new + delete
    dtor F
end of main
    dtor E
    dtor D
    dtor D
    dtor C
```

## s08d_div_zero_opaque
_S08d - integer divide / modulo by zero with a value the compiler cannot fold (S08b gave 1 = folded UB)._

status: **RECORDED CRASH**  exit: **0xC0000094 INT_DIVIDE_BY_ZERO**  secs: 6.31  warnings/errors: 0/0

stdout:
```
before divide
```

## s08e_int_min_div_opaque
_S08e - INT_MIN / -1 with values the compiler cannot fold._

status: **RECORDED CRASH**  exit: **0xC0000095**  secs: 6.09  warnings/errors: 0/0

stdout:
```
a = -2147483648, b = -1
before divide
```

## s08f_shift_opaque
_S08f - shift counts at and past the bit width, not foldable (S08c gave 1 for all = folded UB)._

status: **RECORDED**  exit: **0**  secs: 0.26  warnings/errors: 0/0

stdout:
```
1 << 31 = -2147483648
1 << 32 = 1
1 << 33 = 2
1 << -1 = -2147483648
```

## s08g_float_to_int_opaque
_S08g - double to int for out-of-range and NaN values, not foldable (S08c gave 1 = folded)._

status: **RECORDED**  exit: **0**  secs: 0.25  warnings/errors: 0/0

stdout:
```
1e19 as int = -2147483648
-1e19 as int = -2147483648
NaN as int = -2147483648
```

## s09c_enum_match_hits
_S09c - do qualified enum patterns in `match` actually select the right arm? (S09a only showed they compile.)_

status: **PASS**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
red
green
blue
```

