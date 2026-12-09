# OmniScript: `can as` and interfaces, A to Z (v5, 2026-12-09)

## 0. Rules for every chat
- **Keep this file current.** Whenever a decision, file location, patch, test result or open question changes, update this file in the same reply, bump the version and add a log line. The next chat relies on it.
- Claude can't build or run OmniScript. The user builds (`make config=release -j7`) and pastes the output.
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

## 3. Steps
**Stage A: explicit `as`** (status: BUILDS. Probe run 1 (user, jit): c01-c04, c06, c07, c09, c10 PASS (both spellings in and outside the struct work; two targets; pointer source keeps the plain cast; hook runs once). c05 and c08 failed, fix written (below). run_regressions.ps1 NOT pasted yet, so NOT FULLY VERIFIED)
1. Parser: `can as` branch in `parseStruct` and in `isOutOfStructOperatorAhead` / `parseOutOfStructOperator` (the current matcher requires `(` after the operator). Cover the generic form.
2. Name the method `Type.operator as <canonical target>`.
3. Check parameters, return type and duplicates.
4. `ASTCast::express`: user value type with a hook becomes a method call, before the `CastExpression` fallback. Missing hook gives a clear error.
5. Probes: both spellings; inside and outside the struct; missing hook; duplicate; wrong return type; parameter given; pointer source; `safe` pointer target; generic type; imported module type.
6. Build, run probes and `run_regressions.ps1`, then update the syntax guide.

Patch files (folder `patch/`, copy over the repo versions; line endings are CRLF as in the originals):
- `ParseObjects.cpp`: `can as` in `parseStruct` and `parseOutOfStructOperator`; lookahead in `isOutOfStructOperatorAhead`. Not added to `parseClass`.
- `ParseFunctions.cpp`: global `g_canAsShortReturn`; `parseFunctionDeclaration` then skips `parseParameters` and `=>` and uses it as the return type (short form).
- `ExpressionStatements.cpp`: `castHookSuffix(target)` = `as:` + target type text without spaces. The hook is the method `Type.operatoras:<T>`.
- `LiteralStatements.cpp`: in `ASTCast::express`, after the literal branch: probe the operand on a clone in a temp scope; if `hasOperatorMethod` finds the hook, lower to a method call; check the result type equals the target; for a struct/class VALUE cast to an integer, float or bool with no hook, report "no conversion 'can as T' is defined".
Probes: `patch/probes/conv/c01..c10`.
Probe run 1 findings and fixes (round 2, NOT built):
- c05 (no hook): the front-end error did not fire; the old IR error "Unsupported cast from '%Meters = type { i64 }' to 'i64'" appeared (still an error, exit 1). Cause: my check required Kind::Struct/Class and the type's kind is something else. Now: any non-pointer user type except Kind::Enum. RISK: if an enum's type is not Kind::Enum, `enumValue as int` would now fail: run_regressions.ps1 must be run.
- c08 (parameter given): no error and exit 0. Now `parseFunctionDeclaration` rejects a parameter list in the full form ("takes no parameters"), via global `g_canAsNoParams` (ParseFunctions.cpp). Copy to `docs\examples\probes\conv\`, run `.\run_probes.ps1 -Path .\conv -ShowOutput`.

UNCONFIRMED risks to read first if the build or probes fail:
1. `MemberAccess`, `UserDefinedType`, `isIntegerKind` / `isFloatKind` may need an `#include` in LiteralStatements.cpp.
2. `parseType()` stopping at `(` and `{` after the target type (c02, c04, c01, c03).
3. `Type::toString()` must give the same text when the parser resolves the target and when the cast does (type names with a module prefix, c01 with a user type).
4. `hasOperatorMethod` is declared locally in LiteralStatements.cpp: it must be a plain function in namespace Omniscript (it is in ExpressionStatements.cpp).
5. Probing the operand on a clone could report an error twice if the operand itself has an error (same trade-off as unary operators).
6. Generic types (`Box<T> can as T`) are untested: the method name contains the target's text, not the substituted one.

**Stage B: implicit conversion** (status: PATCH WRITTEN, NOT BUILT; depends on Stage A being verified)
Files in `patch/` (all four Stage A files again, now with Stage B, plus `CallStatement.cpp`):
- `ParseObjects.cpp`: `can implicit as T` in `parseStruct`, `parseOutOfStructOperator` and the lookahead.
- `ExpressionStatements.cpp`: `castHookSuffix(target, implicitHook)` (`as:T` or `implicit-as:T`) and `hasImplicitConversion`.
- `LiteralStatements.cpp`: explicit `x as T` also uses an implicit hook.
- `CallStatement.cpp`: `processRegularPositionalArgument` converts the argument by calling the hook; `matchArgumentsToParameters` accepts it. Ranking is unchanged: a candidate that fits only through conversion lands in tier 2 (tried after exact and compatible ones), so an exact overload wins.
Probes: `patch/probes/conv/i01..i07`.
NOT DONE: error when two overloads both fit only through conversion (the first one is taken silently); assignments, `let x: T = v`, `return`, operator operands; generic types.
Probe run 1: i03 and i04 PASS (implicit hook with `as`; exact overload wins). i02 passed but only by accident. i01, i05, i06, i07 FAILED with "Argument 0 type mismatch": confirmed cause = `Call::coerceArgumentTypes` (called from `resolveOverload`) stamps the parameter type (i64) onto the argument, so the argument looked like an i64 and the hook was never seen.
Round 2 fix (NOT built): `g_anyImplicitConversion` (set by the parser, defined in ParseObjects.cpp) plus a file-static `g_coerceScope` in CallStatement.cpp. When an implicit hook exists, `coerceArgumentTypes` probes the argument on a clone and does NOT stamp the type if the argument has an implicit conversion to the parameter type. Cost is zero when no `can implicit as` exists. The named-argument stamping (~line 1685) is untouched: named arguments do not convert yet.
Remaining risk: the argument is expressed more than once (probe, evaluateArguments, hook call).

**Stage C: interfaces.** First decide: relation to `trait`, default bodies, `class C : Parent can A, B`, static and/or dynamic dispatch. Match name, parameter types and return type. One implementation per (type, interface).

## 4. Known trait defects (read in source, not run)
- `Type::canPerform` and `TraitSystem::canPerform` recurse forever.
- `make_shared<Type>(*this)` slices derived types.
- See also the implementation map, section 8.

## 5. Open questions
Implicit marker; failed conversions; the Stage C decisions.

## 6. Next action
Stage A first. User: copy the 4 files from `patch/` into the repo, build (`make config=release -j7`), copy the probes, run them, paste the output here. Then fix failures, run `run_regressions.ps1`, update the syntax guide, and mark Stage A VERIFIED.

## Log
- v5 (2026-12-09): probe run 1 analysed (11 PASS, 6 FAIL of 17: c05, c08, i01, i05, i06, i07); round 2 fixes for c05, c08 and the Stage B stamping bug. Not built.
- v4 (2026-12-09): Stage B patch + probes i01-i07 written (CallStatement.cpp, ParseObjects, ExpressionStatements, LiteralStatements). Not built.
- v3 (2026-12-09): LiteralStatements.cpp needed `#include <omniscript/Statements/AccessStatements.h>`; build then reported fine by the user. Moving to Stage B decisions.
- v2 (2026-12-09): Stage A patch + probes c01-c10 written from ParseObjects, ParseFunctions, ParseExpression, ParseTypes, LiteralStatements, ExpressionStatements. Not built.
- v1 (2026-12-09): created. No compiler code changed.
