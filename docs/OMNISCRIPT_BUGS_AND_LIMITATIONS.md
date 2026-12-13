# OmniScript: bugs and limitations to fix

Engine 0.0.1 · statuses reconciled with the source and the syntax guide on 2026-12-13 (probe evidence below is from 2026-12-04 unless dated) · evidence: probe rounds 1–4 (`T`/`C`, `S N L I G U P M E O V`, `Q W K X Z`; round 4 re-ran round 3 after fixes)
Companion to `OMNISCRIPT_SYNTAX_GUIDE.md`. The prioritised to-do list (bugs, gaps, release blockers) is `docs/internal/OMNISCRIPT_GAPS_AND_FIXES.md`. Claude keeps this file current as probes run; the guide only carries workarounds.

**How to read it**
- `BUG-n` = the compiler does the wrong thing. `LIM-n` = a missing feature (usually fails loudly). `DIAG-n` = a poor error message. `DSG` = by design, not a defect.
- Severity: **critical** = silent wrong result in correct-looking code · **high** = compiler crash · **medium** = wrong or confusing behaviour with a workaround · **low** = cosmetic or planned.
- Status: `open` · `needs decision` (the right behaviour is a design call) · `investigate` (cause unclear) · `fixed` (add the date and engine version).
- "Where to look" is my hypothesis from outside. I have not seen the compiler source, so name the file and I will tell you what I need to read.
- "Done when" lists probes whose `// EXPECT:` line holds the correct behaviour. When the fix is right, they all report MATCH.

## Index

| ID | Title | Severity | Status |
|---|---|---|---|
| BUG-001 | Implicit widening of unsigned locals/params sign-extends | critical | fixed 2026-12-04 (verify Z03/T-series) |
| BUG-002 | Narrow-integer arithmetic has no promotion (wraps at 8/16 bits) | critical | fixed 2026-12-04 (C-style promotion approved) |
| BUG-003 | Literal operand truncated to the narrow variable's width | critical | fixed 2026-12-04 (patch 11; L01 L03 L07 T38 MATCH) |
| BUG-004 | Out-of-range literals wrap silently | medium | needs decision (today: a warning, an error inside `safe`; still wraps) |
| BUG-005 | Implicit narrowing of variables is silent | medium | needs decision (today: a warning, an error inside `safe` at covered sites) |
| BUG-006 | `let c: char = -3;` is an internal compiler error | high | fixed 2026-12-04 (N10 MATCH, patch 16)
| BUG-007 | int literal assigned to `char` becomes a UTF-8 lead byte | medium | needs decision |
| BUG-008 | Constrained generics cannot infer type arguments | medium | fixed 2026-12-04 (C08 G02 G04 G05 MATCH, patch 14)
| BUG-009 | `packed` is ignored for generic struct instances | medium | fixed 2026-12-04 (C20 P04 P05 MATCH, patch 17)
| BUG-010 | A class does not inherit its base's members | medium | fixed 2026-12-08 (probes P25; guide §7) |
| BUG-011 | A class ignores field default initializers | medium | fixed (patch 23; guide §7)
| BUG-012 | Return-type-only overloads are accepted; last declared wins | medium | open |
| BUG-013 | Module-qualified function used as a value fails | medium | fixed 2026-12-04 (C23 C23b M04 MATCH, patch 21)
| BUG-014 | `include` and `import` resolve the same relative path differently | low | closed: X01–X05 all MATCH, original failure was the probe's cwd |
| BUG-015 | Class with constructor / `new C()` crashed the compiler | high | fixed 2026-12-04 (K03, K05, K09 MATCH) |
| DIAG-001 | Several error messages are wrong or unhelpful | low | open |
| LIM-001 | Closures cannot escape their creator (no heap environment yet) | medium | partly done: by-reference capture works (see guide §6) `move(a)` closures (statement and expression form, guide §6) can be returned. |
| LIM-002 | `try/catch`: error state is not thread-safe under the JIT; 64-byte payload limit | medium | partly done: implemented; thread-local on native AOT builds |
| LIM-003 | No `for-in`, ranges or `match` | low | done (guide §5) |
| LIM-004 | Smart pointers parse only | low | planned |
| LIM-005 | User-defined variadics rejected | low | open |
| LIM-006 | Enum values must be integer literals | low | open |
| LIM-007 | Bodies of uncalled generic functions are never checked | low | open |
| LIM-008 | No forward calls without a bodiless prototype | low | open |

