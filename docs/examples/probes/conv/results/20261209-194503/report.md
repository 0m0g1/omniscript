# Probe report 20261209-194503

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: jit   engine args:    probes: 77

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| c01_short_in_struct | PASS | 0 | 0.06 | 0/0 |  |
| c02_full_in_struct | PASS | 0 | 0.06 | 0/0 |  |
| c03_short_outside | PASS | 0 | 0.06 | 0/0 |  |
| c04_full_outside | PASS | 0 | 0.06 | 0/0 |  |
| c05_missing_hook | PASS | 1 | 0.08 | 0/2 |  |
| c06_wrong_return | PASS | 1 | 0.14 | 0/2 |  |
| c07_two_targets | PASS | 0 | 0.06 | 0/0 |  |
| c08_parameter_given | PASS | 1 | 0.04 | 0/2 |  |
| c09_pointer_source | PASS | 0 | 0.06 | 0/0 |  |
| c10_in_expression | PASS | 0 | 0.06 | 0/0 |  |
| e01_duplicate_hook | PASS | 1 | 0.09 | 0/2 |  |
| e02_safe_pointer_target | PASS | 1 | 0.08 | 0/2 |  |
| e03_generic_hook | RECORDED | 0 | 0.06 | 0/0 |  |
| e04_imported_type | RECORDED | 0 | 0.05 | 0/0 |  |
| e05_two_conversion_overloads | RECORDED | 0 | 0.06 | 0/0 |  |
| e06_duplicate_in_struct | PASS | 1 | 0.08 | 0/2 |  |
| f01_class_upcast_call | PASS | 0 | 0.06 | 0/0 |  |
| f02_two_types_one_interface | PASS | 0 | 0.06 | 0/0 |  |
| f03_pass_to_function | PASS | 0 | 0.05 | 0/0 |  |
| f04_downcast_back | PASS | 0 | 0.06 | 0/0 |  |
| f05_no_promise | PASS | 1 | 0.09 | 0/8 |  |
| f06_inherited_method | PASS | 0 | 0.06 | 0/0 |  |
| g01_implicit_arg | PASS | 0 | 0.06 | 0/0 |  |
| g02_implicit_two_types | PASS | 0 | 0.06 | 0/0 |  |
| g03_implicit_no_promise | PASS | 1 | 0.08 | 0/3 |  |
| g03b_class_no_promise | PASS | 1 | 0.08 | 0/3 |  |
| h01_let_implicit | PASS | 0 | 0.06 | 0/0 |  |
| h02_reassign_implicit | PASS | 0 | 0.06 | 0/0 |  |
| h03_return_implicit | PASS | 0 | 0.06 | 0/0 |  |
| h03b_return_explicit_as | PASS | 0 | 0.06 | 0/0 |  |
| h03c_return_local_var | PASS | 0 | 0.06 | 0/0 |  |
| h03d_diag | PASS | 1 | 0.08 | 0/2 |  |
| h04_return_in_if | PASS | 0 | 0.06 | 0/0 |  |
| h05_null_and_eq | PASS | 0 | 0.06 | 0/0 |  |
| h05a_null_init | PASS | 0 | 0.06 | 0/0 |  |
| h05b_null_eq | PASS | 0 | 0.05 | 0/0 |  |
| h05bd_diag | PASS | 1 | 0.08 | 0/2 |  |
| h05c_nonnull_ne | PASS | 0 | 0.06 | 0/0 |  |
| h05cd_diag | PASS | 1 | 0.09 | 0/2 |  |
| h05d_same_obj_eq | PASS | 0 | 0.06 | 0/0 |  |
| h05e_assign_null | PASS | 0 | 0.13 | 0/0 |  |
| h06_eq_with_object_ptr | PASS | 0 | 0.06 | 0/0 |  |
| h07_let_no_promise | PASS | 1 | 0.09 | 0/8 |  |
| i01_implicit_argument | PASS | 0 | 0.06 | 0/0 |  |
| i02_explicit_only_no_implicit | PASS | 1 | 0.09 | 0/3 |  |
| i03_implicit_also_explicit | PASS | 0 | 0.07 | 0/0 |  |
| i04_exact_beats_conversion | PASS | 0 | 0.06 | 0/0 |  |
| i05_implicit_outside | PASS | 0 | 0.06 | 0/0 |  |
| i06_implicit_wrong_return | PASS | 1 | 0.09 | 0/2 |  |
| i07_two_args | PASS | 0 | 0.06 | 0/0 |  |
| j01_return_nullptr | PASS | 0 | 0.06 | 0/0 |  |
| j01b_return_null_keyword | PASS | 0 | 0.05 | 0/0 |  |
| j01c_return_nullptr_minimal | PASS | 0 | 0.05 | 0/0 |  |
| j02_return_in_loop | PASS | 0 | 0.06 | 0/0 |  |
| j02b_return_in_while | PASS | 0 | 0.05 | 0/0 |  |
| j03_safe_upcast_implicit | PASS | 0 | 0.06 | 0/0 |  |
| j03b_safe_upcast_explicit | PASS | 0 | 0.06 | 0/0 |  |
| j03c_safe_plain | PASS | 0 | 0.06 | 0/0 |  |
| j03d_nonsafe_upcast | PASS | 0 | 0.06 | 0/0 |  |
| j03e_safe_let_only | PASS | 0 | 0.05 | 0/0 |  |
| j03f_let_from_variable | PASS | 0 | 0.06 | 0/0 |  |
| j03g_arg_from_parameter | PASS | 0 | 0.06 | 0/0 |  |
| j04_safe_downcast_rejected | PASS | 1 | 0.08 | 0/4 |  |
| j04b_downcast_outside_safe | PASS | 0 | 0.06 | 0/0 |  |
| m01_missing_method | PASS | 1 | 0.08 | 0/2 |  |
| m02_wrong_return | PASS | 1 | 0.1 | 0/2 |  |
| m03_wrong_param | PASS | 1 | 0.09 | 0/2 |  |
| m04_inherited_counts | RECORDED | 0 | 0.06 | 0/0 |  |
| m05_two_interfaces_two_errors | PASS | 1 | 0.08 | 0/3 |  |
| m06_duplicate_promise | PASS | 1 | 0.08 | 0/2 |  |
| m07_undeclared_interface | PASS | 1 | 0.08 | 0/2 |  |
| m08_params_match | RECORDED | 0 | 0.07 | 0/0 |  |
| n01_interface_class | RECORDED | 0 | 0.06 | 0/0 |  |
| n02_struct_two_interfaces | RECORDED | 0 | 0.06 | 0/0 |  |
| n03_free_form_and_base | RECORDED | 0 | 0.13 | 0/0 |  |
| n04_interface_body | PASS | 1 | 0.04 | 0/2 |  |
| n05_soft_keyword | RECORDED | 0 | 0.06 | 0/0 |  |

