# OmniScript: `can as` and interfaces (v59, 2026-12-09)

## 0. Rules for every chat
- Keep this file current: bump the version and add a log line in the same reply as any change.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`, from the folder holding the makefile, not from `docs\examples\probes`) and pastes output.
- Mark VERIFIED only after pasted output shows it; otherwise UNCONFIRMED.
- Put a file path comment at the top of delivered files. Deliver complete files, not diffs.
- Repo root: `C:\dev\omniscript\omniscript`. Upload current repo versions, not older copies. Patch files go in `patch/` (CRLF kept) and are copied over the repo.
- Probes live in `docs\examples\probes\conv`; run `.\run_probes.ps1 -Path .\conv -ShowOutput`, then `run_regressions.ps1`. Header spelling: `// EXPECT-EXIT`, `// EXPECT-OUT: x` (substring test on stdout; one EXPECT-OUT per output line), `// EXPECT-ERR: text`.
- For compiler bugs, name the compiler source files the user must send; fix in the compiler, not only in .os code.

## 1. Files to upload in a new chat
Always: this file, `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`, `OMNISCRIPT_IMPLEMENTATION_MAP.txt`, `OMNISCRIPT_SYNTAX_GUIDE.md`.
The files for whichever item in section 6 is chosen (ask which).

## 2. Decisions (author)
- `can as T { }` and `can as T () => T { }`; no parameters; return type must equal T; one hook per (type, target). Hook applies to values only; pointer casts keep their meaning. Conversion to a pointer type is rejected inside `safe`.
- Implicit conversion is marked `can implicit as T { }`; applies to call arguments only (not assignments, `let`, `return`, operands). Failed conversion: the hook decides, no language feature.
- `interface` is a soft keyword. v1: signatures only, no interface inheritance, generics or statics. Promise: `class C can I { }` or free-form `C can I;` after the type. Works for structs and classes; several interfaces plus a base (`class C : Base can A, B`). Conformance is exact (name, parameter types, return type); inherited methods count; duplicate promise is an error.
- `trait` stays; interfaces have their own checker. `I*` only (no interface values) and it is a FAT pointer { object ptr, method table }.
- `Circle*` to `I*` converts implicitly (when `can I` is declared) in call arguments, `let`, reassignment and `return`; `as` always works. Downcast `I*` to `Circle*` is an unchecked `as`, rejected in `safe`. Upcast is allowed in `safe`. Null interface pointer is undefined like today.
- Syntax: `interface Shape { area() => i64; }`, `class Circle can Shape { public r: i64; ... }`, `Circle { r: 3 }`, `(&c) as Shape*`, `safe function f(c: Circle*) => i64 { }`.

## 3. Status
- v1 (stages A, B, C1, C1b, C2a, C2b-2, C2b-3): VERIFIED under JIT (run 11) and AOT (run 13, after the registry fix below). All 77 conv probes pass in both modes and `run_regressions.ps1` is OK (author-reported, counts not recorded; AOT assumed to be the mode re-run).
- AOT bug (run 12): the engine parsed `sourcePaths`, then `Compiler::compile` parsed them again, and the process-wide parser registries (ParseObjects.cpp: `interfaceRegistry`, `typeInterfaces`, `interfaceSlotImpl`) rejected the second parse. Fixed in v56: `Compiler.cpp` skips the re-parse when statements are passed in; `resetInterfaceRegistries()` (Parser.h, ParseObjects.cpp) is called once in `Engine::run` and before any re-parse in Compiler.cpp. VERIFIED by run 13.
- Syntax guide (`OMNISCRIPT_SYNTAX_GUIDE.md`) updated: §0, Start here, §1 rule, §7, §16, §18; v57 removes the "JIT only" wording. `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md` NOT yet updated (not seen; may still say "not built").
- Not reset: `parseStatementRanges` (formatter, language server) still parses without clearing the registries.
- Where it lives: CallStatement.cpp (`isInterfaceUpcastPointer`, `coerceArgumentTypes`, `matchArgumentsToParameters`, `processRegularPositionalArgument`); AssignmentsAndGetterStatements.cpp (`isInterfacePointerType`, `isInterfaceUpcastPtr`, let and reassign paths); ControlFlowStatements.cpp (`ReturnStatement::express`); IRGeneratorCodegen.cpp (CastExpression, dispatch thunk, compare block with `objOf`); IRGeneratorObjects.cpp (`generateCast`); IRGenFunctions.cpp (`fillVTables`, itables); PrototypeStatements.cpp (`checkInterfaceConformance`); ParseObjects.cpp (registries, `parseInterface`); Compiler.cpp, Engine.cpp (parse flow).