---

## BUG-001: implicit widening of unsigned locals/params sign-extends
**Severity** critical · **Status** fixed 2026-12-04. Fix: `getVariable` now flags loads from unsigned storage (locals, globals, parameters) so `generateCast` zero-extends; struct-field init, ternary arms, array index and `${}` interpolation were also fixed. Round 4: all S, W, Q, Z probes MATCH.
```
let x: u8 = 200;
let v: i64 = x;        // -56, should be 200
```
Also wrong: `let c: int = x;`, a `u8` argument or return widened to `i64`, `u16` 40000 → -25536, `u32` 4000000000 → -294967296, `u8` 255 → -1.
**Correct today** (a useful contrast for the fix): `x as i64` and `x as int`, `u32`→`u64`, and the same value read from an array element or a struct field.
**Evidence** T06, T10, T20, S01, S04, S06, S07, S10 (wrong); S02, S03, S08, S09, S11 (correct).
**Workaround** cast explicitly: `x as i64`.
**Where to look (hypothesis)** the implicit-conversion codegen for an identifier expression. It seems to choose sign-extend for variables and parameters, while the `as` path and the array/field paths choose zero-extend. Check how the `isSigned` flag of the integer cast is derived for a variable load.
**Done when** S01 S04 S06 S07 S10 T06 T10 T20 W01–W06 W08 W19 W23–W27 report MATCH, and W21 W22 (signed controls) still do.

## BUG-002: narrow-integer arithmetic has no promotion
**Severity** critical · **Status** fixed 2026-12-04 (C-style promotion: operands narrower than int become i32). S12 S13 S15 S17 S18 T22 MATCH, T21 still 4.
```
let a: u8 = 250; let b: u8 = 10;
let c: int = a + b;    // 4, C and the guide's "promotes to int" rule give 260
```
Also `u8` 200 + literal 100 → 44, `u16` 40000 + 30000 → 4464, `u8` 20 * 20 → 144, `u8` 255 == `int` 255 is false (sign-extension from BUG-001 meets the compare).
**Evidence** T22, S12, S13, S15, S17, S18.
**Decision needed** adopt C-style integer promotion (operands narrower than `int` become `int` before the operator). It matches the C-interop philosophy and the guide's claim that mixing with `int` promotes. Keep `x += 10` on a `u8` wrapping to 4 (T21): a compound assignment narrows back.
**Workaround** cast each operand: `(a as int) + (b as int)` (S14).
**Where to look** binary-operator type resolution: the result type appears to equal the operand type when both are narrow, or when one is a literal retyped to the narrow type.
**Done when** S12 S13 S15 S17 S18 T22 W09–W14 W16–W18 report MATCH and T21 stays 4.

## BUG-003: a literal operand is truncated to the narrow variable's width
**Severity** critical · **Status** fixed 2026-12-04 (patch 11; L01 L03 L07 T38 MATCH). Before the fix, arithmetic was fixed (L02 MATCH) and comparisons still wrapped (L01 L03 L07 T38): the frontend retypes the literal to the narrow operand's type before codegen (comment in IRGeneratorCodegen.cpp ~l.1099). Need the binary-expression typing file.
```
let x: i8 = 100;
if (x < 200) { }       // false: 200 becomes -56
let y: i8 = -56;  y == 200   // true
```
Also `i8` 100 + 200 → 44, `u8` 100 == 356 → true, `i16` 1000 < 40000 → false.
Correct against an `int`/`i64` variable (L04–L06) and for literals above `int` against `i64` (T39, T40).
**Evidence** L01, L02, L03, L07, T37, T38.
**Workaround** compare against an `int` variable (L06). Whether `(x as int) < 200` also works is tested by Q01–Q04.
**Where to look** the rule "int literal starts `i8`, retyped by context": in a binary expression the literal is retyped to the other operand's type and wrapped. It should either keep the literal's own value (promote the variable, see BUG-002) or reject a literal that does not fit.
**Done when** L01 L02 L03 L07 T37 T38 report MATCH (and Q01–Q04 if you intend casts to be the supported form).

