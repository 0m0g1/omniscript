# OmniScript: `can as` and interfaces, A to Z (v15, 2026-12-09)

## 0. Rules for every chat
- **Keep this file current.** Whenever a decision, file location, patch, test result or open question changes, update this file in the same reply, bump the version and add a log line. The next chat relies on it.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`, run from the folder that holds the makefile, not from `docs\examples\probes`) and pastes the output.
- Mark things VERIFIED only after pasted output shows it. Say UNCONFIRMED when unsure.
- Put a file path comment at the top of delivered files.
- Repo root: `C:\dev\omniscript\omniscript`. Upload the current repo versions, not older copies.

## 1. Files to upload in a new chat
Always: this file, `OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`, `OMNISCRIPT_IMPLEMENTATION_MAP.txt`, `OMNISCRIPT_SYNTAX_GUIDE.md`.

| Stage | Files |
|---|---|
| A. Explicit `as` | ParseObjects.cpp, ParseFunctions.cpp, ParseStatements.cpp, ParseExpression.cpp, ParseTypes.cpp, Parser.h, LiteralStatements.cpp, ExpressionStatements.cpp, CallStatement.cpp, DerivedTypes.h/.cpp, Types.h/.cpp, TypeKind.h |
| A, if generics or IR fail | Genericinstantiator.cpp, IRGeneratorObjects.cpp, IRGeneratorCodegen.cpp |
| B. Implicit conversion | CallStatement.cpp, AssignmentsAndGetterStatements.cpp, ExpressionStatements.cpp |
| C. Interfaces | ParseObjects.cpp, PrototypeStatements.cpp, Genericinstantiator.cpp, IRGeneratorObjects.cpp, IRGeneratorCodegen.cpp, IRGenFunctions.cpp, IRGenerator.h, TraitCapability.h/.cpp |

For tests: `run_regressions.ps1`, `docs\examples\probes\run_probes.ps1`, `_template.os`, `standard\1\String.os`, `Console.os`.

## 2. Decisions
- Both `can as T { }` and `can as T () => T { }`. `can => T` is dropped.
- Hook applies to values only; pointer casts keep their meaning.
- Inside `safe`, conversion to a pointer type is rejected.
- Explicit `as` is built first. Implicit conversion is marked: `can implicit as T { }` (author approved the `implicit` keyword). A plain `can as T` is never used on its own.
- Failure of a conversion: not a language feature yet. A target of `T?` (for example `can as i64?`) can express "empty"; otherwise the hook decides and documents it.
- Implicit conversion applies to call arguments first. Assignments, `let x: T = value`, `return` and operator operands are NOT done.
- `interface` keyword approved.
- Draft: no parameters; full-form return type must equal T; one hook per (type, target).
- Stage C decisions (author, 2026-12-09): `interface` is a soft keyword. v1 = signatures only; no interface inheritance, no generic interfaces, no static members (later). Promise declared both ways: `class C can I { }` and free-form `C can I { }` after the type, also for types from other modules. Works on structs and classes; several interfaces plus a base (`class C : Base can A, B`). Conformance: exact name, parameter types and return type, clear error naming the type, interface and each missing/mismatching member. An inherited method counts. One implementation per (type, interface), duplicate is an error. `I*` only (no interface values); `Circle*` to `I*` upcast; downcast `I*` to `Circle*` only with an unchecked `as`, rejected in `safe`; upcast allowed in `safe`; null interface pointer = undefined like today. Two overloads that both need conversion: compile error naming both (e05).
- Stage C decided later the same day (author): keep `trait` alongside `interface` (interfaces get their own conformance checker, never `TraitSystem::canPerform`); `I*` is a FAT pointer (object pointer + method table), works for structs and classes; `Circle*` -> `I*` converts without `as` when the type declares `can I`, `as` always works, and a compatible-but-not-implicit case gets an error that says a compatible conversion exists and suggests adding `as`; failed conversions: hook decides (Option A), no language feature.

## 3. Steps
**Stage A: explicit `as`** (status: VERIFIED for the covered cases: probes c01-c10 PASS (run 2, jit); run_regressions.ps1 reported OK by the user (output not pasted). Edge probes still missing, see step 5)
1. Parser: `can as` branch in `parseStruct` and in `isOutOfStructOperatorAhead` / `parseOutOfStructOperator`. DONE.
2. Name the method `Type.operator as <canonical target>`. DONE (`Type.operatoras:<T>`).
3. Check parameters, return type and duplicates. DONE (parameter: c08, return type: c06). Duplicate: no probe yet.
4. `ASTCast::express`: user value type with a hook becomes a method call. DONE. Missing hook gives a clear front-end error (c05).
5. Edge probes run 3 (22 probes): e02 `safe` pointer target PASS (rejected, existing pointer-cast rule); e04 imported module type PASS; e01 duplicate hook FAIL (second hook accepted silently, exit 0); e03 generic hook FAIL ("no conversion defined" for Box_i64 -> i64); e05 two conversion overloads: first one taken (prints i64), as known.
6. Run `run_regressions.ps1`, then update the syntax guide.

Patch files (folder `patch/`, copy over the repo versions; CRLF line endings as in the originals):
- `ParseObjects.cpp`: `can as` in `parseStruct` and `parseOutOfStructOperator`; lookahead in `isOutOfStructOperatorAhead`. Not added to `parseClass`.
- `ParseFunctions.cpp`: global `g_canAsShortReturn` (short form) and `g_canAsNoParams` (full form rejects a parameter list).
- `ExpressionStatements.cpp`: `castHookSuffix(target)` = `as:` + target type text without spaces.
- `LiteralStatements.cpp`: in `ASTCast::express`, after the literal branch: probe the operand on a clone in a temp scope; if `hasOperatorMethod` finds the hook, lower to a method call; check the result type equals the target; any non-pointer user type except `Kind::Enum` cast to an integer, float or bool with no hook reports "no conversion 'can as T' is defined".
Probes: `patch/probes/conv/c01..c10`, all PASS.

Enum risk from the c05 change: cleared by the regressions (user-reported).

Remaining UNCONFIRMED risks:
1. Generic types: CONFIRMED broken (e03). Hypothesis, UNCONFIRMED: the hook is registered as `operatoras:T`, and the instance `Box_i64` looks for `operatoras:i64`.
2. Probing the operand on a clone could report an error twice if the operand itself has an error (same trade-off as unary operators).
3. `Type::toString()` must give the same text in the parser and in the cast for module-prefixed names (imported types untested).

**Stage B: implicit conversion** (status: VERIFIED for the covered cases: probes i01-i07 PASS (run 2); regressions OK per the user. Edge cases below not done)
Files in `patch/`: the four Stage A files plus `CallStatement.cpp`.
- `ParseObjects.cpp`: `can implicit as T` in `parseStruct`, `parseOutOfStructOperator` and the lookahead; sets `g_anyImplicitConversion`.
- `ExpressionStatements.cpp`: `castHookSuffix(target, implicitHook)` (`as:T` or `implicit-as:T`) and `hasImplicitConversion`.
- `LiteralStatements.cpp`: explicit `x as T` also uses an implicit hook.
- `CallStatement.cpp`: `processRegularPositionalArgument` converts the argument by calling the hook; `matchArgumentsToParameters` accepts it. A candidate that fits only through conversion lands in tier 2, so an exact overload wins (i04).
- Round 2 fix (VERIFIED by i01, i05, i06, i07): `coerceArgumentTypes` no longer stamps the parameter type onto an argument that has an implicit conversion (file-static `g_coerceScope`; zero cost when no `can implicit as` exists).
Probes: `patch/probes/conv/i01..i07`.
Note: i02 (explicit-only hook passed to a function) fails as intended but with two errors, one of them the old IR message "Unsupported cast from '%Meters = type { i64 }' to 'i64'". A clearer front-end error is optional polish.
NOT DONE: error when two overloads both fit only through conversion (the first is taken silently); named arguments; assignments, `let x: T = v`, `return`, operator operands; generic types.
Remaining risk: the argument is expressed more than once (probe, evaluateArguments, hook call).

**Stage C: interfaces.** First decide: relation to `trait`, default bodies, `class C : Parent can A, B`, static and/or dynamic dispatch. Match name, parameter types and return type. One implementation per (type, interface).

## 4. Known trait defects (read in source, not run)
- `Type::canPerform` and `TraitSystem::canPerform` recurse forever.
- `make_shared<Type>(*this)` slices derived types.
- See also the implementation map, section 8.

## 5. Open questions
Failed conversions; ambiguity error for two conversion-only overloads; the Stage C decisions.

## 6. Next action
Batch 1 status: e03 PASS (generic hook prints OK, user-pasted); e06 PASS; regressions OK (user-reported). e01 result after the FunctionDeclaration.cpp patch not pasted yet (UNCONFIRMED; Batch 1b may not be built).
Stage C1 BUILT, probes n01, n02, n03, n05 print OK and n04 gives the "signatures only" syntax error (user-pasted, run 4). run_regressions.ps1 after C1 NOT pasted yet. Parsing and registration only, no conformance check, no codegen.
- `patch/Parser.h`: new members `isInterfaceAhead`, `parseInterface`, `isCanInterfaceAhead`, `parseCanInterface`, `parseCanInterfaceList`; `InterfaceMethodSig`, `InterfaceInfo`, `interfaceRegistry()` (interface name -> signatures) and `typeInterfaces()` (type name -> interfaces it promises).
- `patch/ParseObjects.cpp`: registries defined; `interface Name { sig; }` (soft keyword, signatures only, body = syntax error); `can A, B` after the header of a struct and of a class (`class C : Base can A, B`, the parent list now stops at `can`); free-form `T can I, J;` (dotted type names; no generics yet).
- `patch/ParseStatements.cpp`: dispatch for `interface Name {` (block-like, no `;`) and `T can I;`.
- Probes `patch/probes/conv/n01..n05`: n01 class header form, n02 struct with two interfaces, n03 free-form plus class with base, n04 body in interface (exit 1), n05 `let interface = 5;` still works. n01-n03, n05 expect `OK`.
- Registry keys are the type names as spelled in the source (module-qualified names and generic types are not matched yet).
Steps for the user: copy the three files over the repo versions (plus the Batch 1b files FunctionDeclaration.cpp, PrototypeStatements.cpp, Genericinstantiator.cpp if not copied yet), copy n01..n05 into `docs\examples\probes\conv\`, build, run `.\run_probes.ps1 -Path .\conv -ShowOutput`, then `run_regressions.ps1`, paste the output.
Next (C1b, conformance errors): for each type in `typeInterfaces()`, after its methods are registered (PrototypeStatements.cpp, struct and class `express`), compare each interface signature (name, parameter types, return type, exact) and report one error naming the type, the interface and each missing or mismatching member; inherited methods count. Needs uploaded: the header that declares `FunctionExpression` (parameter and return types), the scope API behind `scope->getOverloads(name)` (Symboltable.h), and `ConstructClassPrototype::express` (already uploaded in PrototypeStatements.cpp). Then C2: `I*` fat pointer (IRGenFunctions.cpp, IRGeneratorObjects.cpp).

## Log
- v15 (2026-12-09): Stage C1 verified by probes n01-n05. Next: C1b conformance check.
- v14 (2026-12-09): e03 PASS. Stage C1 parse/registration patch + probes n01-n05 written (not built).
- v13 (2026-12-09): regressions OK after Batch 1. e01 fix moved to FunctionDeclaration.cpp::registerInScope (covers in-struct and free-form); PrototypeStatements.cpp reverted to the original. Not built.
- v12 (2026-12-09): Batch 1 built; e06 PASS. Waiting for e03 and regressions, and for the file with `FunctionDeclaration::registerInScope` (e01).
- v11 (2026-12-09): Stage C questions answered (keep trait, fat pointer, upcast rule, failed conversions option A). Batch 1 patch written: e03 fix (Genericinstantiator.cpp), in-struct duplicate check (PrototypeStatements.cpp), probe e06. Not built.
- v10 (2026-12-09): Stage C decisions recorded (interface v1 scope, declaration forms, conformance, pointer rules). File list cut to batches.
- v9 (2026-12-09): probe run 3 (22 probes): e02, e04 PASS; e01, e03 FAIL; e05 as known. Syntax guide updated with the two gaps.
- v8 (2026-12-09): edge probes e01-e05 + `_e04_lib.os` written (not run). Syntax guide updated for built `can as` / `can implicit as`; interfaces still marked not built.
- v7 (2026-12-09): regressions reported OK by the user. Stage A and B marked VERIFIED for covered cases. Next: edge probes and syntax guide.
- v6 (2026-12-09): probe run 2 pasted: 17/17 PASS (c01-c10, i01-i07). Stage A and B built. Regressions still outstanding; next action changed to run them.
- v5 (2026-12-09): probe run 1 analysed (11 PASS, 6 FAIL of 17: c05, c08, i01, i05, i06, i07); round 2 fixes for c05, c08 and the Stage B stamping bug. Not built.
- v4 (2026-12-09): Stage B patch + probes i01-i07 written (CallStatement.cpp, ParseObjects, ExpressionStatements, LiteralStatements). Not built.
- v3 (2026-12-09): LiteralStatements.cpp needed `#include <omniscript/Statements/AccessStatements.h>`; build then reported fine by the user. Moving to Stage B decisions.
- v2 (2026-12-09): Stage A patch + probes c01-c10 written from ParseObjects, ParseFunctions, ParseExpression, ParseTypes, LiteralStatements, ExpressionStatements. Not built.
- v1 (2026-12-09): created. No compiler code changed.
