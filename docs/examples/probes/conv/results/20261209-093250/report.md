# Probe report 20261209-093250

- engine: C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe
- version: Omniscript version 1.0.0
- mode: jit   engine args:    probes: 28

| probe | status | exit | secs | warn/err | note |
|---|---|---|---|---|---|
| c01_short_in_struct | PASS | 0 | 0.25 | 0/0 |  |
| c02_full_in_struct | PASS | 0 | 0.23 | 0/0 |  |
| c03_short_outside | PASS | 0 | 0.25 | 0/0 |  |
| c04_full_outside | PASS | 0 | 0.24 | 0/0 |  |
| c05_missing_hook | PASS | 1 | 0.09 | 0/2 |  |
| c06_wrong_return | PASS | 1 | 0.09 | 0/2 |  |
| c07_two_targets | PASS | 0 | 0.24 | 0/0 |  |
| c08_parameter_given | PASS | 1 | 0.05 | 0/2 |  |
| c09_pointer_source | PASS | 0 | 0.23 | 0/0 |  |
| c10_in_expression | PASS | 0 | 0.22 | 0/0 |  |
| e01_duplicate_hook | PASS | 1 | 0.08 | 0/2 |  |
| e02_safe_pointer_target | PASS | 1 | 0.08 | 0/2 |  |
| e03_generic_hook | RECORDED | 0 | 0.21 | 0/0 |  |
| e04_imported_type | RECORDED | 0 | 0.22 | 0/0 |  |
| e05_two_conversion_overloads | RECORDED | 0 | 0.21 | 0/0 |  |
| e06_duplicate_in_struct | PASS | 1 | 0.08 | 0/2 |  |
| i01_implicit_argument | PASS | 0 | 0.22 | 0/0 |  |
| i02_explicit_only_no_implicit | PASS | 1 | 0.07 | 0/3 |  |
| i03_implicit_also_explicit | PASS | 0 | 0.21 | 0/0 |  |
| i04_exact_beats_conversion | PASS | 0 | 0.22 | 0/0 |  |
| i05_implicit_outside | PASS | 0 | 0.21 | 0/0 |  |
| i06_implicit_wrong_return | PASS | 1 | 0.08 | 0/2 |  |
| i07_two_args | PASS | 0 | 0.27 | 0/0 |  |
| n01_interface_class | RECORDED | 1 | 0.04 | 0/5 |  |
| n02_struct_two_interfaces | RECORDED | 1 | 0.05 | 0/8 |  |
| n03_free_form_and_base | RECORDED | 1 | 0.04 | 0/3 |  |
| n04_interface_body | PASS | 1 | 0.04 | 0/7 |  |
| n05_soft_keyword | RECORDED | 0 | 0.23 | 0/0 |  |

## c01_short_in_struct
_c01 - short form inside the struct_

status: **PASS**  exit: **0**  secs: 0.25  warnings/errors: 0/0

stdout:
```
OK 42
```

## c02_full_in_struct
_c02 - full form inside the struct_

status: **PASS**  exit: **0**  secs: 0.23  warnings/errors: 0/0

stdout:
```
OK 42
```

## c03_short_outside
_c03 - short form outside the struct_

status: **PASS**  exit: **0**  secs: 0.25  warnings/errors: 0/0

stdout:
```
OK 42
```

## c04_full_outside
_c04 - full form outside the struct_

status: **PASS**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
OK 42
```

## c05_missing_hook
_c05 - no hook defined_

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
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

status: **PASS**  exit: **1**  secs: 0.09  warnings/errors: 0/2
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

status: **PASS**  exit: **0**  secs: 0.24  warnings/errors: 0/0

stdout:
```
OK both
```

## c08_parameter_given
_c08 - hook declared with a parameter_

status: **PASS**  exit: **1**  secs: 0.05  warnings/errors: 0/2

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

status: **PASS**  exit: **0**  secs: 0.23  warnings/errors: 0/0

stdout:
```
OK pointer
```

## c10_in_expression
_c10 - the hook inside a bigger expression and as an argument_

status: **PASS**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
OK 43
calls=1
```