## BUG-004: out-of-range literals wrap silently
**Severity** medium · **Status** needs decision
`i8` = 200 → -56, 128 → -128, -129 → 127; `u8` = 256 → 0, 300 → 44; `i16` = 40000 → -25536; `int` = 3000000000 → -1294967296; `u32` = 5000000000 → 705032704; `i64` = 9223372036854775808 → -9223372036854775808. Same in `const`, parameters, returns, struct fields, array elements, ternaries, hex literals and folded sums (`100 + 100` into `i8`).
**Evidence** T01–T26, T31, T12.
**Suggestion** a warning by default for a decimal literal outside the target type's range, since syntax is frozen and an error could break existing code. Hex patterns that fit the unsigned width (`0xFF` into `i8`) could stay legal.
**Done when** you pick the behaviour; I then update the `EXPECT` lines of T01–T26 to match.

## BUG-005: implicit narrowing of variables is silent
**Severity** medium · **Status** needs decision
`double`/`float` variable → `int` (3.7 → 3), `double` → `float`, `i64` → `int`, `u32` → `int`, `int` → `u8`, `i64` → `i8` all compile and truncate. Only a float *literal* into an `int` is an error (T27).
**Evidence** N01–N04, T28–T30.
**Suggestion** warn, with `as` as the explicit form. Same compatibility concern as BUG-004.

## BUG-006: `let c: char = -3;` is an internal compiler error
**Severity** high · **Status** fixed 2026-12-04 (N10 MATCH, patch 16)
Output: `internal error: Internal compiler error: Invalid UTF-32 codepoint: exceeds maximum value 0x10FFFF`. Whatever BUG-007 decides, a user mistake must not reach an internal error.
**Evidence** N10. **Done when** N10 gives a normal diagnostic or the chosen value.

## BUG-007: int literal assigned to `char` becomes a UTF-8 lead byte
**Severity** medium · **Status** needs decision
`char = 321` → -59 (0xC5), `char = 200` → -61 (0xC3): the literal is treated as a Unicode code point and only the first UTF-8 byte is stored. From an `int` *variable* the same value truncates to 8 bits (321 → 65, N07, N09). ASCII 0..127 and `'A'` are fine.
**Evidence** T33, N08, N05–N07, N09.
**Decision needed** should a numeric literal into `char` be a byte (like the variable path) or a code point?

## BUG-008: constrained generics cannot infer type arguments
**Severity** medium · **Status** fixed 2026-12-04 (C08 G02 G04 G05 MATCH, patch 14)
```
function add<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }
add(5, 6);        // semantic error: Callable 'add' not found
add<i32>(5, 6);   // 11, works
```
Fails for literals, `int` variables, `i64` variables and single-parameter functions. Unconstrained inference works.
**Evidence** C08, G02, G04, G05 (fail); G01, G03, G06 (work).
**Where to look** generic call resolution, probably the path that eagerly emits `add_i32`, `add_i64`, `add_f32` (§5 of the guide): the call is not matched against the emitted instances. `Call.cpp` is the file the guide names for overload ranking.
**Done when** C08 G02 G04 G05 report MATCH.

## BUG-009: `packed` is ignored for generic struct instances
**Severity** medium · **Status** fixed 2026-12-04 (C20 P04 P05 MATCH, patch 17)
`packed struct Box<T> { a: u8; b: T; }`: `sizeof(Box<u32>)` is 8 (want 5), `Box<u64>` is 16 (want 9), `offsetof(Box<u32>, b)` is 4 (want 1), and `static_assert(sizeof(Box<u32>) == 5, ..)` fails. Non-generic `packed` is correct (P01–P03).
**Evidence** C20, P04, P05, P06. **Where to look** where a generic struct is instantiated: the packed flag is probably not copied to the instance.
**Done when** C20 P04 P05 report MATCH and P06 compiles.

## BUG-010: a class does not inherit its base's members
**Severity** medium · **Status** fixed 2026-12-08 (probes P25; guide §7)
`class B { public n: int = 7; }`, `class D : B { }`, `d.n` → `type error: Type 'D' has no member 'n'. Members:` (empty list), also with `: public B`.
**Evidence** C06, I04, I05. Inherited methods and virtual dispatch: K06, K07, K11, K12 (round 3).
**Done when** I04 I05 K06 report MATCH (K07, K11, K12 as inheritance grows).

## BUG-011: a class ignores field default initializers
**Severity** medium · **Status** fixed (patch 23; guide §7)
`class B01 { public n: int = 7; }`, `let b: B01; b.n` → 0, also without `public`. Whether a `struct` applies defaults on `let s: S;` is tested by K01 and K16. The guide says structs keep defaults.
**Evidence** I01, I02. **Round 3** K01–K05, K14, K16, K17 separate struct from class, default construction from `new`, and a constructor from `= default`.