## 4. Open bugs
None known blocking v1. See section 6.

## 5. Next action
1. Copy AssignmentsAndGetterStatements.cpp (v58), rebuild, rerun conv probes (h03d, h05bd, h05cd, h07 show the new text) and regressions.
2. Update `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md` (upload it).
3. Pick the next item from section 6 (suggested order: cascade errors, ambiguity error, `return null;` decision); user uploads the files for it.

## 6. Later (author: will fix later)
Polish (v1): literal `%s` in the "Type mismatch" help text FIXED in v58 (UNCONFIRMED until built; only the two plain-string sites in AssignmentsAndGetterStatements.cpp printed `%s`; the other 5 files use `Console::formatString` and interpolate, but still advise `(T)value` and `.to_T()`, which are not OmniScript syntax: optional cleanup, one helper for ~13 sites); cascade errors after the first error (f05, h07, j04); `return null;` is accepted from any pointer-returning function (`I*` j01b, plain `T*` per author probe test.os printing 1) while `let p: T* = null` is rejected: general inconsistency, not interface-specific; decide reject-in-return or leave (guide §4 and §7 now say so); language-server "already declared" diagnostic; ambiguity error for two conversion-only overloads (e05 takes the first silently); failed conversions.
Checks: generic hook and imported type only recorded (e03, e04); module-qualified and generic type names not matched in the interface registry; struct by-value slot parameters untested.
Defects: trait (`canPerform` recursion, `make_shared<Type>(*this)` slicing).
v2 features: interface inheritance, generic interfaces, generic bound `T can I`, default bodies, statics.

## Log
- v59: author probe: `return null;` from a plain `Circle*` function compiles and prints 1; guide §4/§7 updated; item is general, not interface-specific.
- v58: AssignmentsAndGetterStatements.cpp: both help-text sites build the suggestion with `value as T` (no `%s`, no `.to_T()`).
- v57: run 13: conv probes and regressions OK under AOT after the registry fix; v1 closed for JIT and AOT; syntax guide "JIT only" wording removed.
- v56: Parser.h read: registries declared there (interfaceSlotImpl is not); added `resetInterfaceRegistries()` (Parser.h, ParseObjects.cpp), called in Engine.cpp and Compiler.cpp.
- v55: Engine.cpp and ParseObjects.cpp read: AOT re-parse confirmed in code, three static parser registries named; Compiler.cpp patch generalised (skip re-parse when statements were passed in).
- v54: Compiler.cpp read: second parse of the main source under AOT is the suspected cause; patch delivered; ParseObjects.cpp holds the interface-already-declared check.
- v53: run 12 (AOT): interface probes fail with duplicate interface/promise registration; `can as` probes pass; backends compared, no difference found there.
- v52: run 11 all conv probes pass, regressions OK; v1 closed; syntax guide updated; AOT not probed.
- v51: run 11: j-series bugs 4.1-4.3 no longer reproduce; regressions pending.
- v50: compacted (history removed).
- v49: run 10: j03f, j03g FAIL; let-only hypothesis refuted; stamping-of-identifier hypothesis.
- v48: run 9: j01c confirms `return nullptr;`; j03 is not a `safe` problem.
- v45: conv folder and regressions OK after C2b-2 (v44 diag-free files).