## c01_short_in_struct
_c01 - short form inside the struct_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
```

## c02_full_in_struct
_c02 - full form inside the struct_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
```

## c03_short_outside
_c03 - short form outside the struct_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
```

## c04_full_outside
_c04 - full form outside the struct_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
```

## c05_missing_hook
_c05 - no hook defined_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L11 type error: Cannot cast 'Meters' to 'Int64': no conversion 'can as Int64' is defined for it

stdout:
```
type error: Cannot cast 'Meters' to 'Int64': no conversion 'can as Int64' is defined for it
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\c05_missing_hook.os:11:13-18
  10 |     m.v = 42;
  11 |     let n = m as i64;
     |             ^^^^^
  12 |     Console.println("should not run");
help: To resolve this:
1. Add `Meters can as Int64 { return ...; }`
2. Or read a field and cast that instead
Not executing: 1 error(s) reported during IR generation
```

## c06_wrong_return
_c06 - full form with a different return type_

status: **PASS**  exit: **1**  secs: 0.14  warnings/errors: 0/2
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

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK both
```

## c08_parameter_given
_c08 - hook declared with a parameter_

status: **PASS**  exit: **1**  secs: 0.04  warnings/errors: 0/2

stdout:
```
syntax error: A 'can as' conversion takes no parameters (the value being converted is `this`)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\c08_parameter_given.os:8:19
   7 | 
   8 | Meters can as i64 (x: i64) => i64 { return x; }
     |                   ^
   9 | 
