# Probe report 20261209-194243

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: aot   engine args:    probes: 77

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| c01_short_in_struct | PASS | 0 | 0.08 | 0/0 |  |
| c02_full_in_struct | PASS | 0 | 0.08 | 0/0 |  |
| c03_short_outside | PASS | 0 | 0.07 | 0/0 |  |
| c04_full_outside | PASS | 0 | 0.08 | 0/0 |  |
| c05_missing_hook | PASS BUILD-FAIL | 1 | 0.51 | 0/2 |  |
| c06_wrong_return | PASS BUILD-FAIL | 1 | 0.52 | 0/2 |  |
| c07_two_targets | PASS | 0 | 0.07 | 0/0 |  |
| c08_parameter_given | PASS BUILD-FAIL | 1 | 0.04 | 0/2 |  |
| c09_pointer_source | PASS | 0 | 0.09 | 0/0 |  |
| c10_in_expression | PASS | 0 | 0.07 | 0/0 |  |
| e01_duplicate_hook | PASS BUILD-FAIL | 1 | 0.49 | 0/2 |  |
| e02_safe_pointer_target | PASS BUILD-FAIL | 1 | 0.5 | 0/2 |  |
| e03_generic_hook | RECORDED | 0 | 0.07 | 0/0 |  |
| e04_imported_type | RECORDED | 0 | 0.08 | 0/0 |  |
| e05_two_conversion_overloads | RECORDED | 0 | 0.09 | 0/0 |  |
| e06_duplicate_in_struct | PASS BUILD-FAIL | 1 | 0.44 | 0/2 |  |
| f01_class_upcast_call | FAIL BUILD-FAIL | 1 | 0.52 | 0/2 | expected exit 0, got 1; stdout lacks: 27 |
| f02_two_types_one_interface | FAIL BUILD-FAIL | 1 | 0.07 | 0/6 | expected exit 0, got 1; stdout lacks: 12 |
| f03_pass_to_function | FAIL BUILD-FAIL | 1 | 0.42 | 0/2 | expected exit 0, got 1; stdout lacks: 27 |
| f04_downcast_back | FAIL BUILD-FAIL | 1 | 0.43 | 0/2 | expected exit 0, got 1; stdout lacks: 3 |
| f05_no_promise | FAIL BUILD-FAIL | 1 | 0.48 | 0/2 | output lacks: does not promise interface |
| f06_inherited_method | FAIL BUILD-FAIL | 1 | 0.46 | 0/2 | expected exit 0, got 1 |
| g01_implicit_arg | FAIL BUILD-FAIL | 1 | 0.47 | 0/2 | expected exit 0, got 1; stdout lacks: 27 |
| g02_implicit_two_types | FAIL BUILD-FAIL | 1 | 0.08 | 0/5 | expected exit 0, got 1; stdout lacks: 16; stdout lacks: 27 |
| g03_implicit_no_promise | FAIL BUILD-FAIL | 1 | 0.51 | 0/2 | output lacks: does not promise interface |
| g03b_class_no_promise | FAIL BUILD-FAIL | 1 | 0.5 | 0/2 | output lacks: does not promise interface |
| h01_let_implicit | FAIL BUILD-FAIL | 1 | 0.45 | 0/2 | expected exit 0, got 1; stdout lacks: 27 |
| h02_reassign_implicit | FAIL BUILD-FAIL | 1 | 0.45 | 0/2 | expected exit 0, got 1; stdout lacks: 27; stdout lacks: 12 |
| h03_return_implicit | FAIL BUILD-FAIL | 1 | 0.51 | 0/2 | expected exit 0, got 1; stdout lacks: 48 |
| h03b_return_explicit_as | FAIL BUILD-FAIL | 1 | 0.45 | 0/2 | expected exit 0, got 1; stdout lacks: 48 |
| h03c_return_local_var | FAIL BUILD-FAIL | 1 | 0.49 | 0/2 | expected exit 0, got 1; stdout lacks: 48 |
| h03d_diag | PASS BUILD-FAIL | 1 | 0.43 | 0/2 |  |
| h04_return_in_if | FAIL BUILD-FAIL | 1 | 0.42 | 0/2 | expected exit 0, got 1; stdout lacks: 75; stdout lacks: 12 |
| h05_null_and_eq | FAIL BUILD-FAIL | 1 | 0.43 | 0/2 | expected exit 0, got 1; stdout lacks: 101; stdout lacks: 102; stdout lacks: 103; stdout la... |
| h05a_null_init | FAIL BUILD-FAIL | 1 | 0.42 | 0/2 | expected exit 0, got 1 |
| h05b_null_eq | FAIL BUILD-FAIL | 1 | 0.48 | 0/2 | expected exit 0, got 1; stdout lacks: 2 |
| h05bd_diag | PASS BUILD-FAIL | 1 | 0.47 | 0/2 |  |
| h05c_nonnull_ne | FAIL BUILD-FAIL | 1 | 0.44 | 0/2 | expected exit 0, got 1; stdout lacks: 3 |
| h05cd_diag | PASS BUILD-FAIL | 1 | 0.52 | 0/2 |  |
| h05d_same_obj_eq | FAIL BUILD-FAIL | 1 | 0.45 | 0/2 | expected exit 0, got 1 |
| h05e_assign_null | FAIL BUILD-FAIL | 1 | 0.52 | 0/2 | expected exit 0, got 1 |
| h06_eq_with_object_ptr | FAIL BUILD-FAIL | 1 | 0.47 | 0/2 | expected exit 0, got 1; stdout lacks: 201; stdout lacks: 202 |
| h07_let_no_promise | FAIL BUILD-FAIL | 1 | 0.51 | 0/2 | output lacks: Type mismatch |
| i01_implicit_argument | PASS | 0 | 0.08 | 0/0 |  |
| i02_explicit_only_no_implicit | PASS BUILD-FAIL | 1 | 0.45 | 0/3 |  |
| i03_implicit_also_explicit | PASS | 0 | 0.07 | 0/0 |  |
| i04_exact_beats_conversion | PASS | 0 | 0.08 | 0/0 |  |
| i05_implicit_outside | PASS | 0 | 0.08 | 0/0 |  |
| i06_implicit_wrong_return | PASS BUILD-FAIL | 1 | 0.54 | 0/2 |  |
| i07_two_args | PASS | 0 | 0.08 | 0/0 |  |
| j01_return_nullptr | FAIL BUILD-FAIL | 1 | 0.08 | 0/9 | expected exit 0, got 1 |
| j01b_return_null_keyword | FAIL BUILD-FAIL | 1 | 0.07 | 0/6 | expected exit 0, got 1 |
| j01c_return_nullptr_minimal | FAIL BUILD-FAIL | 1 | 0.08 | 0/3 | expected exit 0, got 1 |
| j02_return_in_loop | FAIL BUILD-FAIL | 1 | 0.08 | 0/9 | expected exit 0, got 1 |
| j02b_return_in_while | FAIL BUILD-FAIL | 1 | 0.52 | 0/5 | expected exit 0, got 1; stdout lacks: 16 |
| j03_safe_upcast_implicit | FAIL BUILD-FAIL | 1 | 0.45 | 0/6 | expected exit 0, got 1; stdout lacks: 16; stdout lacks: 16 |
| j03b_safe_upcast_explicit | FAIL BUILD-FAIL | 1 | 0.47 | 0/4 | expected exit 0, got 1; stdout lacks: 16 |
| j03c_safe_plain | PASS | 0 | 0.09 | 0/0 |  |
| j03d_nonsafe_upcast | FAIL BUILD-FAIL | 1 | 0.45 | 0/6 | expected exit 0, got 1; stdout lacks: 16 |
| j03e_safe_let_only | FAIL BUILD-FAIL | 1 | 0.49 | 0/7 | expected exit 0, got 1; stdout lacks: 16 |
| j03f_let_from_variable | FAIL BUILD-FAIL | 1 | 0.52 | 0/5 | expected exit 0, got 1 |
| j03g_arg_from_parameter | FAIL BUILD-FAIL | 1 | 0.46 | 0/4 | expected exit 0, got 1; stdout lacks: 16 |
| j04_safe_downcast_rejected | PASS BUILD-FAIL | 1 | 0.44 | 0/4 |  |
| j04b_downcast_outside_safe | FAIL BUILD-FAIL | 1 | 0.47 | 0/4 | expected exit 0, got 1 |
| m01_missing_method | PASS BUILD-FAIL | 1 | 0.52 | 0/2 |  |
| m02_wrong_return | PASS BUILD-FAIL | 1 | 0.45 | 0/2 |  |
| m03_wrong_param | PASS BUILD-FAIL | 1 | 0.46 | 0/2 |  |
| m04_inherited_counts | RECORDED BUILD-FAIL | 1 | 0.48 | 0/2 |  |
| m05_two_interfaces_two_errors | PASS BUILD-FAIL | 1 | 0.47 | 0/2 |  |
| m06_duplicate_promise | PASS BUILD-FAIL | 1 | 0.48 | 0/3 |  |
| m07_undeclared_interface | PASS BUILD-FAIL | 1 | 0.49 | 0/3 |  |
| m08_params_match | RECORDED BUILD-FAIL | 1 | 0.44 | 0/2 |  |
| n01_interface_class | RECORDED BUILD-FAIL | 1 | 0.55 | 0/2 |  |
| n02_struct_two_interfaces | RECORDED BUILD-FAIL | 1 | 0.46 | 0/2 |  |
| n03_free_form_and_base | RECORDED BUILD-FAIL | 1 | 0.08 | 0/4 |  |
| n04_interface_body | PASS BUILD-FAIL | 1 | 0.04 | 0/2 |  |
| n05_soft_keyword | RECORDED | 0 | 0.09 | 0/0 |  |