## e01_duplicate_hook
_e01 - duplicate hook_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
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

status: **RECORDED**  exit: **0**  secs: 0.21  warnings/errors: 0/0

stdout:
```
OK
```

## e04_imported_type
_e04 - hook on a type from an imported module_

status: **RECORDED**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
OK
```

## e05_two_conversion_overloads
_e05 - two overloads that both fit only through conversion_

status: **RECORDED**  exit: **0**  secs: 0.21  warnings/errors: 0/0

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

## i01_implicit_argument
_i01 - implicit conversion of a call argument_

status: **PASS**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
OK 42
```

## i02_explicit_only_no_implicit
_i02 - a plain 'can as' is NOT used on its own_

status: **PASS**  exit: **1**  secs: 0.07  warnings/errors: 0/3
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

status: **PASS**  exit: **0**  secs: 0.21  warnings/errors: 0/0

stdout:
```
OK 42
```

## i04_exact_beats_conversion
_i04 - an exact overload wins over a conversion_

status: **PASS**  exit: **0**  secs: 0.22  warnings/errors: 0/0

stdout:
```
exact
```

## i05_implicit_outside
_i05 - implicit hook written outside the struct, short form_

status: **PASS**  exit: **0**  secs: 0.21  warnings/errors: 0/0

stdout:
```
OK 42
```

## i06_implicit_wrong_return
_i06 - implicit hook with a different return type_

status: **PASS**  exit: **1**  secs: 0.08  warnings/errors: 0/2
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

status: **PASS**  exit: **0**  secs: 0.27  warnings/errors: 0/0

stdout:
```
OK 53
```

## n01_interface_class
_n01 - interface declared, class promises it (header form)_

status: **RECORDED**  exit: **1**  secs: 0.04  warnings/errors: 0/5

stdout:
```
syntax error: Expected ',' or 'RightBrace', found 'Semicolon'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n01_interface_class.os:5:19-32
   4 | 
   5 | interface Shape { area() => f64; }
     |                   ^^^^^^^^^^^^^
   6 | 
help: To resolve this:
1. Separate arguments with ',' or close with '%s'
2. Check argument list syntax
3. Ensure valid argument declarations
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n01_interface_class.os:5:34
   4 | 
   5 | interface Shape { area() => f64; }
     |                                  ^
   6 | 
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
syntax error: Expected token type: LeftBrace, found 'Identifier'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n01_interface_class.os:7:14
   6 | 
   7 | class Circle can Shape {
     |              ^
   8 |     public area() => f64 { return 3.0; }
help: To resolve this:
1. Ensure the correct token is used
2. Check syntax around line 7, column 14
3. 
syntax error: Expected token type: Identifier, found 'LeftBrace'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n01_interface_class.os:7:24
   6 | 
   7 | class Circle can Shape {
     |                        ^
   8 |     public area() => f64 { return 3.0; }
help: To resolve this:
1. Ensure the correct token is used
2. Check syntax around line 7, column 24
3. Expected identifier in class body.
Engine execution failed: Parsing failed with 4 error(s); nothing was compiled or executed.
```

## n02_struct_two_interfaces
_n02 - struct promises two interfaces (header form)_

status: **RECORDED**  exit: **1**  secs: 0.05  warnings/errors: 0/8