help: To resolve this:
1. Write `can as T () => T { ... }` or the short form `can as T { ... }`
2. Read the value through `this`
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```

## c09_pointer_source
_c09 - pointer source keeps the ordinary cast_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK pointer
```

## c10_in_expression
_c10 - the hook inside a bigger expression and as an argument_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 43
calls=1
```

## e01_duplicate_hook
_e01 - duplicate hook_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
diagnostics (line, kind, message):
- L8 semantic error: Type 'Meters' already has a conversion 'can as Int64'

stdout:
```
semantic error: Type 'Meters' already has a conversion 'can as Int64'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\e01_duplicate_hook.os:8:1-40
   7 | Meters can as i64 { return this.v; }
   8 | Meters can as i64 { return this.v + 1; }
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
   9 | 
help: To resolve this:
1. Keep one `can as T` per target type
2. Remove or merge the duplicate
Not executing: 1 error(s) reported during IR generation
```

## e02_safe_pointer_target
_e02 - hook with pointer target used in safe_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L10 type error: Casting to '* Int64' is not allowed inside `safe`

stdout:
```
type error: Casting to '* Int64' is not allowed inside `safe`
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\e02_safe_pointer_target.os:10:13-21
   9 | safe function g(m: Meters) => int {
  10 |     let q = m as i64*;
     |             ^^^^^^^^
  11 |     return 0;
help: To resolve this:
1. Use a typed pointer or a generic instead of a cast
2. Or move this cast out of the safe block or function
Not executing: 1 error(s) reported during IR generation
```

## e03_generic_hook
_e03 - generic type with a hook_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK
```

## e04_imported_type
_e04 - hook on a type from an imported module_

status: **RECORDED**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
OK
```

## e05_two_conversion_overloads
_e05 - two overloads that both fit only through conversion_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
i64
```

## e06_duplicate_in_struct
_e06 - duplicate hook inside the struct body_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L9 semantic error: Type 'Meters' already has a conversion 'can as Int64'

stdout:
```
semantic error: Type 'Meters' already has a conversion 'can as Int64'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\e06_duplicate_in_struct.os:9:16-37
   8 |     can as i64 { return this.v; }
   9 |     can as i64 { return this.v + 1; }
     |                ^^^^^^^^^^^^^^^^^^^^^
  10 | }
help: To resolve this:
1. Keep one `can as T` per target type
2. Remove or merge the duplicate
Not executing: 1 error(s) reported during IR generation
```

## f01_class_upcast_call
_f01 - class upcast to I* and a call through it_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
27
6
```

## f02_two_types_one_interface
_f02 - two types behind one interface, free-form `T can I;` for the struct_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
12
```

## f03_pass_to_function
_f03 - an I* passed to and used inside a function_

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
27
```

## f04_downcast_back
_f04 - unchecked downcast I* to T*_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
3
```

## f05_no_promise
_f05 - upcast of a type that does not promise the interface_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/8
diagnostics (line, kind, message):
- L13 type error: Type 'Dog' does not promise interface 'Shape'
- L14 semantic error: Variable 's' not found in scope
- L14 semantic error: [IRGenerator] Failed to generate code for argument: Variable: s
- L14 type error: Argument count mismatch for 'Shape.area(Shape*)'
- L14 semantic error: Call to 'Shape.area(Shape*)' failed in '__main': Call: Shape.area(Shape*)
- L? semantic error: [IRGenerator] Failed to generate code for argument: Call: Shape.area(Shape*)
- L? type error: Argument count mismatch for 'Console.println(Int64)'

stdout:
```
type error: Type 'Dog' does not promise interface 'Shape'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f05_no_promise.os:13:21-34
  12 |     let d: Dog = Dog { n: 1 };
  13 |     let s: Shape* = (&d) as Shape*;
     |                     ^^^^^^^^^^^^^
  14 |     Console.println(s.area());
help: To resolve this:
1. Add `Dog can Shape;`
2. Or cast to a type that does
semantic error: Variable 's' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f05_no_promise.os:14:21-28
  13 |     let s: Shape* = (&d) as Shape*;
  14 |     Console.println(s.area());
     |                     ^^^^^^^
  15 |     return 0;
help: Verify the variable is declared and in scope
semantic error: [IRGenerator] Failed to generate code for argument: Variable: s
type error: Argument count mismatch for 'Shape.area(Shape*)'
semantic error: Call to 'Shape.area(Shape*)' failed in '__main': Call: Shape.area(Shape*)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f05_no_promise.os:14:21-28
  13 |     let s: Shape* = (&d) as Shape*;
  14 |     Console.println(s.area());
     |                     ^^^^^^^
  15 |     return 0;
semantic error: [IRGenerator] Failed to generate code for argument: Call: Shape.area(Shape*)
type error: Argument count mismatch for 'Console.println(Int64)'
Not executing: 7 error(s) reported during IR generation
```

## f06_inherited_method
_f06 - the itable slot is an inherited method_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
7
```

## g01_implicit_arg
_g01 - implicit upcast in a call argument (no `as`)_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
27
```

## g02_implicit_two_types
_g02 - implicit upcast with a struct and a class, same function_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
27
```

## g03_implicit_no_promise
_g03 - passing a type that does not promise the interface, without `as`_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/3
diagnostics (line, kind, message):
- L17 type error: Type 'Dog' does not promise interface 'Shape'
- L17 type error: No matching overload found for 'show'

stdout:
```
type error: Type 'Dog' does not promise interface 'Shape'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03_implicit_no_promise.os:17:10
  16 |     let d: Dog = Dog { n: 1 };
  17 |     show(&d);
     |          ^
  18 |     return 0;
help: To resolve this:
1. Add `Dog can Shape;`
2. Or pass a type that does
type error: No matching overload found for 'show'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03_implicit_no_promise.os:17:5-13
  16 |     let d: Dog = Dog { n: 1 };
  17 |     show(&d);
     |     ^^^^^^^^
  18 |     return 0;
help: To resolve this:
1. Check function signature for 'show'
2. Verify parameter types match
3. Ensure correct argument count
Not executing: 2 error(s) reported during IR generation
```

## g03b_class_no_promise
_g03b - same as g03 but Dog is a class_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/3
diagnostics (line, kind, message):
- L17 type error: Type 'Dog' does not promise interface 'Shape'
- L17 type error: No matching overload found for 'show'

stdout:
```
type error: Type 'Dog' does not promise interface 'Shape'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03b_class_no_promise.os:17:10
  16 |     let d: Dog = Dog { n: 1 };
  17 |     show(&d);
     |          ^
  18 |     return 0;
help: To resolve this:
1. Add `Dog can Shape;`
2. Or pass a type that does
type error: No matching overload found for 'show'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03b_class_no_promise.os:17:5-13
  16 |     let d: Dog = Dog { n: 1 };
  17 |     show(&d);
     |     ^^^^^^^^
  18 |     return 0;
help: To resolve this:
1. Check function signature for 'show'
2. Verify parameter types match
3. Ensure correct argument count
Not executing: 2 error(s) reported during IR generation
```

## h01_let_implicit
_h01 - `let s: Shape* = &c;` without `as`_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
27
```

## h02_reassign_implicit
_h02 - `s = &b;` reassigns an interface pointer without `as`_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
27
12
```

## h03_return_implicit
_h03 - `return c;` from a function returning Shape*_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
48
```

## h03b_return_explicit_as
_h03b - `return (c) as Shape*;` (explicit as, no implicit conversion)_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
48
```

## h03c_return_local_var
_h03c - `let t: Shape* = c as Shape*; return t;`_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
48
```

## h03d_diag
_h03d - h03 plus a deliberate error in zz_force_error_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L30 type error: Type mismatch for variable 'q'

stdout:
```
type error: Type mismatch for variable 'q'
Expected: '* Shape'
Got: '* Plain'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h03d_diag.os:30:5-22
  29 |     let p: Plain = Plain { r: 1 };
  30 |     let q: Shape* = &p;
     |     ^^^^^^^^^^^^^^^^^
  31 | }
help: To resolve this:
1. Check type requirements
2. Available conversions:
 - Explicit cast: `(%s)value`
 - Conversion method: `value.to_%s()`
Not executing: 1 error(s) reported during IR generation
```

## h04_return_in_if
_h04 - `return` upcast inside an `if` body_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
75
12
```

## h05_null_and_eq
_h05 - nullptr init, `==` / `!=` on interface pointers, assigning nullptr_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
101
102
103
104
105
```

## h05a_null_init
_h05a - `let n: Shape* = nullptr;` and nothing else_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
1
```

## h05b_null_eq
_h05b - `n == nullptr` on a null interface pointer_

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
2
```

## h05bd_diag
_h05bd - h05b plus a deliberate error_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L25 type error: Type mismatch for variable 'q'

stdout:
```
type error: Type mismatch for variable 'q'
Expected: '* Shape'
Got: '* Plain'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05bd_diag.os:25:5-22
  24 |     let p: Plain = Plain { r: 1 };
  25 |     let q: Shape* = &p;
     |     ^^^^^^^^^^^^^^^^^
  26 | }
help: To resolve this:
1. Check type requirements
2. Available conversions:
 - Explicit cast: `(%s)value`
 - Conversion method: `value.to_%s()`
Not executing: 1 error(s) reported during IR generation
```

## h05c_nonnull_ne
_h05c - `s != nullptr` on a real interface pointer_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
3
```

## h05cd_diag
_h05cd - h05c plus a deliberate error_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
diagnostics (line, kind, message):
- L26 type error: Type mismatch for variable 'q'

stdout:
```
type error: Type mismatch for variable 'q'
Expected: '* Shape'
Got: '* Plain'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05cd_diag.os:26:5-22
  25 |     let p: Plain = Plain { r: 1 };
  26 |     let q: Shape* = &p;
     |     ^^^^^^^^^^^^^^^^^
  27 | }