## c01_short_in_struct
_c01 - short form inside the struct_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## c02_full_in_struct
_c02 - full form inside the struct_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## c03_short_outside
_c03 - short form outside the struct_

status: **PASS**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## c04_full_outside
_c04 - full form outside the struct_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## c05_missing_hook
_c05 - no hook defined_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.51  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## c06_wrong_return
_c06 - full form with a different return type_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## c07_two_targets
_c07 - two conversions on one type_

status: **PASS**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK both
```

## c08_parameter_given
_c08 - hook declared with a parameter_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.04  warnings/errors: 0/2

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

status: **PASS**  exit: **0**  secs: 0.09  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK pointer
```

## c10_in_expression
_c10 - the hook inside a bigger expression and as an argument_

status: **PASS**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 43
calls=1
```

## e01_duplicate_hook
_e01 - duplicate hook_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.49  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## e02_safe_pointer_target
_e02 - hook with pointer target used in safe_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.5  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## e03_generic_hook
_e03 - generic type with a hook_

status: **RECORDED**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK
```

## e04_imported_type
_e04 - hook on a type from an imported module_

status: **RECORDED**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK
```

## e05_two_conversion_overloads
_e05 - two overloads that both fit only through conversion_

status: **RECORDED**  exit: **0**  secs: 0.09  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
i64
```

