# OmniScript: `can as` and interfaces (v50, 2026-12-09)

## 0. Rules for every chat
- Keep this file current: bump the version and add a log line in the same reply as any change.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`, from the folder holding the makefile, not from `docs\examples\probes`) and pastes output.
- Mark VERIFIED only after pasted output shows it; otherwise UNCONFIRMED.
- Put a file path comment at the top of delivered files. Deliver complete files, not diffs.
- Repo root: `C:\dev\omniscript\omniscript`. Upload current repo versions, not older copies. Patch files go in `patch/` (CRLF kept) and are copied over the repo.
- Probes live in `docs\examples\probes\conv`; run `.\run_probes.ps1 -Path .\conv -ShowOutput`, then `run_regressions.ps1`. Header spelling: `// EXPECT-EXIT`, `// EXPECT-OUT: x` (substring test on stdout; one EXPECT-OUT per output line), `// EXPECT-ERR: text`.

## 1. Files to upload in a new chat
Always: this file, `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`, `OMNISCRIPT_IMPLEMENTATION_MAP.txt`, `OMNISCRIPT_SYNTAX_GUIDE.md`.
For the current bug: CallStatement.cpp, AssignmentsAndGetterStatements.cpp, ControlFlowStatements.cpp, IRGeneratorCodegen.cpp, LiteralStatements.cpp, plus the file that reports "is not allowed inside" (`grep -rn "is not allowed inside" --include=*.cpp`).

## 2. Decisions (author)
- `can as T { }` and `can as T () => T { }`; no parameters; return type must equal T; one hook per (type, target). Hook applies to values only; pointer casts keep their meaning. Conversion to a pointer type is rejected inside `safe`.
- Implicit conversion is marked `can implicit as T { }`; applies to call arguments only (not assignments, `let`, `return`, operands). Failed conversion: the hook decides, no language feature.
- `interface` is a soft keyword. v1: signatures only, no interface inheritance, generics or statics. Promise: `class C can I { }` or free-form `C can I;` after the type. Works for structs and classes; several interfaces plus a base (`class C : Base can A, B`). Conformance is exact (name, parameter types, return type); inherited methods count; duplicate promise is an error.
- `trait` stays; interfaces have their own checker. `I*` only (no interface values) and it is a FAT pointer { object ptr, method table }.
- `Circle*` to `I*` converts implicitly (when `can I` is declared) in call arguments, `let`, reassignment and `return`; `as` always works. Downcast `I*` to `Circle*` is an unchecked `as`, rejected in `safe`. Upcast is allowed in `safe`. Null interface pointer is undefined like today.
- Syntax: `interface Shape { area() => i64; }`, `class Circle can Shape { public r: i64; ... }`, `Circle { r: 3 }`, `(&c) as Shape*`, `safe function f(c: Circle*) => i64 { }`.

## 3. Status
- Stage A (explicit `as`) and B (implicit in call args): VERIFIED (probes c01-c10, e01-e06, i01-i07; regressions OK).
- Stage C1/C1b (parse, registry, conformance errors): VERIFIED (n, m probes).
- C2a (fat pointer `omni.iface`, itables `itable.<Type>.<Interface>`, dispatch thunks, upcast/downcast in IR): VERIFIED (f01-f06).
- C2b-2 (implicit upcast from `&c` in call args, `let`, reassignment, `return`; null; `==`/`!=` with `I*`, `T*`, `nullptr`; "does not promise interface" error): VERIFIED (g, h probes; regressions OK).
- Where it lives: CallStatement.cpp (`isInterfaceUpcastPointer`, `coerceArgumentTypes`, `matchArgumentsToParameters`, `processRegularPositionalArgument`); AssignmentsAndGetterStatements.cpp (`isInterfacePointerType`, `isInterfaceUpcastPtr`, let and reassign paths); ControlFlowStatements.cpp (`ReturnStatement::express`: no type stamp for `I*` returns, v40); IRGeneratorCodegen.cpp (CastExpression, dispatch thunk, compare block with `objOf`); IRGeneratorObjects.cpp (`generateCast`: null `ptr` to fat zero); IRGenFunctions.cpp (`fillVTables`, itables); PrototypeStatements.cpp (`checkInterfaceConformance`).

## 4. Open bugs (run 10, jit, pasted)
Passing: j01b (`return null;`), j02b, j03c, j04 (downcast in `safe` rejected), j04b.
1. Implicit upcast from a VARIABLE or PARAMETER fails (exit 0, no output): j03, j03d, j03e (`let`), j03f (`let` from local), j03g (call argument from parameter). Source `&c` and explicit `(&c) as Shape*` work; `safe` is not involved. Hypothesis (UNCONFIRMED): the identifier operand gets the `* Shape` type stamped (`coerceArgumentTypes`, the declared-type `let` path) before the upcast check, so no CastExpression is built and the raw `Circle*` reaches a fat slot (same mechanism as the fixed v40 return bug). Fix direction: do not stamp `I*` onto the operand when the target is an interface pointer; decide from the operand's own type, then wrap in a CastExpression. Apply to call args, `let`, reassignment. Optional check j03h: j03g with `c as Shape*` outside `safe` (PASS means stamping, FAIL means IR cast with a variable source).
2. `return nullptr;` in a `Shape*` function fails (j01, j01c, j02: exit 0, wrong or no output). Hypothesis (UNCONFIRMED): `nullptr` keeps its plain pointer type and the return codegen `ret.load`s a null `ptr` as a fat struct. Fix direction: in `ReturnStatement::express` treat `nullptr` like `null` (stamp declared type, re-express), or turn a constant null `ptr` into ConstantAggregateZero of the fat type in the return codegen.
3. Explicit `c as Shape*` inside `safe` is rejected with "Casting to '* Shape' is not allowed inside `safe`" (j03b), against the decision. Fix: skip the rule when the target pointee is an interface and the source type promises it.

## 5. Next action
1. Upload the files listed in section 1 (current bug).
2. Write fixes for 4.1 and 4.2 (one patch), then 4.3. User builds, runs conv probes (incl. j-series) and regressions, pastes output.

## 6. Later (author: will fix later)
Syntax guide update for interfaces; `return null;` from `I*` function accepted (guide says `null` is only for `T?`): keep or reject; cascade errors (h07, g03, j03b, j04); `%s` placeholders in "Type mismatch" help text; language-server "already declared" diagnostic; ambiguity error for two conversion-only overloads; failed conversions; two explicit `can as` overloads take the first silently (e05); trait defects (`canPerform` recursion, `make_shared<Type>(*this)` slicing); interface inheritance, generic interfaces, statics; struct by-value slot parameters untested; module-qualified and generic type names not matched in the interface registry.

## Log
- v50: compacted (history removed).
- v49: run 10: j03f, j03g FAIL; let-only hypothesis refuted; stamping-of-identifier hypothesis.
- v48: run 9: j01c confirms `return nullptr;`; j03 is not a `safe` problem.
- v45: conv folder and regressions OK after C2b-2 (v44 diag-free files).