help: To resolve this:
1. Check type requirements
2. Available conversions:
 - Explicit cast: `(%s)value`
 - Conversion method: `value.to_%s()`
Not executing: 1 error(s) reported during IR generation
```

## h05d_same_obj_eq
_h05d - `s == t` for two interface pointers to one object_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
4
```

## h05e_assign_null
_h05e - `s = nullptr;` then `s == nullptr`_

status: **PASS**  exit: **0**  secs: 0.13  warnings/errors: 0/0

stdout:
```
5
```

## h06_eq_with_object_ptr
_h06 - `s == &c` compares an interface pointer with a Circle*_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
201
202
```

## h07_let_no_promise
_h07 - `let s: Shape* = &p;` where Plain does not promise Shape_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/8
diagnostics (line, kind, message):
- L20 type error: Type mismatch for variable 's'
- L21 semantic error: Variable 's' not found in scope
- L21 semantic error: [IRGenerator] Failed to generate code for argument: Variable: s
- L21 type error: Argument count mismatch for 'Shape.area(Shape*)'
- L21 semantic error: Call to 'Shape.area(Shape*)' failed in '__main': Call: Shape.area(Shape*)
- L? semantic error: [IRGenerator] Failed to generate code for argument: Call: Shape.area(Shape*)
- L? type error: Argument count mismatch for 'Console.println(Int64)'

stdout:
```
type error: Type mismatch for variable 's'
Expected: '* Shape'
Got: '* Plain'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h07_let_no_promise.os:20:5-22
  19 |     let p: Plain = Plain { r: 3 };
  20 |     let s: Shape* = &p;
     |     ^^^^^^^^^^^^^^^^^
  21 |     Console.println(s.area());