## e06_duplicate_in_struct
_e06 - duplicate hook inside the struct body_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.44  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## f01_class_upcast_call
_f01 - class upcast to I* and a call through it_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 27

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f01_class_upcast_call.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## f02_two_types_one_interface
_f02 - two types behind one interface, free-form `T can I;` for the struct_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.07  warnings/errors: 0/6
failed: expected exit 0, got 1; stdout lacks: 12
diagnostics (line, kind, message):
- L17 type error: Object type 'Sq' was not found in the scope
- L21 semantic error: Method 'Shape.area' not found in scope
- L22 semantic error: Method 'Shape.area' not found in scope
- L? semantic error: Type 'Rect' promises interface 'Shape' more than once
- L? runtime error: Cannot get reference to: 'a'

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f02_two_types_one_interface.os:10:1-7
   9 | 
  10 | struct Sq { s: i64; area() => i64 { return this.s * this.s; } }
     | ^^^^^^
  11 | Sq can Shape;
type error: Object type 'Sq' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f02_two_types_one_interface.os:17:17-28
  16 | function main() => int {
  17 |     let a: Sq = Sq { s: 4 };
     |                 ^^^^^^^^^^^
  18 |     let b: Rect = Rect { w: 3, h: 4 };
help: To resolve this:
1. Verify type 'Sq' is defined in scope 'main'
2. Check for correct namespace imports
3. Ensure type is declared before use
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f02_two_types_one_interface.os:21:21-28
  20 |     let q: Shape* = (&b) as Shape*;
  21 |     Console.println(p.area());
     |                     ^^^^^^^
  22 |     Console.println(q.area());
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f02_two_types_one_interface.os:22:21-28
  21 |     Console.println(p.area());
  22 |     Console.println(q.area());
     |                     ^^^^^^^
  23 |     return 0;
semantic error: Type 'Rect' promises interface 'Shape' more than once
help: To resolve this:
1. Keep a single `can Shape` for 'Rect'
runtime error: Cannot get reference to: 'a'
```

## f03_pass_to_function
_f03 - an I* passed to and used inside a function_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.42  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 27

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f03_pass_to_function.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## f04_downcast_back
_f04 - unchecked downcast I* to T*_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.43  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 3

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f04_downcast_back.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## f05_no_promise
_f05 - upcast of a type that does not promise the interface_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.48  warnings/errors: 0/2
failed: output lacks: does not promise interface

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f05_no_promise.os:9:1-7
   8 | 
   9 | struct Dog { n: i64; area() => i64 { return 1; } }
     | ^^^^^^
  10 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## f06_inherited_method
_f06 - the itable slot is an inherited method_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.46  warnings/errors: 0/2
failed: expected exit 0, got 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\f06_inherited_method.os:9:1-6
   8 | 
   9 | class Base { public area() => i64 { return 7; } }
     | ^^^^^
  10 | class Derived : Base can Shape { public n: i64; }
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## g01_implicit_arg
_g01 - implicit upcast in a call argument (no `as`)_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 27

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g01_implicit_arg.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## g02_implicit_two_types
_g02 - implicit upcast with a struct and a class, same function_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/5
failed: expected exit 0, got 1; stdout lacks: 16; stdout lacks: 27
diagnostics (line, kind, message):
- L19 semantic error: Method 'Shape.area' not found in scope
- L23 type error: Object type 'Sq' was not found in the scope
- L? semantic error: Type 'Circle' promises interface 'Shape' more than once
- L? runtime error: Cannot get reference to: 'a'

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g02_implicit_two_types.os:10:1-7
   9 | 
  10 | struct Sq { s: i64; area() => i64 { return this.s * this.s; } }
     | ^^^^^^
  11 | Sq can Shape;
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g02_implicit_two_types.os:19:21-28
  18 | function show(s: Shape*) => void {
  19 |     Console.println(s.area());
     |                     ^^^^^^^
  20 | }
type error: Object type 'Sq' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g02_implicit_two_types.os:23:17-28
  22 | function main() => int {
  23 |     let a: Sq = Sq { s: 4 };
     |                 ^^^^^^^^^^^
  24 |     let c: Circle = Circle { r: 3 };
help: To resolve this:
1. Verify type 'Sq' is defined in scope 'main'
2. Check for correct namespace imports
3. Ensure type is declared before use
semantic error: Type 'Circle' promises interface 'Shape' more than once
help: To resolve this:
1. Keep a single `can Shape` for 'Circle'
runtime error: Cannot get reference to: 'a'
```

## g03_implicit_no_promise
_g03 - passing a type that does not promise the interface, without `as`_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.51  warnings/errors: 0/2
failed: output lacks: does not promise interface

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03_implicit_no_promise.os:9:1-7
   8 | 
   9 | struct Dog { n: i64; area() => i64 { return 1; } }
     | ^^^^^^
  10 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## g03b_class_no_promise
_g03b - same as g03 but Dog is a class_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.5  warnings/errors: 0/2
failed: output lacks: does not promise interface

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\g03b_class_no_promise.os:9:1-6
   8 | 
   9 | class Dog { public n: i64; public area() => i64 { return 1; } }
     | ^^^^^
  10 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h01_let_implicit
_h01 - `let s: Shape* = &c;` without `as`_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 27

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h01_let_implicit.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h02_reassign_implicit
_h02 - `s = &b;` reassigns an interface pointer without `as`_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 27; stdout lacks: 12

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h02_reassign_implicit.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h03_return_implicit
_h03 - `return c;` from a function returning Shape*_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.51  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 48

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h03_return_implicit.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h03b_return_explicit_as
_h03b - `return (c) as Shape*;` (explicit as, no implicit conversion)_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 48

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h03b_return_explicit_as.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h03c_return_local_var
_h03c - `let t: Shape* = c as Shape*; return t;`_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.49  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 48

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h03c_return_local_var.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h03d_diag
_h03d - h03 plus a deliberate error in zz_force_error_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.43  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h03d_diag.os:8:1-6
   7 | 
   8 | class Circle can Shape {
     | ^^^^^
   9 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h04_return_in_if
_h04 - `return` upcast inside an `if` body_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.42  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 75; stdout lacks: 12

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h04_return_in_if.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05_null_and_eq
_h05 - nullptr init, `==` / `!=` on interface pointers, assigning nullptr_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.43  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 101; stdout lacks: 102; stdout lacks: 103; stdout lacks: 104; stdout lacks: 105

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05_null_and_eq.os:13:1-6
  12 | 
  13 | class Circle can Shape {
     | ^^^^^
  14 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05a_null_init
_h05a - `let n: Shape* = nullptr;` and nothing else_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.42  warnings/errors: 0/2
failed: expected exit 0, got 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05a_null_init.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05b_null_eq
_h05b - `n == nullptr` on a null interface pointer_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.48  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05b_null_eq.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05bd_diag
_h05bd - h05b plus a deliberate error_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05bd_diag.os:8:1-6
   7 | 
   8 | class Circle can Shape {
     | ^^^^^
   9 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05c_nonnull_ne
_h05c - `s != nullptr` on a real interface pointer_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.44  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 3

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05c_nonnull_ne.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05cd_diag
_h05cd - h05c plus a deliberate error_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05cd_diag.os:8:1-6
   7 | 
   8 | class Circle can Shape {
     | ^^^^^
   9 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05d_same_obj_eq
_h05d - `s == t` for two interface pointers to one object_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/2
failed: expected exit 0, got 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05d_same_obj_eq.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h05e_assign_null
_h05e - `s = nullptr;` then `s == nullptr`_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/2
failed: expected exit 0, got 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h05e_assign_null.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h06_eq_with_object_ptr
_h06 - `s == &c` compares an interface pointer with a Circle*_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/2
failed: expected exit 0, got 1; stdout lacks: 201; stdout lacks: 202

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h06_eq_with_object_ptr.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## h07_let_no_promise
_h07 - `let s: Shape* = &p;` where Plain does not promise Shape_

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.51  warnings/errors: 0/2
failed: output lacks: Type mismatch

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\h07_let_no_promise.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## i01_implicit_argument
_i01 - implicit conversion of a call argument_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## i02_explicit_only_no_implicit
_i02 - a plain 'can as' is NOT used on its own_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/3
diagnostics (line, kind, message):
- L? type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
- L? type error: Argument 0 type mismatch

stdout:
```
type error: Unsupported cast from '%Meters = type { i64 }' to 'i64'
type error: Argument 0 type mismatch
AOT Compilation completed.
Engine execution failed: Compilation reported 2 error(s); output is not valid.
```

## i03_implicit_also_explicit
_i03 - an implicit hook also works with 'as'_

status: **PASS**  exit: **0**  secs: 0.07  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## i04_exact_beats_conversion
_i04 - an exact overload wins over a conversion_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
exact
```

## i05_implicit_outside
_i05 - implicit hook written outside the struct, short form_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 42
```

## i06_implicit_wrong_return
_i06 - implicit hook with a different return type_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.54  warnings/errors: 0/2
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
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## i07_two_args
_i07 - two converted arguments and one plain_

status: **PASS**  exit: **0**  secs: 0.08  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK 53
```

## j01_return_nullptr

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/9
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L21 type error: Symbol 'c' was not found in the scope
- L21 semantic error: Callable 'pick' not found
- L22 type error: Symbol 'c' was not found in the scope
- L22 semantic error: Callable 'pick' not found
- L23 semantic error: Method 'Shape.area' not found in scope
- L26 semantic error: Variable 'b' not found in scope
- L26 semantic error: The lhs value is invalid
- L26 runtime error: Failed to generate code for condition #1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:21:22-23
  20 | let c = Circle { r: 3 };
  21 | let a: Shape* = pick(&c, 1);
     |                      ^
  22 | let b: Shape* = pick(&c, 0);
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'pick' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:21:17-28
  20 | let c = Circle { r: 3 };
  21 | let a: Shape* = pick(&c, 1);
     |                 ^^^^^^^^^^^
  22 | let b: Shape* = pick(&c, 0);
help: To resolve this:
1. Verify function 'pick' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:22:22-23
  21 | let a: Shape* = pick(&c, 1);
  22 | let b: Shape* = pick(&c, 0);
     |                      ^
  23 | Console.println(a.area());
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'pick' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:22:17-28
  21 | let a: Shape* = pick(&c, 1);
  22 | let b: Shape* = pick(&c, 0);
     |                 ^^^^^^^^^^^
  23 | Console.println(a.area());
help: To resolve this:
1. Verify function 'pick' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:23:17-24
  22 | let b: Shape* = pick(&c, 0);
  23 | Console.println(a.area());
     |                 ^^^^^^^
  24 | let one: i64 = 1;
semantic error: Variable 'b' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:26:5-7
  25 | let zero: i64 = 0;
  26 | if (b == nullptr) { Console.println(one); } else { Console.println(zero); }
     |     ^^
  27 | <line not found>
help: Verify the variable is declared and in scope
semantic error: The lhs value is invalid
runtime error: Failed to generate code for condition #1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01_return_nullptr.os:26:7-8
  25 | let zero: i64 = 0;
  26 | if (b == nullptr) { Console.println(one); } else { Console.println(zero); }
     |       ^
  27 | <line not found>
```

## j01b_return_null_keyword

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.07  warnings/errors: 0/6
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L22 type error: Symbol 'c' was not found in the scope
- L22 semantic error: Callable 'pick' not found
- L25 semantic error: Variable 'b' not found in scope
- L25 semantic error: The lhs value is invalid
- L25 runtime error: Failed to generate code for condition #1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01b_return_null_keyword.os:11:1-6
  10 | 
  11 | class Circle can Shape {
     | ^^^^^
  12 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01b_return_null_keyword.os:22:22-23
  21 | let c = Circle { r: 3 };
  22 | let b: Shape* = pick(&c, 0);
     |                      ^
  23 | let one: i64 = 1;
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'pick' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01b_return_null_keyword.os:22:17-28
  21 | let c = Circle { r: 3 };
  22 | let b: Shape* = pick(&c, 0);
     |                 ^^^^^^^^^^^
  23 | let one: i64 = 1;
help: To resolve this:
1. Verify function 'pick' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
semantic error: Variable 'b' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01b_return_null_keyword.os:25:5-7
  24 | let zero: i64 = 0;
  25 | if (b == nullptr) { Console.println(one); } else { Console.println(zero); }
     |     ^^
  26 | <line not found>
help: Verify the variable is declared and in scope
semantic error: The lhs value is invalid
runtime error: Failed to generate code for condition #1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01b_return_null_keyword.os:25:7-8
  24 | let zero: i64 = 0;
  25 | if (b == nullptr) { Console.println(one); } else { Console.println(zero); }
     |       ^
  26 | <line not found>
```

## j01c_return_nullptr_minimal

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/3
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L19 type error: Symbol 'n' could not be resolved in scope 'temp'
- L19 runtime error: Failed to evaluate if condition 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01c_return_nullptr_minimal.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'n' could not be resolved in scope 'temp'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01c_return_nullptr_minimal.os:19:5-7
  18 | let zero: i64 = 0;
  19 | if (n == nullptr) { Console.println(one); } else { Console.println(zero); }
     |     ^^
  20 | <line not found>
help: To resolve this:
1. Check spelling of 'n'
2. Verify symbol is declared
3. Check import/namespace requirements
runtime error: Failed to evaluate if condition 1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j01c_return_nullptr_minimal.os:19:7-8
  18 | let zero: i64 = 0;
  19 | if (n == nullptr) { Console.println(one); } else { Console.println(zero); }
     |       ^
  20 | <line not found>
```

## j02_return_in_loop

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/9
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L23 type error: Symbol 'c' was not found in the scope
- L23 semantic error: Callable 'find' not found
- L24 type error: Symbol 'c' was not found in the scope
- L24 semantic error: Callable 'find' not found
- L25 semantic error: Method 'Shape.area' not found in scope
- L28 semantic error: Variable 'miss' not found in scope
- L28 semantic error: The lhs value is invalid
- L28 runtime error: Failed to generate code for condition #1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:23:24-25
  22 | let c = Circle { r: 3 };
  23 | let hit: Shape* = find(&c, 2);
     |                        ^
  24 | let miss: Shape* = find(&c, 9);
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'find' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:23:19-30
  22 | let c = Circle { r: 3 };
  23 | let hit: Shape* = find(&c, 2);
     |                   ^^^^^^^^^^^
  24 | let miss: Shape* = find(&c, 9);
help: To resolve this:
1. Verify function 'find' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:24:25-26
  23 | let hit: Shape* = find(&c, 2);
  24 | let miss: Shape* = find(&c, 9);
     |                         ^
  25 | Console.println(hit.area());
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'find' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:24:20-31
  23 | let hit: Shape* = find(&c, 2);
  24 | let miss: Shape* = find(&c, 9);
     |                    ^^^^^^^^^^^
  25 | Console.println(hit.area());
help: To resolve this:
1. Verify function 'find' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:25:17-26
  24 | let miss: Shape* = find(&c, 9);
  25 | Console.println(hit.area());
     |                 ^^^^^^^^^
  26 | let one: i64 = 1;
semantic error: Variable 'miss' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:28:5-10
  27 | let zero: i64 = 0;
  28 | if (miss == nullptr) { Console.println(one); } else { Console.println(zero); }
     |     ^^^^^
  29 | <line not found>
help: Verify the variable is declared and in scope
semantic error: The lhs value is invalid
runtime error: Failed to generate code for condition #1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02_return_in_loop.os:28:10-11
  27 | let zero: i64 = 0;
  28 | if (miss == nullptr) { Console.println(one); } else { Console.println(zero); }
     |          ^
  29 | <line not found>
```

## j02b_return_in_while

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/5
failed: expected exit 0, got 1; stdout lacks: 16
diagnostics (line, kind, message):
- L24 type error: Symbol 'c' was not found in the scope
- L24 semantic error: Callable 'first' not found
- L25 semantic error: Method 'Shape.area' not found in scope

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02b_return_in_while.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02b_return_in_while.os:24:23-24
  23 | let c = Circle { r: 4 };
  24 | let s: Shape* = first(&c);
     |                       ^
  25 | Console.println(s.area());
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'first' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02b_return_in_while.os:24:17-26
  23 | let c = Circle { r: 4 };
  24 | let s: Shape* = first(&c);
     |                 ^^^^^^^^^
  25 | Console.println(s.area());
help: To resolve this:
1. Verify function 'first' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j02b_return_in_while.os:25:17-24
  24 | let s: Shape* = first(&c);
  25 | Console.println(s.area());
     |                 ^^^^^^^
  26 | <line not found>
AOT Compilation completed.
Engine execution failed: Compilation reported 4 error(s); output is not valid.
```

## j03_safe_upcast_implicit

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/6
failed: expected exit 0, got 1; stdout lacks: 16; stdout lacks: 16
diagnostics (line, kind, message):
- L27 type error: Symbol 'c' was not found in the scope
- L27 semantic error: Callable 'viaLet' not found
- L28 type error: Symbol 'c' was not found in the scope
- L28 semantic error: Callable 'viaArg' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03_safe_upcast_implicit.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03_safe_upcast_implicit.os:27:24-25
  26 | let c = Circle { r: 4 };
  27 | Console.println(viaLet(&c));
     |                        ^
  28 | Console.println(viaArg(&c));
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaLet' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03_safe_upcast_implicit.os:27:17-26
  26 | let c = Circle { r: 4 };
  27 | Console.println(viaLet(&c));
     |                 ^^^^^^^^^
  28 | Console.println(viaArg(&c));
help: To resolve this:
1. Verify function 'viaLet' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03_safe_upcast_implicit.os:28:24-25
  27 | Console.println(viaLet(&c));
  28 | Console.println(viaArg(&c));
     |                        ^
  29 | <line not found>
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaArg' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03_safe_upcast_implicit.os:28:17-26
  27 | Console.println(viaLet(&c));
  28 | Console.println(viaArg(&c));
     |                 ^^^^^^^^^
  29 | <line not found>
help: To resolve this:
1. Verify function 'viaArg' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 5 error(s); output is not valid.
```

## j03b_safe_upcast_explicit

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/4
failed: expected exit 0, got 1; stdout lacks: 16
diagnostics (line, kind, message):
- L22 type error: Symbol 'c' was not found in the scope
- L22 semantic error: Callable 'viaAs' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03b_safe_upcast_explicit.os:11:1-6
  10 | 
  11 | class Circle can Shape {
     | ^^^^^
  12 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03b_safe_upcast_explicit.os:22:23-24
  21 | let c = Circle { r: 4 };
  22 | Console.println(viaAs(&c));
     |                       ^
  23 | <line not found>
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaAs' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03b_safe_upcast_explicit.os:22:17-25
  21 | let c = Circle { r: 4 };
  22 | Console.println(viaAs(&c));
     |                 ^^^^^^^^
  23 | <line not found>
help: To resolve this:
1. Verify function 'viaAs' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 3 error(s); output is not valid.
```

## j03c_safe_plain

status: **PASS**  exit: **0**  secs: 0.09  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
7
```

## j03d_nonsafe_upcast

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/6
failed: expected exit 0, got 1; stdout lacks: 16
diagnostics (line, kind, message):
- L26 type error: Symbol 'c' was not found in the scope
- L26 semantic error: Callable 'viaLet' not found
- L27 type error: Symbol 'c' was not found in the scope
- L27 semantic error: Callable 'viaArg' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03d_nonsafe_upcast.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03d_nonsafe_upcast.os:26:24-25
  25 | let c = Circle { r: 4 };
  26 | Console.println(viaLet(&c));
     |                        ^
  27 | Console.println(viaArg(&c));
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaLet' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03d_nonsafe_upcast.os:26:17-26
  25 | let c = Circle { r: 4 };
  26 | Console.println(viaLet(&c));
     |                 ^^^^^^^^^
  27 | Console.println(viaArg(&c));
help: To resolve this:
1. Verify function 'viaLet' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03d_nonsafe_upcast.os:27:24-25
  26 | Console.println(viaLet(&c));
  27 | Console.println(viaArg(&c));
     |                        ^
  28 | <line not found>
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaArg' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03d_nonsafe_upcast.os:27:17-26
  26 | Console.println(viaLet(&c));
  27 | Console.println(viaArg(&c));
     |                 ^^^^^^^^^
  28 | <line not found>
help: To resolve this:
1. Verify function 'viaArg' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 5 error(s); output is not valid.
```

## j03e_safe_let_only

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.49  warnings/errors: 0/7
failed: expected exit 0, got 1; stdout lacks: 16
diagnostics (line, kind, message):
- L20 type error: Symbol 'c' was not found in the scope
- L20 semantic error: Callable 'viaLet' not found
- L21 semantic error: Variable 'r' not found in scope
- L? semantic error: [IRGenerator] Failed to generate code for argument: Variable: r
- L? type error: Argument count mismatch for 'Console.println(Int64)'

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03e_safe_let_only.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03e_safe_let_only.os:20:21-22
  19 | let c = Circle { r: 4 };
  20 | let r: i64 = viaLet(&c);
     |                     ^
  21 | Console.println(r);
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaLet' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03e_safe_let_only.os:20:14-24
  19 | let c = Circle { r: 4 };
  20 | let r: i64 = viaLet(&c);
     |              ^^^^^^^^^^
  21 | Console.println(r);
help: To resolve this:
1. Verify function 'viaLet' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
semantic error: Variable 'r' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03e_safe_let_only.os:21:17
  20 | let r: i64 = viaLet(&c);
  21 | Console.println(r);
     |                 ^
  22 | <line not found>
help: Verify the variable is declared and in scope
semantic error: [IRGenerator] Failed to generate code for argument: Variable: r
type error: Argument count mismatch for 'Console.println(Int64)'
AOT Compilation completed.
Engine execution failed: Compilation reported 6 error(s); output is not valid.
```

## j03f_let_from_variable

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/5
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L? type error: Symbol 'c' was not found in the scope
- L17 semantic error: Variable 'p' not found in scope
- L18 semantic error: Method 'Shape.area' not found in scope

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03f_let_from_variable.os:10:1-6
   9 | 
  10 | class Circle can Shape {
     | ^^^^^
  11 |     public r: i64;
type error: Symbol 'c' was not found in the scope
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Variable 'p' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03f_let_from_variable.os:17:17-18
  16 | let p: Circle* = &c;
  17 | let s: Shape* = p;
     |                 ^
  18 | Console.println(s.area());
help: Verify the variable is declared and in scope
semantic error: Method 'Shape.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03f_let_from_variable.os:18:17-24
  17 | let s: Shape* = p;
  18 | Console.println(s.area());
     |                 ^^^^^^^
  19 | <line not found>
AOT Compilation completed.
Engine execution failed: Compilation reported 4 error(s); output is not valid.
```

## j03g_arg_from_parameter

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.46  warnings/errors: 0/4
failed: expected exit 0, got 1; stdout lacks: 16
diagnostics (line, kind, message):
- L21 type error: Symbol 'c' was not found in the scope
- L21 semantic error: Callable 'viaArg' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03g_arg_from_parameter.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'c' was not found in the scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03g_arg_from_parameter.os:21:24-25
  20 | let c = Circle { r: 4 };
  21 | Console.println(viaArg(&c));
     |                        ^
  22 | <line not found>
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'viaArg' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j03g_arg_from_parameter.os:21:17-26
  20 | let c = Circle { r: 4 };
  21 | Console.println(viaArg(&c));
     |                 ^^^^^^^^^
  22 | <line not found>
help: To resolve this:
1. Verify function 'viaArg' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 3 error(s); output is not valid.
```

## j04_safe_downcast_rejected

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.44  warnings/errors: 0/4
diagnostics (line, kind, message):
- L? type error: Symbol 'c' was not found in the scope
- L20 semantic error: Callable 'down' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:8:1-6
   7 | 
   8 | class Circle can Shape {
     | ^^^^^
   9 |     public r: i64;
type error: Symbol 'c' was not found in the scope
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'down' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04_safe_downcast_rejected.os:20:17-23
  19 | let s: Shape* = &c;
  20 | Console.println(down(s));
     |                 ^^^^^^
  21 | <line not found>
help: To resolve this:
1. Verify function 'down' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 3 error(s); output is not valid.
```

## j04b_downcast_outside_safe

status: **FAIL BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/4
failed: expected exit 0, got 1
diagnostics (line, kind, message):
- L? type error: Symbol 'c' was not found in the scope
- L21 semantic error: Callable 'down' not found

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04b_downcast_outside_safe.os:9:1-6
   8 | 
   9 | class Circle can Shape {
     | ^^^^^
  10 |     public r: i64;
type error: Symbol 'c' was not found in the scope
help: To resolve this:
1. Check spelling of 'c'
2. Verify variable exists in scope
3. Check declaration order
semantic error: Callable 'down' not found
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\j04b_downcast_outside_safe.os:21:17-23
  20 | let s: Shape* = &c;
  21 | Console.println(down(s));
     |                 ^^^^^^
  22 | <line not found>
help: To resolve this:
1. Verify function 'down' is defined
2. Check for correct scope or namespace
3. Ensure proper import or module inclusion
AOT Compilation completed.
Engine execution failed: Compilation reported 3 error(s); output is not valid.
```

## m01_missing_method
_m01 - promised method is missing_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.52  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m01_missing_method.os:7:1-7
   6 | interface Shape { area() => f64; }
   7 | struct Sq can Shape { side: f64; }
     | ^^^^^^
   8 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## m02_wrong_return
_m02 - method has the wrong return type_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.45  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m02_wrong_return.os:7:1-7
   6 | interface Shape { area() => f64; }
   7 | struct Sq can Shape { side: f64; area() => i64 { return 1; } }
     | ^^^^^^
   8 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## m03_wrong_param
_m03 - method has the wrong parameter type_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.46  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Scaler' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m03_wrong_param.os:7:1-7
   6 | interface Scaler { scale(f: f64) => void; }
   7 | struct Sq can Scaler { side: f64; scale(f: i64) => void { } }
     | ^^^^^^
   8 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## m04_inherited_counts
_m04 - a method inherited from the base class satisfies the interface_

status: **RECORDED BUILD-FAIL**  exit: **1**  secs: 0.48  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m04_inherited_counts.os:6:1-6
   5 | interface Shape { area() => f64; }
   6 | class Base { public area() => f64 { return 2.0; } }
     | ^^^^^
   7 | class D : Base can Shape { }
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## m05_two_interfaces_two_errors
_m05 - two promised interfaces, both unmet_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.47  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m05_two_interfaces_two_errors.os:7:1-10
   6 | interface Shape { area() => f64; }
   7 | interface Named { id() => i64; }
     | ^^^^^^^^^
   8 | struct Sq can Shape, Named { side: f64; }
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## m06_duplicate_promise
_m06 - same interface listed twice_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.48  warnings/errors: 0/3
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' promises interface 'Shape' more than once

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m06_duplicate_promise.os:7:1-7
   6 | interface Shape { area() => f64; }
   7 | struct Sq can Shape, Shape { side: f64; area() => f64 { return 1.0; } }
     | ^^^^^^
   8 | 
semantic error: Type 'Sq' promises interface 'Shape' more than once
help: To resolve this:
1. Keep a single `can Shape` for 'Sq'
AOT Compilation completed.
Engine execution failed: Compilation reported 2 error(s); output is not valid.
```

## m07_undeclared_interface
_m07 - promised interface does not exist_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.49  warnings/errors: 0/3
diagnostics (line, kind, message):
- L? semantic error: Type 'Sq' promises interface 'Nope', which is not declared
- L? semantic error: Type 'Sq' promises interface 'Nope' more than once

stdout:
```
semantic error: Type 'Sq' promises interface 'Nope', which is not declared
help: To resolve this:
1. Declare `interface Nope { ... }`
2. Or fix the interface name after `can`
semantic error: Type 'Sq' promises interface 'Nope' more than once
help: To resolve this:
1. Keep a single `can Nope` for 'Sq'
AOT Compilation completed.
Engine execution failed: Compilation reported 2 error(s); output is not valid.
```

## m08_params_match
_m08 - method with parameters matches exactly_

status: **RECORDED BUILD-FAIL**  exit: **1**  secs: 0.44  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Scaler' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\m08_params_match.os:6:1-7
   5 | interface Scaler { scale(f: f64, n: i64) => f64; }
   6 | struct Sq can Scaler {
     | ^^^^^^
   7 |     side: f64;
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## n01_interface_class
_n01 - interface declared, class promises it (header form)_

status: **RECORDED BUILD-FAIL**  exit: **1**  secs: 0.55  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n01_interface_class.os:7:1-6
   6 | 
   7 | class Circle can Shape {
     | ^^^^^
   8 |     public area() => f64 { return 3.0; }
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## n02_struct_two_interfaces
_n02 - struct promises two interfaces (header form)_

status: **RECORDED BUILD-FAIL**  exit: **1**  secs: 0.46  warnings/errors: 0/2

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:6:1-10
   5 | interface Shape { area() => f64; }
   6 | interface Named { id() => i64; }
     | ^^^^^^^^^
   7 | 
AOT Compilation completed.
Engine execution failed: Compilation reported 1 error(s); output is not valid.
```

## n03_free_form_and_base
_n03 - promise after the type, and `class D : Base can I`_

status: **RECORDED BUILD-FAIL**  exit: **1**  secs: 0.08  warnings/errors: 0/4
diagnostics (line, kind, message):
- L20 type error: Type 'Sq' is not a user-defined type.
- L22 semantic error: Method 'Sq.area' not found in scope
- L22 runtime error: Failed to evaluate if condition 1

stdout:
```
syntax error: Interface 'Shape' is already declared.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:7:1-7
   6 | 
   7 | struct Sq {
     | ^^^^^^
   8 |     side: f64;
type error: Type 'Sq' is not a user-defined type.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:20:5-17
  19 |     let s: Sq;
  20 |     s.side = 3.0;
     |     ^^^^^^^^^^^^
  21 |     let d = D();
semantic error: Method 'Sq.area' not found in scope
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:22:9-18
  21 |     let d = D();
  22 |     if (s.area() == 9.0 && d.area() == 5.0 && d.tag() == 1) { Console.println("OK"); return 0; }
     |         ^^^^^^^^^
  23 |     Console.println("wrong value");
runtime error: Failed to evaluate if condition 1
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:22:44-45
  21 |     let d = D();
  22 |     if (s.area() == 9.0 && d.area() == 5.0 && d.tag() == 1) { Console.println("OK"); return 0; }
     |                                            ^
  23 |     Console.println("wrong value");
```

## n04_interface_body
_n04 - interface member with a body_

status: **PASS BUILD-FAIL**  exit: **1**  secs: 0.04  warnings/errors: 0/2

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

status: **RECORDED**  exit: **0**  secs: 0.09  warnings/errors: 0/0

stdout:
```
AOT Compilation completed.
OK
```