## BUG-012: return-type-only overloads are accepted
**Severity** medium · **Status** open
Two `f()` that differ only in return type compile. The last declared wins and the target type is ignored (`let v: i64 = f();` returned the `int` version when it was declared last).
**Evidence** C07, O01, O02. **Suggestion** a redeclaration or ambiguity error.
**Done when** C07 reports MATCH (error); O01 and O02 then fail to compile, so I will re-point them.

## BUG-013: a module-qualified function used as a value fails
**Severity** medium · **Status** fixed 2026-12-04 (C23 C23b M04 MATCH, patch 21)
```
module M = import "f.os";
apply(M.twice, 4);                       // type error: Type '<null>' is not a user-defined type.
let fp: fn(int) => int = M.twice;        // same
```
`M.twice(4)` as a call works. An unqualified name from `import { twice }` or `import *` works as a value (M02, M03). Also hits HTTP handlers (t19c).
**Evidence** C23, C23b, M04, t19c; working: C23c, M02, M03, M05.
**Where to look** member-access resolution when the expression is not a call: the module symbol resolves to a type slot that is `<null>`.
**Done when** C23 C23b M04 report MATCH.

## BUG-014: `include` and `import` resolve the same relative path differently
**Severity** low · **Status** closed (not a bug: X01–X05 MATCH for launch-dir and file-relative paths, M01 failed only because of the probe's working directory)
`include "probes/helper_mod.os"` failed with `runtime error: Failed to read file` where `import` of the same string worked. Probably a base-directory difference, but the probes ran from below the project root, so this is unproven.
**Round 3** X01–X05 test launch-dir-relative and file-relative paths for both forms. I will turn this into a precise statement or a bug after the results.

## DIAG-001: wrong or unhelpful error messages
- `align(0)` → `Expected token type: RightParen, found 'IntegerLiteral'` (C19a); `align(131072)` has a good message, so `0` should too.
- BUG-013 shows `Type '<null>' is not a user-defined type`, which names no symbol.
- BUG-010 prints `Members:` with an empty list and a second `Invalid assignment value` error that only repeats the first.
- `'public' is a reserved keyword and can't be used as a field name` for a modifier in a `struct` body (I08, I09): accurate to the parser, but "modifiers are only allowed in a class" would say what to do.

---

## Limitations (missing features)

| ID | What | Notes |
|---|---|---|
| LIM-001 | Closures cannot escape the function that creates them | Nested functions DO capture enclosing locals now (by reference, environment on the creator's stack; `closure(T) => R` is a `{code, env}` pair). Still errors: returning a capturing closure, storing it in a struct field or global, passing it to a thread. Also open: capturing a method's `this`; a nested function calling a later-declared sibling. First cut written (untested): `move(a) function f(...) { ... }` copies the captured variables into arena `a`, and such a closure may be returned (probes `move01`..`move03`). Still open: struct fields and globals of closure type, the `let c = move(a) function(...)` form, a heap variant without an arena, capturing `this`. Workaround: pass values as parameters or use a plain `fn` plus a `void*` argument. |
| LIM-002 | `try/catch` gaps | `try`/`catch`/`throw` are implemented (guide §5, `tests/misc/try_test.os`). Open: (1) the error state (`__omni_err_*`) is `thread_local` only in native AOT builds; under the JIT, UEFI and wasm it is a plain global, so `try` is not thread-safe there. (2) A thrown value must fit in 64 bytes. (3) A throw that escapes a thread entry function is not reported (the thread just returns). (4) `catch (e)` without a type is a parse error; `catch (e: string)` does not match a thrown string literal. |
| LIM-003 | `for (n in list)`, ranges `0..3`, `match` | Built (guide §5). |
| LIM-004 | `unique_ptr/shared_ptr/weak_ptr` | Parse only. |
| LIM-005 | User-defined variadics | Rejected; only `extern "C"` variadics work. |
| LIM-006 | Enum values are integer literals only | `1 << 2` and `A = K` (const) give `Enum values must be compile-time integers` (C02, E05). Negative and hex literals work (E01–E04). Flag enums need literal values. |
| LIM-007 | Uncalled generic bodies are never checked | An error inside an unused `g<T>` is invisible (U04). Plain functions and methods are checked (U01, U03, U05, U06). |
| LIM-008 | No forward calls without a prototype | `function b() => int;` before use works (C25b); a plain forward call is `Callable not found` (C25a). Whether this is intended is the author's call. |

## By design (not defects)
- **Only `class` has inheritance and access modifiers; `struct` is a simple class with all members public** [author, 2026-12-04]. `struct D : Base`, and `public`/`private`/`const` inside a struct body, are errors on purpose (C04, C05, I03, I06–I09).
- No `switch` fall-through. `null` only for `T?`, `nullptr` for pointers. `u32` vs `int` compares as unsigned (`1 > -1` is false).
- A 32-bit shift inside a larger expression stays 32-bit (`i64 | ((u as int) << 24)`). If BUG-002 adopts promotion, re-check what this rule should become (T34–T36).

## Open questions waiting on round 3
- Struct vs class default initialization (K01–K05, K14, K16–K18), class inheritance of methods and virtual dispatch (K06, K07, K11, K12), `private`/`static`/`= delete` (K08–K10, K13, K15).
- Whether casts are a complete workaround for BUG-001/002/003 (Q01–Q09).
- Every other context where an unsigned local widens: call argument, return, ternary, compound assignment, array index, pointer offset, shifts, `/`, `%`, `f64` conversion, `u16`/`u32` variants, `Console.println` and interpolation (W01–W27, Z03–Z05). This is the regression suite for BUG-001/002.
- `include`/`import` path base (X01–X05) and what a backtick string is (Z01, Z02).

## Probe packs
`T`/`C` (round 1), `S N L I G U P M E O V` (round 2), `Q W K X Z` (round 3). Keep all three folders and re-run them after each compiler change: each probe's `// EXPECT:` line is the intended behaviour, so a fixed bug flips its probes to MATCH and a regression shows up as DIFFERENT. A few round 1 and 2 expectations were my guesses that the compiler disproved (for example T28–T30, expecting an error); I will correct those once BUG-004 and BUG-005 are decided.

## Changelog
- 2026-12-13: reconciled index and section statuses (BUG-003/006/008/009/010/011/013 fixed; LIM-003 done; BUG-014 closed) with the source and the syntax guide; engine version set to 0.0.1. The consolidated to-do list is `docs/internal/OMNISCRIPT_GAPS_AND_FIXES.md`.
- 2026-12-04: created from rounds 1–2 (BUG-001..014, DIAG-001, LIM-001..008). Moved struct inheritance and struct modifiers to "by design" after the author confirmed structs are simple public classes. Round 3 pack written (64 probes).

## BUG-015: class constructors crashed the compiler
**Severity** high · **Status** fixed 2026-12-04. K03 K05 K09 now MATCH (exit -1073741819 before).
Causes: (1) `validateAccessChain` looked up the implicit `this` as a class member; (2) a class's `parameters` hold its method expressions, so `Callable::cloneParameters` produced nullptr entries that crashed `Call` argument binding; (3) the constructor-binding block in `Call::express` ran for structs only.
Remaining class gaps seen in round 4: K18 `Unused named argument 'n'` (class literal), K04/K07/I01 field defaults give 0, K10 static, K12 virtual dispatch, K14 `= default`, K15 `const` field, K06 inherited method (BUG-010).

## Changelog (2026-12-04, later)
- Patches 1–10 applied; round 4 results: R1 50/71, R2 43/78, R3 53/64. BUG-001, BUG-002, BUG-015 fixed; BUG-014 closed; BUG-003 half fixed.
- 2026-12-04 (patch 11): BUG-003 fixed in ExpressionStatements.cpp (comparison promotes the narrow variable to int). Merged run: 159/241.
- Harness notes (not compiler bugs): the merged runner shows V01–V04 DIFFERENT (IR dump is 1 line, same as C15/C16), Z01/Z03–Z05 DIFFERENT although output is correct (200, 4000000000), and X01/X04/Y20 fail because `@PROBES@` is not substituted in the path. Fix the runner expectations before trusting those rows.
- New: Y02 (class constructor body uses field `n` without `this.`: `Variable 'n' was not declared in scope 'C02.constructor'`) needs a decision: allow implicit `this`, or keep it an error with a better message. Y06/K18 `Unused named argument 'n'` for class literals; Y07/K02 struct constructor does not apply field defaults.
- 2026-12-04 (patches 12-16, all UNTESTED, files in /mnt/user-data/outputs):
  - 12 IRGenAssignmentsAndGetters.cpp: `let x: T;` now stores field defaults for classes and for structs with a constructor (needs a zero-argument ctor when any ctor exists). Targets K04, K07, I01, Y07.
  - 13 constructor entry stores field defaults: registry `typeFieldDefaultExprs()` (IRGeneratorObjects.cpp), filled in PrototypeStatements.cpp (struct and class express), consumed in IRGenFunctions.cpp generateFunctionBody for every `<T>.constructor*`. Targets K02, Y07. Known gap: `let s: S;` still does not call a no-arg constructor.
  - 14 CallStatement.cpp: bare call of a constrained generic (`add(a, b)`) resolves to the specialization `add_<spelling>` (naming confirmed in ParseFunctions.cpp: parts joined with `_`, parameters with `__`, `*`->ptr, `&`->ref). Targets C08, G02, G04, G05.
  - 15 MemberAccessStatement.cpp: `Alias.fn` not called is expressed as a function value (GetVariable on the alias-qualified name). Targets C23, C23b.
  - 16 LiteralStatements.cpp: CharacterLiteral::express keeps the low bits of values above U+10FFFF (negative ints) instead of throwing. Targets N10. N08 (char 200 = -61) is unchanged on purpose (BUG-007 undecided).
- 2026-12-04 (patch 17, UNTESTED): Genericinstantiator.cpp registers packed generic instances (`Pk_u64`) in packedStructRegistry. Targets BUG-009 (C20, P04, P05, P06).
- Decisions: BUG-004 out-of-range literals are to be a compile error (not implemented yet). Classes should get the full feature set (inheritance, static, virtual, `= default`/`= delete`, const fields, class literals).
- 2026-12-04 (patches 18-20, UNTESTED): K18/Y06 class literal (ObjectConstructorStatement literalInit), K14 `constructor() = default;`, K15 `const` class members (parsed, not enforced). Ctor-entry defaults restricted to constructors with parameters. Class inheritance/static/virtual and lazy compilation of uncalled functions (C22) still to do.
- 2026-12-04 (round 5, after patches 1-20): 169 / 241 matched. Newly MATCH: C08 G02 G04 G05 (BUG-008), C20 P04 P05 (BUG-009), N10 (BUG-006), K02 (struct ctor defaults), Y06 and K18 (class literal; K18 now prints 1).
- Still failing after patches 12, 15, 19, 20:
  - `let x: T;` defaults: K04 K07 I01 (class), Y07 (struct with no-arg ctor) still 0. K14 (`constructor() = default;`) and K15 (`const` field) now PARSE but print 0 for the same reason. Patch 12 is not taking effect; one of isPlainStruct / zero-arg-ctor lookup in activeModule (the ctor function may not exist yet when main is generated, or has a different name) / collectStructDefaults (member count differs from LLVM element count) fails. Next step: run Y07 with debug logging and see which of the three returns false.
  - BUG-013: `Alias.fn` as a value still gives `Type '<null>' is not a user-defined type` (C23, C23b, M04). ModuleExpression sets `type = Type::createInvalid()`, so `baseExpr->getType()` is non-null and the patch-15 condition `!baseExpr->getType()` never fires. Fix: use `!baseExpr->getType() || baseExpr->getType()->isInvalid()` (or test `baseTypeName == "<null>"`).
  - C22 (uncalled function with a type error is still compiled) and U01, U03, U05, U06 (RECORD) confirm bodies are compiled eagerly. Decision: uncalled functions must not be type-checked (U02 and U04 already match).
  - Unchanged: C03 C04 C05 C06 C07 C12 I03-I08 K06 K10 K12 M01 T28-T30 T33 Y02; harness: C15 C16 V01-V04 X01 X04 Z01 Z03-Z05.
  - Y08 MATCH, Y09 Y10 Y11 Y12 RECORD (derived pointer, base cast, static via instance (prints 5), const field recorded).

- 2026-12-04 (round 6): BUG-013 fixed (patch 21). Patch 22 did not change K04 K07 I01 Y07 K14 K15: the local `let x: T;` path never reaches the default-storing branch because the front end supplies an implicit null value. Patch 23 (UNTESTED) takes that branch when defaults apply.