help: To resolve this:
1. Check type requirements
2. Available conversions:
 - Explicit cast: `(%s)value`
 - Conversion method: `value.to_%s()`
semantic error: Variable 's' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h07_let_no_promise.os:21:21-28
  20 |     let s: Shape* = &p;
  21 |     Console.println(s.area());
     |                     ^^^^^^^
  22 |     return 0;
help: Verify the variable is declared and in scope
semantic error: [IRGenerator] Failed to generate code for argument: Variable: s
type error: Argument count mismatch for 'Shape.area(Shape*)'
semantic error: Call to 'Shape.area(Shape*)' failed in '__main': Call: Shape.area(Shape*)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h07_let_no_promise.os:21:21-28
  20 |     let s: Shape* = &p;
  21 |     Console.println(s.area());
     |                     ^^^^^^^
  22 |     return 0;
semantic error: [IRGenerator] Failed to generate code for argument: Call: Shape.area(Shape*)
type error: Argument count mismatch for 'Console.println(Int64)'
Not executing: 7 error(s) reported during IR generation
```

## i01_implicit_argument
_i01 - implicit conversion of a call argument_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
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

status: **PASS**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
OK 42
```

## i04_exact_beats_conversion
_i04 - an exact overload wins over a conversion_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
exact
```

## i05_implicit_outside
_i05 - implicit hook written outside the struct, short form_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 42
```