stdout:
```
syntax error: Expected ',' or 'RightBrace', found 'Semicolon'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:5:19-32
   4 | 
   5 | interface Shape { area() => f64; }
     |                   ^^^^^^^^^^^^^
   6 | interface Named { id() => i64; }
help: To resolve this:
1. Separate arguments with ',' or close with '%s'
2. Check argument list syntax
3. Ensure valid argument declarations
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:5:34
   4 | 
   5 | interface Shape { area() => f64; }
     |                                  ^
   6 | interface Named { id() => i64; }
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
syntax error: Expected ',' or 'RightBrace', found 'Semicolon'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:6:19-30
   5 | interface Shape { area() => f64; }
   6 | interface Named { id() => i64; }
     |                   ^^^^^^^^^^^
   7 | 
help: To resolve this:
1. Separate arguments with ',' or close with '%s'
2. Check argument list syntax
3. Ensure valid argument declarations
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:6:32
   5 | interface Shape { area() => f64; }
   6 | interface Named { id() => i64; }
     |                                ^
   7 | 
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
syntax error: Expected token type: LeftBrace, found 'Identifier'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:8:11
   7 | 
   8 | struct Sq can Shape, Named {
     |           ^
   9 |     side: f64;
help: To resolve this:
1. Ensure the correct token is used
2. Check syntax around line 8, column 11
3. 
syntax error: Field 'Shape' in struct 'Sq' needs a type (': Type') or an initial value.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:8:20-21
   7 | 
   8 | struct Sq can Shape, Named {
     |                    ^
   9 |     side: f64;
syntax error: Expected token type: RightBrace, found 'EOI'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n02_struct_two_interfaces.os:21:1
  20 | }
  21 | <line not found>
     | ^
  22 | <line not found>
help: To resolve this:
1. Ensure the correct token is used
2. Check syntax around line 21, column 1
3. 
Engine execution failed: Parsing failed with 7 error(s); nothing was compiled or executed.
```

## n03_free_form_and_base
_n03 - promise after the type, and `class D : Base can I`_

status: **RECORDED**  exit: **1**  secs: 0.04  warnings/errors: 0/3

stdout:
```
syntax error: Expected ',' or 'RightBrace', found 'Semicolon'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:5:19-32
   4 | 
   5 | interface Shape { area() => f64; }
     |                   ^^^^^^^^^^^^^
   6 | 
help: To resolve this:
1. Separate arguments with ',' or close with '%s'
2. Check argument list syntax
3. Ensure valid argument declarations
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n03_free_form_and_base.os:5:34
   4 | 
   5 | interface Shape { area() => f64; }
     |                                  ^
   6 | 
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
Engine execution failed: Parsing failed with 2 error(s); nothing was compiled or executed.
```

## n04_interface_body
_n04 - interface member with a body_

status: **PASS**  exit: **1**  secs: 0.04  warnings/errors: 0/7

stdout:
```
syntax error: Unexpected token 'return' in expression.
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:35-40
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                                   ^^^^^
   7 | 
syntax error: Invalid argument expression
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:35-42
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                                   ^^^^^^^
   7 | 
help: To resolve this:
1. Provide a valid expression
2. Check expression syntax
3. Ensure valid literals or identifiers
syntax error: Failed to parse constructor call arguments
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:19
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                   ^
   7 | 
help: To resolve this:
1. Verify argument syntax
2. Check for valid expressions
3. Ensure proper braces
syntax error: Expected ',' or 'RightBrace', found 'FloatLiteral'
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:19-42
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                   ^^^^^^^^^^^^^^^^^^^^^^^
   7 | 
help: To resolve this:
1. Separate arguments with ',' or close with '%s'
2. Check argument list syntax
3. Ensure valid argument declarations
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:47
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                                               ^
   7 | 
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
syntax error: Failed to parse statement (in parseProgram at src/Parser/Parser.cpp:126)
  --> C:\dev\omniscript\omniscript\docs\examples\probes\conv\n04_interface_body.os:6:49
   5 | 
   6 | interface Shape { area() => f64 { return 1.0; } }
     |                                                 ^
   7 | 
help: To resolve this:
1. Verify statement syntax
2. Check for valid statement types
3. Ensure proper declaration
Engine execution failed: Parsing failed with 6 error(s); nothing was compiled or executed.
```

## n05_soft_keyword
_n05 - `interface` stays an ordinary name elsewhere_

status: **RECORDED**  exit: **0**  secs: 0.23  warnings/errors: 0/0

stdout:
```
OK
```

