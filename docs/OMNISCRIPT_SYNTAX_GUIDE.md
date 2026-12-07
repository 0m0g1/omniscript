<!-- OMNISCRIPT_SYNTAX_GUIDE.md -->
# OmniScript syntax guide (v0, compact; language still evolving, not stable)

Status: compiler patches 1-22 verified; patch 23 (BUG-011) verified by probe (`let a: A; let b: B;` both keep field defaults). History is in `CHANGELOG.md`; bugs with repros are in `OMNISCRIPT_BUGS_AND_LIMITATIONS.md` (BUG-/LIM- ids). Regression suite `run_regressions.ps1`: 47 of 47 probes behave as expected (closures, lambdas, match, escape errors, known-limitation probes) [test]. Everything here needs an engine rebuilt with the latest patches.

## 0. What OmniScript is

One language, one toolchain, from a script to bare metal:
- **Script-like**: `os file.os` runs through the JIT; `--watch` restarts on change. No build system needed.
- **Native**: `os file.os --make -o out.exe` builds AOT through LLVM (`-O 0..3`). Targets: windows, linux, macos, android, ios, wasm, uefi.
- **C interop**: import a C header and call the library directly (libclang-based, see §11). The standard library itself is built this way over sqlite, libcurl, Vulkan, OpenGL, GLFW, OpenAL, OpenSSL, ffmpeg and others.
- **Bare metal**: freestanding UEFI apps, inline `asm`, `interrupt`/`naked` functions, `packed`, `align`, `volatile` (§14).
- **Single language**: tools, tests, build steps and helper scripts are plain `.os` files run by the JIT, separately from the main project. No `.py`, `.ps1` or Makefile layer.
- **Speed** [test: machine/date [?: not recorded here]]: geomean slowdown vs C on the published suite is 1.20x (JIT) and 1.23x (AOT). Same suite: Rust 1.31x, Go 1.28x, Java 1.16x, .NET 1.18x, Node 1.85x. JIT beats AOT on 5 of 6 benchmarks. Competitive with Java/.NET on this suite, faster than Rust/Go on this suite. Weak case: `fib` (call-heavy recursion) at about 2.2-2.45x C. `trees` is allocation-dominated and skews the geomean (Java 0.14x C, Go 0.39x C; likely bump-style allocation vs C malloc/free [?]). Harness: `docs/examples/bench/`, run `run_bench.ps1` (§12). Result CSV paths: [?: not recorded here].
- **Showcase** [author]: grep clone; a browser that renders the godotengine.org homepage and runs some JS and extensive CSS through the CSS-based UI library; emulators (GB, GBC, GBA, PS1; N64 in progress); a UEFI "OS" with mouse, GUI, terminal, text editor, file explorer and window management (kernel work in progress).
  - Provenance: only the Game Boy core is reproduced and documented (§15). Everything else above is author-reported [?: provenance not recorded]. Closures exist but are new (§6), so no showcase project uses them yet. Inheritance (BUG-010) and virtual dispatch are not built, so none can rely on them; how each project avoids them is [?: probe `grep -nE "closure\(|virtual|override|class .* : "` over the project]. The GB core (§15) uses structs and methods only.
- Syntax is close to TypeScript with C-like semantics: explicit types, pointers, manual memory with `defer`, `arena` and destructors.

Not production-stable: silent narrowing (§4), classes (§7) and several gaps below are open. Windows is the primary tested platform.

## Start here

- Writing your first script: §2, §5, §10.
- Writing a server: §2 (`--watch`), §5, §12 (HttpServer).
- Windows, drawing, GUI, terminal UI: `OMNISCRIPT_UI_CANVAS_GUIDE.md` (Canvas, Ui, TitleBar, TUI).
- Wrapping a C library: §11 (header form first).
- Targeting bare metal: §14.
- Editor setup, formatting, debugging in VS Code: §17.
- You are an AI: §1, §13, then the section for the task.

## 1. Rules for the AI