## i06_implicit_wrong_return
_i06 - implicit hook with a different return type_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
diagnostics (line, kind, message):
- L14 type error: The implicit conversion of 'Meters' to 'Int64' returns 'Double'

stdout:
```
type error: The implicit conversion of 'Meters' to 'Int64' returns 'Double'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\i06_implicit_wrong_return.os:14:7
  13 |     let m: Meters;
  14 |     f(m);
     |       ^
  15 |     return 0;
help: To resolve this:
1. Make `can implicit as Int64` return exactly that type
Not executing: 1 error(s) reported during IR generation
```

## i07_two_args
_i07 - two converted arguments and one plain_

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK 53
```

## j01_return_nullptr

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
9
1
```

## j01b_return_null_keyword

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
1
```

## j01c_return_nullptr_minimal

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
1
```

## j02_return_in_loop

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
9
1
```

## j02b_return_in_while

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
16
```

## j03_safe_upcast_implicit

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
16
```

## j03b_safe_upcast_explicit

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
```

## j03c_safe_plain

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
7
```

## j03d_nonsafe_upcast

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
16
```

## j03e_safe_let_only

status: **PASS**  exit: **0**  secs: 0.05  warnings/errors: 0/0

stdout:
```
16
```

## j03f_let_from_variable

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
```

## j03g_arg_from_parameter

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
16
```

## j04_safe_downcast_rejected

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/4
diagnostics (line, kind, message):
- L14 type error: Casting to '* Circle' is not allowed inside `safe`
- L15 type error: Variable 'c' is used before it is declared (it is declared later, at line 18)
- L15 semantic error: Failed to evaluate base expression for member access
- L15 runtime error: Failed to evaluate return value expression

stdout:
```
type error: Casting to '* Circle' is not allowed inside `safe`
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:14:13-24
  13 | safe function down(s: Shape*) => i64 {
  14 |     let c = s as Circle*;
     |             ^^^^^^^^^^^
  15 |     return c.r;
help: To resolve this:
1. Use a typed pointer or a generic instead of a cast
2. Or move this cast out of the safe block or function
type error: Variable 'c' is used before it is declared (it is declared later, at line 18)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:15:12-13
  14 |     let c = s as Circle*;
  15 |     return c.r;
     |            ^
  16 | }
help: To resolve this:
1. Declare 'c' first (move the declaration from line 18 above this use)
2. Variables must be declared before they are used
semantic error: Failed to evaluate base expression for member access
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:15:12-15
  14 |     let c = s as Circle*;
  15 |     return c.r;
     |            ^^^
  16 | }
runtime error: Failed to evaluate return value expression
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:15:12-15
  14 |     let c = s as Circle*;
  15 |     return c.r;
     |            ^^^
  16 | }
```