- Write complete, runnable `.os` files. State assumptions in one line.
- Use only syntax and APIs in this guide. For anything else (a module's functions, a constant) do NOT guess: give the user the exact `--doc-show` command (§13) and wait for the output.
- Prefer the safe forms marked here. Do not rely on `[?]` or `[untested]`; say so or ask for a probe. `[bug]` is a known compiler defect: avoid depending on it, use the stated workaround and name its id.
- If the user pastes a compiler error, fix from the error text; messages name the problem, file and line.
- Unimplemented features give a compile error, never a silent skip. The author fixes the compiler, not the code: if valid-looking code fails, give a minimal repro and call it a compiler gap rather than contorting the code. Workarounds here are temporary.
- Tell the user how to run what you wrote (§2), including `--watch` for servers.
- C libraries: import the C header with `extern "lib.h", "lib.dll" { }`. Hand-write `extern` declarations only when no header exists. Do not retype prototypes from documentation (§11).
- Closures: a nested function may use enclosing locals, and `closure(T) => R` is the callable type that carries them (§6) [test]. They capture by reference and cannot escape the creating function.

**Tags**: `[test]` verified by a probe or demo run · `[author]` stated by the language author · `[parser]` read from parser source, not run · `[old-doc]` from the older FFI document, not re-verified · `[bug]` probe-confirmed compiler defect or silent footgun · `[?]` unverified or open · `[untested]` compiled or written but not run.

`[test]` means the behaviour was run and observed. If a claim is `[test]`, trust it over any doubt you have (on a build with patches 1-22, see Status). `[?]` and `[untested]` mean ask for a probe before depending on it.

## 2. Running the engine

Engine: `.\bin\Release-windows-x86_64\Osengine.exe` (below: `os`). Run from the project root; paths are relative to the launch folder (a leading `/` means the drive root).
```
os file.os                      // run (JIT is the default)       os - < file.os   // source from stdin
os file.os --watch              // restart on change (also imports); use for servers. --watch-interval <ms>, --watch-no-clear
os file.os --make -o out.exe    // AOT build.  --dry = compile only.  --entry <fn>.  -O 0..3.  --target windows|linux|macos|android|ios|wasm|uefi
os file.os --target uefi --make -o out.efi --run   // freestanding UEFI app, then boot in QEMU (§14)
os a.os b.os                    // extra files are processed too
os --help | --version | --list-targets
```
- Options go BEFORE the `.os` file; everything after it is passed to the script (`main(argc, argv)`).
- IR: `os --emit-ir -O 2 -o out.ll file.os` writes LLVM IR to the `-o` file. Also `--emit-assembly`, `--emit-staticlib`, `--emit-sharedlib`, `--log-final-code`.
- Parse errors stop everything ("nothing was compiled or executed"). Misspelled options get a "Did you mean" hint.
- `--target-os <os>` is listed by `os --help` ("linux, windows, macos, etc."), next to `--target-arch <arch>` and `--target-triple <triple>` [test: seen in `--help`]. Use `--target`; that `--target-os` behaves identically is [?: probe `os file.os --dry --target-os linux`].
- JIT needs host OS = target OS; AOT can cross-compile but may fail on platform-specific symbols (e.g. `CreateThread` on Linux) [old-doc].

## 3. Layout, imports, modules

```
include "standard/1/Ui/Api.os";                    // textual paste, ';' optional, no dedup, order matters
import "standard/1/Console.os";                    // namespaced under inferred name, ';' required
module Console = import "standard/1/Console.os";   // alias, names stay under Console
let LIMIT: int = 100;
function main() => int { return 0; }               // optional; runs automatically after top-level statements
```
- `main` returns `int` or `void`; params none or `(argc: int, argv: char**)`. `os file.os` gives argc=1, argv[0]=script path; `os file.os a b` gives argc=3 [test]. A file with no `main()` just runs its top-level code [test].
- **No hoisting**: declare types, then functions, then calling code. A plain forward call is `Callable 'b' not found`; a bodiless prototype `function b() => int;` before the call makes it work [test].
- Block `module Name { ... }` must be last in the file; the alias form `module X = import "..."` has no such limit. `include` is allowed in any block, including struct/class bodies.
- Comments `//` and nestable `/* /* */ */`. `///` is a doc comment shown by the `--doc*` tools (leading `///` lines at file top describe the module). Bare `{ }` is not a statement (use `if (true) { }`).
- Relative paths resolve from the launch dir, not the `.os` file.
- Module aliases for clashing names: `HC` = Http (client), `HS` = HttpServer (both define `Response`).

**Imports**
```
import "x.os" as X;   import { foo, bar as baz } from "x.os";   import * from "x.os";   // * flattens
```
- Paths in `import` and `include` resolve from the launch dir, not from the importing `.os` file; from a subfolder use project-root paths. [?: nested import from a non-root file not recorded (§15); probe `os sub/a.os` where `a.os` imports `"b.os"` beside it]
- Use string paths. Dotted `import std.console;` means the literal path "std.console". `import "*.h"` alone silently becomes `include`; add `as` or a list to force an import.
- Inside `module {}` bodies use `module X = import "..."` (plain `import` there: [?]). Members may take `public`/`private`.
- `M.COUNTER` reads and writes a global, and imported functions see the write [test]. `include` exposes globals/functions unqualified over the same shared globals.
> **Nested functions capture enclosing locals by reference** [test] (§6). A capturing function may only be called, or passed to a `closure(T) => R` parameter or stored in a closure local; returning it or storing it elsewhere is a compile error.

## 4. Types

> **Literal and narrowing conversions still wrap, but now warn** [test; BUG-004/005/007]. The value is truncated exactly as before; the compiler prints a warning with file, line and a caret. Do not rely on wrapping. Declare narrow types with in-range values and cast explicitly when narrowing.
> - Out-of-range literals wrap in every context (variable, const, parameter, return, field, array element, ternary, hex, folded sum): `i8` 200 gives -56, `u8` 300 gives 44, `i16` 40000 gives -25536, `u32` 5000000000 gives 705032704, `let x: i8 = 100 + 100` gives -56. Warning text [test]: `Integer literal 300 does not fit in 'UInt8' (range 0 to 255); it wraps to 44`. [?] Whether every context above warns was not re-probed; only `let x: u8 = 300` and `let c: i8 = 200` are confirmed to warn.
> - Implicit narrowing of variables compiles, warns and truncates [test for `i64` to `i32`]: `Implicit narrowing of 'n' from 'Int64' to 'Int32' may lose data; write 'as Int32' if this is intended`. Also truncating, warning text not recorded [?]: `double` to `float`, `u32` to `int`, float variable to `int` (3.7 gives 3), `int` 300 to `u8` gives 44.
> - Only a float LITERAL into an `int` is an error (`The specified type is 'Int32' but value is a float`).
> - `char` from an int LITERAL is treated as a code point and only the first UTF-8 byte is kept (`char = 200` gives -61). From an int variable it truncates to 8 bits. Keep `char` literals in 0..127 (BUG-007, undecided; `let c: char = 233` gives -61 [test]; `'A'` gives 65 and `let e: u8 = 233` gives 233).

- Ints: `int`=`i32`, `i8 i16 i64 i128 i256 i512 i1024`, `bigint`; unsigned `uint`=`u32`, `u8 u16 u64 u128..u1024`, `usize`=`size_t`.
- Floats: `half f16`, `float f32`, `double f64`, `f80`, `f128`. Other: `bool void char char16 char32`.
- Strings: use `char*` and `Str.String`. `string/utf8/utf16/utf32` are scaffolding; avoid.
- Type suffixes in source order: `T*` `T**` `T&` `T?` `T[N]`. Postfix `T[N]` and prefix `[N]T` both work. `char*[4]` = array of 4 pointers; `char[4]*` = pointer to array; N>0. Parentheses work, also for globals: `let T: (fn(int) => int)[2];`. Depth caps: 10 ptr, 10 ref, 5 optional.
- Fn pointer: `fn(int, char*) => void` (param names optional).
- Generics: `List<i64>`, `Map<string, List<i64*>>`; `int`≡`i32` (`List<int>` is `List<i32>`). `unique_ptr/shared_ptr/weak_ptr` parse only.
- `nullptr` is for any pointer/ref/fnptr; `null` only for `T?` (`let p: T* = null` is an error). `T?` has `.value`, `.valueOr(d)`, `== null`.
- Implicit conversions: int to wider int, int to float, float to wider float, `char` as small int, `T[N]` to `T*`, `T` to `T?`. **Narrowing is also accepted silently** (see the callout above).
- Literals: `0xFF`, `"a\nb"`, `r"raw"`, `'&'`. Bare int is `int`, bare float is `double`. An int literal starts as `i8` and is retyped by context (`let x: i8 = 200` is -56; use `int`), while `let y = 200;` infers `int`. **Two untyped literals in one expression**: if either is outside the `int` range the expression is `i64` [test: `3217031168 + 512` prints 3217031680; earlier builds forced both to `i32` and wrapped to a negative]. Safest form for a large constant: `const K: i64 = 3217031168;` then `K + 512` [test, no warning]; `let b: i64 = ...` and `let c: u32 = ...` also compile without warning [test].
- Interpolation: backticks only, `` `n = ${n}` `` (`${n + 1}`, `${"str"}` work; `\${` prints a literal `${`). `"{n}"` does not interpolate; `"n=" + 5` is a compile error. `"a" + "b"` concatenates literals and `==` compares contents [test: `s == "ab"` true, `("a" + "b") == "ab"` true, `s == "ac"` false]. `+` on non-literal strings is NOT concatenation [test, earlier session]: use a backtick template (it writes into one of 8 rotating 512-byte buffers, so copy the result if you keep it past several more templates) or `Str.String`. A backtick string works inferred and as `char*` [test: `let t: char* = `n = ${n}`;` prints `n = 7`]. `let x: string = "Bo"` fails [test, earlier session]; use `char*`.
- Casts `x as T`, `sizeof(T)`. No heterogeneous arrays.
- Globals: zero-initialised; initialisers widen (`let G: i64 = BASE + 4;`), may call functions, run in file order. Arrays are zero-initialised and out-of-bounds access is unguarded (no corruption of neighbouring globals; informational only, not a bounds check).
- Pointer arithmetic: `p + n`, `p - n`, `n + p` scale by element size; `q - p` is an element count; `p[i]`, `*p`, `&B[3]` work.
- Integer semantics are C-like: `i32`/`u32` wrap; `as u8/i8/i16` truncate and sign-extend; `/` `%` truncate toward zero; `>>` is arithmetic on signed, logical on unsigned; `u32` vs `int` compares unsigned (`1 > -1` is false); `'0' + 5` = 53. Hex literals do not sign-extend against `i64`.

**Verified C-style rules**
- Unsigned widening zero-extends everywhere (`let x: u8 = 200; let v: i64 = x;` is 200).
- Operands narrower than `int` promote to `int` before an operator (`u8` 250 + `u8` 10 is 260). Storing back into a narrow variable truncates.
- Comparisons with literals use the literal's real value (`i8` 100 < 200 is true). [?] Narrow variable plus large literal with no wider target, or a literal above `int` range against a narrow variable: cast the variable first (`x as i64`).
- Shifts: a narrow non-literal left operand widens to a wider expected integer type (`let c: u32 = b << 24;` with `b: u8` keeps the byte). With no expected type, 8/16-bit operands promote to `int`. Inside a larger expression an `int` shift stays 32-bit, so write `(u as i64) << 24`; `i64 | ((u as int) << 24)` is wrong by design.

## 5. Statements and operators

`let x: int = 5;` `let y = 5;` (inferred `int`). `const N: int = 5;`
Ops: `+ - * / %` `== != < <= > >=` `&& || !` `& | ^ << >> ~` `?:` `??` `+= -= *= /= %= |= &= ^= <<= >>= ++ --` `&x` `p.field` `p[i]`. Ints are truthy (`if (n)`, `n && m`). Unary minus works.

> **Differs from C:** there is no `->`; use `p.field` on pointers too.

**Precedence, high to low**: unary / `as`, `* / %`, `+ -`, `<< >>`, `&`, `^`, `|`, comparisons, `&&`, `||`, `??`, `?:`; all left-associative. Casting `&&`/`||` results works for bool and int operands.

> **Differs from C:** bitwise operators bind tighter than comparisons (as in Rust): `x & m == 0` is `(x & m) == 0`. Otherwise the same as C.

Control flow: `if/else while for(let i: int = 0; i < n; i = i + 1) do{}while switch/case/default break continue return`. `return` inside loops works.
- **Unsupported**: `for (n in list)` (collections) [test]. `match` as an expression works [test, v3a05: `let v = 2; let m = match (v) { 1 => 10, 2 => 20, _ => 0 };` with `a = 9` prints 29]; built in the parser (ParseExpression.cpp): it is lowered to a chain of ternaries (`c1 ? v1 : c2 ? v2 : default`), uses the same patterns as the statement form, and the `_` arm is required: `let m = match (v) { 1 => 10, 2 => 20, _ => 0 };`. The value must be a variable or a field, not a literal or a call: `match (2)` or `match (f(1))` gives one syntax error with the caret on the value and the help text "store the value first" [test, match_expr_err]. A missing `_` arm gives `A match expression needs a default arm` [test, match_expr_err]. [?] Identifier and enum patterns, and match as a call argument or inside a lambda, are not probed.
- **Range loops** [test]: `for (i in a...b)` is inclusive, `for (i in a..<b)` exclusive; bounds may be expressions; empty ranges, nesting, `break` and `continue` work. Desugared in the parser to a counted `for` with a hidden `__reN` end variable. `0..3` (two dots) is not valid.
- **`match` (statement form)** [test, probes/match_test.os]:
  ```
  match (n) {
      1 => Console.println("one"),            // arms end with ',' or a line break
      2, 3 => Console.println("two or three")  // ',' before => lists alternatives ('|' is bitwise or)
      4...9 => { Console.println("4-9") }      // inclusive range; 10..<20 is exclusive
      _ => Console.println("other")            // default; must be last
  }
  ```
  `match` is a contextual keyword (only before `(`). The value is evaluated once. Lowered in the parser to a block holding `let __mN = x;` and an `if / else if / else` chain, so unlike `switch` a `break` or `continue` in an arm acts on the enclosing loop [test]. An arm is one statement or a `{ }` block; `break` and `continue` are allowed as arms. Errors: an arm after `_`, `_` mixed with other patterns, an empty match. A value matching no arm with no `_` does nothing (no exhaustiveness check). [?] Identifier patterns (`Red => ...`, enum members) may be read as a lambda by the expression parser: use literals until probed.
- **`try` / `catch` / `throw`** [test, experimental]:
  ```
  try { throw "boom"; } catch (e: char*) { Console.println(e); }
  try { f(); } catch (e: int) { } catch (e: Err) { } catch { }     // clauses are tried in order; `catch { }` last
  ```
  - `throw <expr>;` throws any value. A catch clause matches when its declared type is **exactly** the thrown value's type; there is no base-catches-derived matching (inheritance is not built, BUG-010). `catch { }` catches anything and must be the last clause.
  - A throw may come from any depth of calls. With no matching clause the error goes to the next enclosing `try`, in the same function or in a caller.
  - A throw inside a catch block goes to the next `try` out. `defer` actions and destructors of the scopes it leaves run, in order (LIFO), on the way out. A thrown local is moved into the error, so its destructor does not run.
  - `try` and `throw` are contextual keywords: `throw = 1` and `throw[i]` stay ordinary names, and `try` is a keyword only before `{`.
  - **Limits** [test unless marked]: the thrown value must fit in 64 bytes (larger is a compile error). Throw a typed variable or a string literal; `throw 42;` is caught as `int` [test]. A string literal matches `catch (e: char*)`; `catch (e: string)` does NOT match a thrown string literal [test] (it falls to the catch-all): write `char*`. `catch (e)` with no type is a parse error [test]; use `catch { }`. Probe coverage [test, 9 cases pass]: string, struct and int payloads, clause order (exact type), catch-all, propagation through an unmatched inner `try`, a throw inside a catch, `defer` order on unwind. **Uncaught throw**: builds before the `main` wrapper in `IRGenFunctions.cpp` end the script silently with exit code 0 [test, p8]. With the wrapper, a user `main` that lets a throw escape prints `error: uncaught exception (a throw had no matching catch)` to stderr [test], but the process exit code is STILL 0 [test, p8: `$LASTEXITCODE` 0]: the engine does not pass `main`'s return value on as the exit code at all [test, p12: `return 7;` from `main` gives exit code 0]. Do not use the exit code to detect an uncaught throw; read stderr. The error state is one global, so it is not thread-safe. Every call to a non-intrinsic function now checks the error flag afterwards (small cost).
  - Test script: `docs/examples/try_test.os` (15 cases; expected output is in its comments).
- `switch` works on `int`, `i64`, `u8`, enum values, `(o as int)`, and `char*` with string labels; const and hex labels work; bare enum labels (`case Run:`) work; stacked empty labels work; **no fall-through**.
- `defer stmt;` runs at scope exit, LIFO.
- **Bare blocks** `{ ... }` as a statement scope like an `if` body [test]. The parser lowers them to `if (true) { ... }`: block locals are not visible after the block (`Symbol 'y' could not be resolved`), an inner `let x` shadows the outer `x` (prints 2 then 1), and `defer` and destructors run at the closing brace (`in, dtor, d1, after`: LIFO). Builds before that lowering put a bare block in the function's scope.
- **Redeclaration is an error** [test]: `let x = 1; let x = 2;` in one scope gives `Variable 'x' is already declared in this scope` with the `let` underlined. Shadowing in an inner scope, the same name in sibling scopes, repeated `for` loop variables and repeated `catch (e: T)` variables are all legal [test]. Parameters are not checked: `let n` redeclaring a parameter is not an error [?].
- Keywords are lowercase and case-sensitive (`FN`, `FZ` are valid names).
- **Parse errors** name file, line and column with a caret [test]. After a syntax error the parser recovers and keeps going, so one mistake gives one error, not a cascade [test: a stray `) { ... }` inside a `try` body gives exactly 1 error]. Recovery layers: `parseProgram` (top level), `parseBlock` (per statement in a block), and the default case of `parseStatement` (skips a brace-balanced chunk without eating the newline, `;` or an unmatched `}`). Nothing is compiled or run when any parse error was found.
- `switch` lowers to `{ let __swN = x; while (true) { if / else-if chain; break; } }`: a `break` in a case leaves the switch, `continue` directly in a case is a compile error [parser]. A statement-level `{` is never an object literal (object literals only appear in expressions).

## 6. Functions

```
function add(a: int, b: int) => int { return a + b; }
function f(a: char*, n: int = 2) => void { }       // default args; no `=> R` means void
let twice = function(x: int) => int { return x * 2; };   // lambda
function id<T>(v: T) => T { return v; }            // id(x) inferred, or id<i32>(x) explicit
function add<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }  // eagerly emits add_i32, add_i64, add_f32
extern "C" fn printf(fmt: char*, ...) => int;
intrinsic fn rsqrt(x: f32) => f32 { }
```
- **Generic inference** [test]: `f(x, y)` binds type parameters from the arguments; instances are created lazily.
  - Typed variables bind their declared type; `T*` binds from `&x`; `T[N]` decays; string literals bind `char*`.
  - A bare numeric literal defaults to `int`/`double` and never overrides a type another argument fixed (`pick(a64, 5)` is `i64`).
  - Two different types for one `T` is a compile error (`'T' would be both Int32 and Int64`); cast one argument or write `pick<i64>(..)`.
  - A type parameter no argument mentions needs `f<T>(..)`. Named arguments and method calls (`obj.m(..)`) are not inferred. Explicit `f<i32>(x)` always works.
- Constrained generics infer too (`add(5, 6)`). [?] Module-qualified callee, or `i64` variable mixed with a literal: use `add<i64>(..)`.
- `<T extends ...>` goes **after** the function name. Multiple constrained params give a cartesian product. If any param is unconstrained, constraints are not enforced and instantiation is lazy.
- Named args: `f(name: "x", count: 3)`; no positional after named; variadics cannot be named.
- **Overloads** pick by param types: exact (`int`≡`i32`) beats compatible (widening, decay, nullptr, `T` to `T?`) beats coerced. Ties go to the caller's module, then first-registered. A typed variable matches exactly; a bare literal `show(5)` ties `int` and `i64` and picks `int`. Ranking is skipped with named args.
  - **[bug] BUG-012** Return-type-only overloads are accepted: the LAST declared wins and the target type is ignored. Do not write them.
- Function pointers: pass by name (the target `fn` type picks the overload); call via `arr[i](v)`, `p.fn(v)`, `(*fp)(v)`. Tables work as global, local, struct field and paren form. Module-qualified functions work as values (`apply(M.twice, 4)`). [?] As an HTTP handler (re-run needed) or with an overloaded name: use a local wrapper.
- **Lambdas** [test]: `let add = function(x: int) => int { return x + 1; };` works and `add(2)` prints 3. The form needs the `function` (or `fn`) keyword, an explicit `=> R` return type and a `{ }` block body. **Short block form** [test]: `let f = (x: int) => int { return x + 1; };` (no keyword, typed or empty parameters, explicit `=> R`, block body) also works, including directly as a call argument: `apply((x: int) => int { return x * 2; }, 4)`. A parenthesised expression such as `(1 + 2) * 3` and a match arm `(1) => ...` are unaffected. **Expression-bodied form** `(x: int) => x + 1` [test]: only in a `let` with a declared `fn(...) => R` or `closure(...) => R` type (`let c: closure(int) => int = (x: int) => x + 1;`, capturing locals works too), because the return type comes from the declared type. Anywhere else, `let f = (x: int) => x + 1;` or as a call argument, it is a syntax error [test, v3b04]: use the block form there. The message is poor and it gives 2 errors (`Expected token type: RightParen, found 'Colon'`, then `Unexpected token 'RightParen'`) instead of one; known cosmetic defect. `fn(x: int) => x + 1` is read as the function TYPE `fn(x: int) => x` followed by `+ 1`. A lambda that uses enclosing locals is a closure (below).
- Varargs: only `extern "C"`. User-defined variadics are a compile error; pass a `List<T>`.
- `T&` params: `f(b)` and `f(&b)` both work, writes go through; `T*` params work.

**Closures** [test]: two callable types. `fn(T) => R` is a single code address (C callbacks, thread entries, HTTP handlers, tables). `closure(T) => R` (`closure` is a soft keyword, only before `(` in a type) is a `{code, env}` pair. A plain `fn` converts to `closure`; the reverse is a compile error [test, v2b05]: passing a `closure` to a `fn` parameter reports `A closure cannot be converted to a plain function type (fn)...` first (no `-->` line), followed by 3 follow-on errors (`Argument 0 type mismatch`, `Call to 'useFn(...)' failed` with the `-->` line on the call, and a spurious `Non-void function must return a value`). Read the first one.
- **Capture**: a nested function that uses enclosing locals captures them **by reference** (no heap). Its hidden first parameter is the environment pointer.
- **Where a capturing function may go** [test]: it can be called, passed as an argument to a `closure(T) => R` parameter, or stored in a closure local: `let c: closure(int) => int = addk; c(3);`. A plain function can be stored the same way, `c = g;` reassigns, and `apply(c, 3)` passes the local on. Short block lambdas that capture work the same way.
- **Compile errors**: returning or otherwise escaping a capturing function [test] (`Closure 'addk' captures variables of '...' and cannot escape it`; the error has a `-->` line and underlines the whole nested function declaration [test, v2c07]); a closure type as a struct or class field [test] (`Field 'f' of 'S' cannot have a closure type`: use a plain `fn` field; the error has a `-->` line with the caret under the field name [test, v2c05]; struct fields only, a closure-typed class field has no field span yet and falls back to the class [?]); a closure global (`let g: closure(int) => int = mk;` at top level) gives `Global 'g' cannot hold a closure: a closure points at its creator's stack frame and cannot escape it` [test, v4a01]; a function with a closure return type (`function mk() => closure(int) => int`) gives `Function 'mk()' cannot return a closure: ...` plus a follow-on `Function not found in module during body generation: mk()` [test, v4a02]. The v4a01 error has a `-->` line (the whole `let`); the v4a02 errors have none yet, because `registerFunction` receives no span [test].
- **Limits** [author]: a method's `this` cannot be captured; a nested function that calls a later-declared sibling may fail (nested functions are generated at their creation point); variadic functions cannot become closures.

## 7. Structs and classes

```
struct Res {
    name: char*;                                // field needs a type or an initializer
    n: int = 0;
    constructor(n: char*) { this.name = n; }
    ~destructor() { }                           // literally "~destructor", not "~Name"
    show() => void { }                          // method
}
let a = Res("a");              // stack; destructor at scope exit
let p: Res* = new Res("h");    delete p;
let arr: Res* = new Res[2]("z");  delete[] arr;
```
- **Differs from C++:** the destructor is spelled literally `~destructor`, not `~TypeName`; the spelling is deliberate [author].
- Literals: `Pt { x: 1, y: 2 }`, `Pt { 1, 2 }`, `Pt(1, 2)`, `new Pt(1,2)`. With a constructor, args go to it; without, they initialise fields. Unset fields keep defaults.
- Default ctor/dtor are inserted independently. Destructors run on all exits in reverse order, members after owner; `List<T>` destroys elements.
- Returning a local by value is a move. Copying a struct with a destructor needs `constructor(o: Buf&)`, else pass a pointer.
- `arena a { let s: Str.String(a); let n: Res* = new(a) Res("x"); }` frees at block end.
- Raw: `CMem.malloc(sizeof(T)) as T*` (defaults do not run), `CMem.free(p as void*)`.
- Generic: `struct Box<T>`, `class Box<T> : Parent<T>`. Generic methods: `name<F>(v: T, x: F) => F`.
- **Struct vs class [author]**: only `class` has inheritance and access modifiers (`public private protected static const constexpr mutable thread_local extern virtual override final inline noexcept explicit = default` parse [parser]). A `struct` is a simple class with all-public members; `struct D : Base` and a modifier on a struct member are errors on purpose. `class` members default private; enforcement of `private` and `const` is unknown.
- Class constructors, `new C()` and class literals `C { n: 1 }` work. Write `this.n` inside a class constructor (a bare field name is `not declared in scope`). `constructor() = default;` and `destructor() = default;` parse; `= delete` is a syntax error.
- **[bug] BUG-010** A class does not inherit its base's members (`d.n` gives `Type 'D' has no member 'n'`). Inherited methods unverified.
- BUG-011 (fixed, patch 23 [test]): `let x: T;` now applies field defaults for a class and for a struct with a constructor.
- Not working yet: `static` members and virtual dispatch. Traits are untested. Not planned yet: smart pointer library types.

**Operator overloading**: `can <op> (params) => ret { }` inside the struct or free-form (`Num can * (o: Num*) => int {}`; for generics spell `T` as declared). Ops: `+ - * / %` `== != < > <= >=` `& | ^ << >>` `! ~` `++ --` `+= -= *= /= %=` `[]` `[]=`. `!=` derives from `==`; unary vs binary is by param count. Pass operands as pointers (`a + &b`). `can []= (i: int, v: int)` supports `a[i] += v`.

## 8. Enums

`enum Color { Red, Green }`, `enum class State { Idle }`. Enumerators are int32 and the enum type is an alias of int32; values must be integer literals (`A = 5`, `A = -1`, hex, negative auto-increment work; `1 << 2` and a `const` give "Enum values must be compile-time integers"). Auto-increment continues from the last explicit value.
- Bare members of a plain `enum` resolve (`let x: int = Run;`); qualify (`Mode.Run`) if another symbol has the name. Two plain enums may share a member name: the first registered wins unqualified, the second is reachable qualified. `enum class` always needs qualification.
- `==`, `!=`, `as int`, use as a parameter type, and `switch` all work. Enum methods: [?].

## 9. Strings

```
module Str = import "standard/1/String.os";   let s: Str.String;
s.append("abc"); s.appendChar(c); s.appendInt(n); s.appendString(&o); s.appendN(p, len);
s.cstr(); s.len; s.set("x"); s.clear(); s.truncate(n); s.startsWith(..); s.endsWith(..); s.equalsC(..); s.free();
```
`s += "x"`, `s == "x"`, `s[i]` work. `StrView` (`standard/1/StrView.os`, no alloc): `SV.view(cstr)`, `.slice(a,b)`, `.trim()`, `.indexOf(..)`, `==`, `[]`. `res.html/text/json(char*)` copy their argument: pass `s.cstr()`, then free your own String. A backtick string is usable as `char*` [test]; its exact type name is not documented.

## 10. Console (`module Console = import "standard/1/Console.os"`)

```
Console.println(x)    // overloads: char*, i64, f64, bool, Str.String*   (pass &s for a String)
Console.print(char*)  Console.log(char* | i32 | f32)  Console.info/warn/error(char*)   // warn+error go to STDERR
Console.printString / printlnString / infoString / warnString / errorString (s: Str.String*)
Console.readLine(out: Str.String*) => bool     // one line from stdin; false = EOF/fail
Console.flush()  Console.clear()  Console.setColor(on: bool)  Console.out() / err() => void*
```
No string formatting: use backtick interpolation or `Str.String`.

## 11. FFI: using C libraries

**Default: import the header** [author]. Point at the header; do not retype prototypes. `extern "<header>", "<lib>" { }` (header path, library path, empty body) reads the header with libclang and emits the declarations; the body is ignored and the library is linked. This is how the standard library wraps its dependencies (§0).
```
extern "windows.h", "user32.dll" { }                      // header import: prototypes from the .h, link the given lib; body ignored
```
- Header suffixes: `.h .hpp .hxx .h++ .hh .inl .ipp`.

**Library paths (both forms)**
- Library suffix: `.dll` Windows, `.so` Linux, `.dylib` macOS, `.a/.lib` static, none = platform heuristic.
- Shorthands: `extern "C"` is the C runtime (`msvcrt.dll`, `libc.so`, `libSystem.dylib`); `extern "kernel32"` is `kernel32.dll` [old-doc]. If a shorthand fails, use the full path (`"C:/Windows/System32/msvcrt.dll"`).
- Several paths in one `extern` give one entry per platform format (`.dll`, `.a`, `.so`, `.dylib`). During JIT they verify that symbols exist; during AOT the path is only used for verification at compile time, and the library may live on the system path or beside the executable [old-doc].
- Callbacks to C are plain `fn` values: a function declared at file scope, passed by name.

**Fallback: hand-written `extern`**, only when no header exists. Do not retype prototypes from documentation.
```
extern "C" fn _stricmp(a: char*, b: char*) => int;        // "C"/"C++" = linkage, not a library
extern "libc.so" fn strlen(s: char*) => u64;
extern "libc.so" let errno: int;   extern "libc.so" const EOF: int = -1;
extern "kernel32.dll" { fn Sleep(ms: u32) => void; const MAX_PATH: int = 260; }   // ';' optional
```
- Declarations may be functions (`fn`), constants (`const`) and statics (`let`/`const`). Function-pointer statics such as GLAD's `glad_glClear` are loaded only after the loader runs [old-doc]:
```
extern "dependencies/glad/gl/bin/glad_gl.dll", "dependencies/glad/gl/bin/libglad_gl.a" {
    fn gladLoadGL(loader: void*) => int;
    const glad_glClear: fn(mask: uint) => void;
}
// after glfwMakeContextCurrent(window): gladLoadGL(GetProcAddress) must succeed before glad_glClear is usable
```
- **Types must match the C signature exactly** (hand-written form only). A wrong declaration crashes at run time, not compile time.

**AOT linking** [old-doc; check against current engine]
- Linker flags come from the library paths (`libcurl.a` gives `-lcurl`, or `libcurl.lib` for MSVC). Defaults: `-lm -ldl -lpthread` on non-Windows; `user32 gdi32 shell32 kernel32 ntdll` `.lib` on Windows.
- Linkers are tried in order: `clang++`, `g++`, and `link` on Windows. If all fail, the error lists the available linkers and the last error.
- Non-system dynamic libraries that the program needs are copied beside the output; system libraries (`kernel32`, `user32`, `msvcrt`, `ntdll`, `/lib`, `/usr/lib`, `libc`, `libm`, `libpthread`) are not. A copy is deleted again if static resolution succeeded, or dynamic resolution or resolver creation failed.
- A symbol table (globals, functions, aliases, with types and argument lists) is written to a file during AOT, which helps verify FFI declarations. Executable permissions are set on non-Windows.

**Bundled dependencies** (`dependencies/`, listed in `deps.json`): ffmpeg, glad, glfw, libcurl, llvm, lunasvg, miniaudio, omivideo, openal-soft, openssl, quest, sqlite, stb, toolchain, vk, webp. Std wrappers: glfw=`CGlfw`, glad/OpenGL=`COpenGL`, vk=`CVulkan`, libcurl=`CCurl`, sqlite=`CSqlite`, openssl=`CSsl`, openal=`COpenAL`, ffmpeg=`CFfmpeg`. The wrappers for the others (stb, lunasvg, webp, miniaudio) are [?]; TODO: add a "verified on" column.

**C++ libraries**: templates and overloaded functions in imported C++ headers [test]. Exceptions and non-trivial classes [?]: do not promise them until a probe says so. TODO: keep a public list of libraries known to work.

**FFI is not an ecosystem** [author]. Header import removes the per-library binding cost. It does not provide a package registry (`dependencies/` + `deps.json` is vendoring, not resolution), in-language libraries built on OmniScript generics/closures, or C++ behavioural interop: headers give signatures, not semantics (vtables, exceptions, ownership across the boundary).

## 12. Standard library (`standard/1/<File>.os`)

- T0 raw C (`standard/1/c/*.os`): CMem CString CFile CConsole CMath CTime COs CStdioExtra CThread CNet CDl CGlfw CVulkan COpenGL COpenAL CCurl CSqlite CSsl CZlib CFfmpeg CImage CFont (file names can differ: `Canvas.os` imports `c/mem.os`, `c/glfw.os`, `c/opengl.os`, `c/vulkan.os`, `c/svg.os`)
- T1: Core Mem String StringView(StrView.os) Math Random Time Arena
- T2: List Collections Map Set Queue Stack Deque PriorityQueue Algo Iter
- T3: Text Regex Json Csv Toml Yaml Xml Binary
- T4: Console IO Sys Path Fs Process Log Cli
- T5: Thread Channel Tasks(Async.os) Net Http HttpServer Ws Tls
- T6: Crypto Compress Db Uuid DateTime Config
- T7: Window Input OpenGL Vk(Vulkan.os) Canvas Image Font Audio Video Gui
- T8: Ffi Reflect Test Bench Debug
- Benchmarks (cited in §0): harness in `docs/examples/bench/`, run `run_bench.ps1`.

Import pattern: `module X = import "standard/1/<File>.os";` then `X.Type`, `X.fn()`; method-style calls on structs (`db.open(..)`, `srv.get(..)`). Not yet: smart pointer library types, for-in, ranges. Signatures are NOT listed here; use `--doc-show` (§13).

**Behaviour notes** (what `--doc-show` cannot tell you)
- **HttpServer**: handler is `fn(req: HS.Request*, res: HS.Response*) => void`, a local function. Register `serveStatic("/", dir)` LAST (catch-all GET). `listen(port)` blocks and returns false on bind failure: always check (it fails silently otherwise). One thread per connection, so guard shared globals with a Mutex. `Http.Response.finalUrl` leaks (small).
- **Sqlite**: always `?` binds (1-based; columns 0-based), never build SQL from user text. `step()` returns `Sql.ROW`(100)/`Sql.DONE`(101)/error: check on writes. `colText` is valid only until the next `step/reset/finalize`: copy it. Wrap a request's DB work in `db.lock()`/`db.unlock()`. Money = integer cents.
- **List<T>**: `free()` releases the buffer, not element contents.
- **Thread**: entry must be `fn(void*) => u32` (local function). `Mutex` needs `init()` before use and `free()` after.
- **Fs / String**: out-params are pointers (`&out`). The caller frees any `Str.String` it receives.

## 13. Discovering APIs

```
os --doc-show standard/1/Console.os [--kind method]          // everything in ONE file: signature, summary, line
os --doc-search standard/1/std.os mutex [--kind k] [--limit n]  // <ROOT file> then <query>: searches the whole library
os --doc-list standard/1/std.os [--kind function] [-o -]     // one-line-per-item index
os --doc <module|file> [-o f.md] [--html]    os --doc-all standard/1/std.os [--split] [--html] [-o out]
```
- `--kind`: module function method struct class enum field constant variable type(=struct/class/enum) member(=method/field). `--all` widens output [?].
- Files without `///` comments print bare declarations. Signatures may use the file's aliases (`L.List`, `Str.String`). Paths are case-insensitive on Windows.
- For the AI: to document a module, ask for `--doc-show standard/1/<File>.os`; to check a name exists, ask for `--doc-search standard/1/std.os <name>`.

**Dumping APIs to a text file** (PowerShell, script not yet run; `$mods` takes subpaths such as `'Canvas/Types'`):
```
$os = ".\bin\Release-windows-x86_64\Osengine.exe"
$mods = 'IO','Time'
$mods | ForEach-Object {
  "===== $_ ====="
  & $os --doc-show "standard/1/$_.os" *>&1
} | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' } | Set-Content -Encoding utf8 apis.txt
```
- `file not found` (labelled `parse error:`) means not dumped; list real names with `Get-ChildItem -Recurse -Filter *.os <library folder>`.
- `0 items` does not mean no API. Print the source; if it only has `include` lines (e.g. `Canvas.os`), dump those files.
- Dumps give signatures, not behaviour. Send the function body (`:N` is its line) or run a probe. Do not paste signatures into this guide.

## 14. Bare metal / UEFI

Intended for kernels, firmware apps and drivers; x86 only where noted.

**Build and boot** [test: boots in QEMU]. `os --target uefi --make -o out.efi file.os --run` builds a PE32+ EFI application (entry via `--entry <fn>`, no C runtime, `/nodefaultlib`, no stack probes), writes `<folder of file.os>/esp/EFI/BOOT/BOOTX64.EFI`, and with `--run` boots it in QEMU (auto-finds `C:\Program Files\qemu` and edk2 firmware; override with `--qemu <exe>` and `--ovmf <file.fd>`). `--target uefi` defaults to `-O 0`. Needs `lld-link` (`--toolchain <folder>`, `$OMNISCRIPT_TOOLCHAIN/bin`, `<exe dir>/toolchain/bin`, `C:/Program Files/LLVM/bin`, or PATH).

**Layout checks** [test]
```
offsetof(Idtr, base)                       // int, compile-time
static_assert(sizeof(Idtr) == 10, "Idtr must be 10 bytes");   // message optional
packed struct Idtr { limit: u16; base: u64; }                 // no padding: sizeof 10 (plain struct = 16)
```
`packed` is contextual (only before `struct`). It works for non-generic and generic structs (`Box<u32>` with `a: u8; b: T` is 5 bytes); unaligned field access works.

**Variable alignment** [test]
```
let PAGE: u8[4096] align(4096);        // global
function f() => int { let buf: u8[64] align(64); buf[0] = 1; return buf[0] as int; }
```
`align(N)` goes after the type and before any `=`; N is a power of two from 1 to 65536 (else a syntax error; `align(0)` gives the unhelpful `Expected token type: RightParen`). It only raises alignment and is recorded by variable NAME, so every variable with that name gets it (over-aligned, never mis-aligned). Not for struct fields or types.

**Volatile** [test: correct at run time; `-O 2` IR has `load volatile` / `store volatile`]
```
let p: volatile u32* = addr as volatile u32*;    // loads/stores through p are volatile
function vw(p: volatile u32*, v: u32) => void { p[0] = v; }   // a plain u32* argument is accepted
let VX: volatile u32 = 0;                        // plain variable: its own loads/stores are volatile
```
- In a TYPE `volatile` is valid only on pointers (`volatile u32**` = pointer to pointer to volatile). On a `let`, `volatile T` marks the variable. In a parameter, return type or non-pointer field it is a type error. `volatile let x` also works.
- Intrinsics `volatile_load_<t>(p)` / `volatile_store_<t>(p, v)` (`u8 u16 u32 u64`) must be declared first with a matching pointee: `intrinsic fn volatile_load_u32(p: u32*) => u32;` and `intrinsic fn volatile_store_u32(p: u32*, v: u32) => void;` (the `;` and `{ }` forms both work). Undeclared use gives `Callable not found`. They work on plain `u32*`.

**Serial and port I/O**: `include "standard/1/Serial.os";` gives `outb/inb/outw/inw/outl/inl`, `ioWait`, and a 16550 driver: `serialInit(COM1[, divisor])` (false = no UART), `serialWrite/serialWriteln(port, char*)`, `serialWriteByte`, `serialWriteHex(port, u64)`, `serialWriteDec(port, u64)`, `serialReadByte`, `serialTryRead(port, u8*)`. x86 and privileged code only. `docs/examples/serial_hello.os` is the smoke test [untested].

**Interrupt and naked functions** (x86) [?: compile; IR for `x86_intrcc` / `naked` unchecked]
```
interrupt function isr(frame: void*) { }            // x86_intrcc, byval frame, no red zone
interrupt function fault(frame: void*, code: u64) { }   // with an error code
naked function entry() { asm("hlt"); }
```
Attributes are tied to the function NAME (every overload; not methods or generics). `isr as u64` for an IDT entry is untested.

**Inline asm** [test]. Intel syntax by default; `asm att(...)` selects AT&T (a literal `$` is written `$$`); non-x86 targets force AT&T.
```
asm("cli");                                                         // statement, no operands
asm("out dx, al" : : "{al}"(val), "{dx}"(port));                    // template : outputs : inputs : clobbers
let v: u8 = asm("in al, dx" : "={al}"(u8) : "{dx}"(port));          // expression: the output carries its TYPE
asm att("movl $$5, %eax" : "={eax}"(int));
asm { code: "out dx, al"; in al: val; in dx: port; clobber memory; }   // structured block
let w: u64 = asm { code: "mov $0, cr3"; out r: u64; };
```
- Sections are `template : outputs : inputs : clobbers`; `::` is an empty section. **At most one output.** `return asm(..)` and `let r: int = asm(..)` both work.
- Block entries use a colon: `in dx: port;` `out al: u8;`. `in reg: expr` means `"{reg}"`; `out reg: type` means `"={reg}"`; a string instead of a register is a raw LLVM constraint. Clobbers are `memory`, `cc` or register names.
- Always has side effects and clobbers memory. Integer inputs are zero-extended or truncated to the register width; pointers go to 64-bit registers. An unknown register, a struct input, a second output, or a block without `code:` is a compile error.
- `asm` is a keyword only in the shapes `asm ( "..."`, `asm att|intel ( "..."` and `asm { code|in|out|clobber|dialect`; elsewhere it is an ordinary name.

**Compiler failures**: after a fatal error (target machine, linker, output file, module verification) the engine prints one message and exits with code 1 instead of aborting with `terminate called after throwing an instance of 'std::runtime_error'` [?: code written, not yet rebuilt].

## 15. Checks and caveats

- Uncalled non-generic functions and methods are type-checked; uncalled generics are not (lazy instantiation) [test]. [author decision, not implemented: uncalled functions will stop being checked, so do not rely on this.]
- `import "*.h"` means include. Prefer string import paths. `include` vs `import` path handling is not a bug (BUG-014 closed).
- Bare-literal calls tie across `int`/`i64` overloads: type the argument.
- `new T(arg)` without a constructor initialises fields. `main` args work as in §3.
- In PowerShell test runners, `RemoteException` is just PowerShell wrapping stderr, not a crash.
- Probes that print need `module Console = import "standard/1/Console.os";`.

**Proven working: Game Boy core** (`docs/examples/gb/gb.os`, `test_gb.os` passes: loadRom, LD/LDH/ADD/CALL/RET, serial capture, frame loop reaching VBlank). It relies on: global fixed storage `let ROM: u8[2097152];` and `let HEXD: char* = "...";`; one struct with ~70 scalar fields and ~70 methods calling each other as `this.m(..)`; `let gb: Mod.GameBoy;` default-constructing from another file; `switch (int)` with hex cases; ternaries in bit expressions; `x as u8`; `!(a && b)`; `~`; `i64` fields; `char*` `==`. Whether `import "gb.os"` resolves from the launch dir or from the importing file was not recorded (general rule and probe: §3); if it fails use the project-root path. The other showcase projects (§0) should get entries like this one.

## 16. Open items

Bugs (details in `OMNISCRIPT_BUGS_AND_LIMITATIONS.md`):
- BUG-004/005: out-of-range literals and implicit narrowing now WARN but still wrap (error planned).
- BUG-007: int literal into `char` keeps only the first UTF-8 byte (undecided).
- BUG-010: classes do not inherit base members.  BUG-012: return-only overloads accepted.

Unverified: `match` with identifier or enum patterns, `try` inside threads, `throw` across an `extern` callback; HTTP handler as `M.handle` (re-run t19c); `static` (K10), virtual dispatch (K12), `= delete` (K13); enforcement of `private`/`const`; plain `import` inside a module body; the leading `<Number extends ...>` form; `match` as an expression with identifier or enum patterns; backtick string type.
Bare-metal [untested]: `interrupt`/`naked` IR (check with `--emit-ir -O 2`), `isr as u64`, `Serial.os` on QEMU, interrupt/naked on overloads, methods and generics.
Closed: `--target-os` is listed in `--help` (§2); equivalence with `--target` not probed.
Fixed (kept for reference): BUG-001, 002, 003, 006, 008, 009, 011, 013, 015.

**Not yet built**: traits, smart pointer library types, `for-in` over collections, `static`, virtual dispatch, untyped lambda parameters `(x) => ...`. Ranges (`a...b`, `a..<b`) and statement `match` are built (§5); `match` as an expression works for variable and field values with literal and range patterns (§5). `try/catch` exists but is experimental (§5): exact-type matching only, 64-byte payloads.

## 17. Editor tooling (VS Code extension: language server, formatter, debugger)

One extension (plain JavaScript, `package.json` v0.6.0), language id `omniscript`, files `.os`. It drives the engine; it does not replace it. Install: `npx @vscode/vsce package`, then `code --install-extension x.vsix --force`, then Developer: Reload Window.

**Engine lookup**: setting `omniscript.enginePath`, else walk up from the workspace for `bin/Release-*/Osengine(.exe)`, else PATH. Other settings: `engineRoot`, `stdlibRoot`, `lint` (`onSave`|`off`), `autoEntry`, `engineArgs`.

**Language server** [author: tested in VS Code, works]
- Diagnostics: instant local checks (unterminated strings/comments, bracket matching, `for-in`) on every change; engine diagnostics on save via `os --dry -o <tmp> ...` (first error per line kept).
- Hover (signature + `///` docs), signature help, completion (keywords, types, snippets, `Alias.` and `var.` members from the stdlib index and from source), go to definition, find references, rename (refused for stdlib/`standard/` targets and clashing names), document highlight, outline, workspace symbols (Ctrl+T), semantic tokens, ctrl+click on `import`/`include` paths.
- Include fragments: a file that only works inside an entry file (e.g. `uefi.os` in `main.os`) is linted by compiling the single sibling `.os` that `include`s it. Override with `// @entry <path>` in the fragment; pass flags with `// @lint-args --target uefi` in the entry file (first 40 lines).
- Code lenses above `function main(`: Run, Run with --debug, Check (`--dry`), Debug; above `efi_main`: Build UEFI and boot / Build only. Setting `omniscript.codeLens`.
- Known limits: member lookup on an unknown receiver type can over-match on rename; references do not see files that merely include the current file.

**Formatter** [author: built and in daily use for a long time, no breakage reported]
```
os --format <files|dirs|-> [--check] [--write] [--no-parser] [--generics keep|leading|trailing] [--semicolons keep|add]
os --format-all <root.os>
```
- `-` reads stdin, writes stdout. `--check` reports only; `--write` rewrites files.
- Token-based: comments are kept verbatim, line breaks are never moved by themselves. With the parser (default) it joins line breaks inside ONE statement; any parse error means nothing is joined (layout-only). `--semicolons add` appends a missing `;` to simple statements only; there is no `remove`.
- In VS Code: Format Document (whole file, no range formatting). Settings `omniscript.formatGenerics`, `formatUseParser` (default true), `formatSemicolons` (default keep).

**Debugger** [author: verified in VS Code on `docs/examples/gb/emu.os`]
- F5, the Debug code lens, or commands `omniscript.debugAot` / `debugJit` / `lensDebug`. Debug type `omniscript`. It builds `os ... -g --make -o %TEMP%\omniscript-debug\<name>.<ts>.exe`, then runs it under `lldb-dap` (shipped in `dependencies\toolchain\llvm-mingw\bin`; override with `omniscript.debuggerPath`). The temp exe is deleted when the session ends.
- Works: breakpoints (also in `include`d files), step in/out/over, call stack, locals, `this`, globals, typed pointers, expandable structs, `Str.String` shown as text, Watch expressions, editing integer values.
- "Debug (JIT)" is the same native `-g` build as AOT; there is no in-process JIT debugging.
- Launch options: `program` (a path not ending in `.os` is debugged as a ready exe), `args`, `cwd`, `console`, `stopOnEntry`, `env`, `sourceMap`, `toolchain`, `engineArgs`, `summaries` (default true).
- Known limits: a `let` shows garbage until its line has run (hoisted allocas); hidden class fields (vtable/parent) appear as `fieldN`; global names containing a dot cannot be used in Watch (use the Globals panel or `` `target variable N64.X ``); Watch uses C rules (`this->x`, not `this.x`); generic instance names are mangled; no UEFI or Android debugging.