## j04b_downcast_outside_safe

status: **PASS**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
4
```

## m01_missing_method
_m01 - promised method is missing_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' does not implement interface 'Shape':

stdout:
```
semantic error: Type 'Sq' does not implement interface 'Shape':
  - missing method `area() => Double`
help: To resolve this:
1. Add or fix the listed method(s) in 'Sq'
2. Or remove `can Shape` from 'Sq'
Not executing: 1 error(s) reported during IR generation
```

## m02_wrong_return
_m02 - method has the wrong return type_

status: **PASS**  exit: **1**  secs: 0.1  warnings/errors: 0/2
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' does not implement interface 'Shape':

stdout:
```
semantic error: Type 'Sq' does not implement interface 'Shape':
  - `area` returns 'Int64' but the interface requires 'Double'
help: To resolve this:
1. Add or fix the listed method(s) in 'Sq'
2. Or remove `can Shape` from 'Sq'
Not executing: 1 error(s) reported during IR generation
```

## m03_wrong_param
_m03 - method has the wrong parameter type_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' does not implement interface 'Scaler':

stdout:
```
semantic error: Type 'Sq' does not implement interface 'Scaler':
  - `scale` exists but its parameters differ; the interface requires `scale(Double) => void`
help: To resolve this:
1. Add or fix the listed method(s) in 'Sq'
2. Or remove `can Scaler` from 'Sq'
Not executing: 1 error(s) reported during IR generation
```

## m04_inherited_counts
_m04 - a method inherited from the base class satisfies the interface_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK
```

## m05_two_interfaces_two_errors
_m05 - two promised interfaces, both unmet_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/3
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' does not implement interface 'Shape':
- L? semantic error: Type 'Sq' does not implement interface 'Named':

stdout:
```
semantic error: Type 'Sq' does not implement interface 'Shape':
  - missing method `area() => Double`
help: To resolve this:
1. Add or fix the listed method(s) in 'Sq'
2. Or remove `can Shape` from 'Sq'
semantic error: Type 'Sq' does not implement interface 'Named':
  - missing method `id() => Int64`
help: To resolve this:
1. Add or fix the listed method(s) in 'Sq'
2. Or remove `can Named` from 'Sq'
Not executing: 2 error(s) reported during IR generation
```

## m06_duplicate_promise
_m06 - same interface listed twice_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' promises interface 'Shape' more than once

stdout:
```
semantic error: Type 'Sq' promises interface 'Shape' more than once
help: To resolve this:
1. Keep a single `can Shape` for 'Sq'
Not executing: 1 error(s) reported during IR generation
```

## m07_undeclared_interface
_m07 - promised interface does not exist_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' promises interface 'Nope', which is not declared

stdout:
```
semantic error: Type 'Sq' promises interface 'Nope', which is not declared
help: To resolve this:
1. Declare `interface Nope { ... }`
2. Or fix the interface name after `can`
Not executing: 1 error(s) reported during IR generation
```

## m08_params_match
_m08 - method with parameters matches exactly_

status: **RECORDED**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
OK
```

## n01_interface_class
_n01 - interface declared, class promises it (header form)_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK
```

## n02_struct_two_interfaces
_n02 - struct promises two interfaces (header form)_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK
```

## n03_free_form_and_base
_n03 - promise after the type, and `class D : Base can I`_

status: **RECORDED**  exit: **0**  secs: 0.13  warnings/errors: 0/0

stdout:
```
OK
```

## n04_interface_body
_n04 - interface member with a body_

status: **PASS**  exit: **1**  secs: 0.04  warnings/errors: 0/2

stdout:
```
syntax error: Interface members are signatures only: 'area' cannot have a body.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:33-34
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                                 ^
   7 | 
help: To resolve this:
1. End the signature with `;`
2. Write the body in the type that implements the interface
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```

## n05_soft_keyword
_n05 - `interface` stays an ordinary name elsewhere_

status: **RECORDED**  exit: **0**  secs: 0.06  warnings/errors: 0/0

stdout:
```
OK
```

