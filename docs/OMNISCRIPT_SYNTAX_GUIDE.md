# OmniScript syntax guide (v14, compact)

**Changed in v14** (round3 + syntax_probe, 2026-12-03)
- Global initialisers: `int` const/var widens to `i64`/`f64`, u32 const works, function call and top-level assignment work, init order is file order. The old "type error" note is gone.
- Bare member names of a plain `enum` resolve (`let x: int = Run;`); enum ==/!=/`as int`/explicit values, `switch (o as int)` and const case labels work. Bare `case Run:` labels stay [?].
- Casting `&&`/`||` results works for bool and int operands; precedence table fully probe-confirmed.
- `main(argc, argv)` with extra args confirmed; file-level code with no `main()` runs.
- Out-of-bounds read/write: unguarded, no adjacent-global corruption (informational only).
- fn-pointer tables (global, local, struct field, paren form), `T&`/`T*` params and pointer arithmetic confirmed.
- Nested-fn capture is still the one open gap (t04a); parameter workaround confirmed (t04b). By-design notes kept (32-bit shift in a larger expr, no fall-through).
- §14 pruned to what is still open; two new `[?]` items (bare enum case labels, duplicate member names across plain enums).

## 0. Rules for the AI
- Write complete, runnable `.os` files. State assumptions in one line.
- Use only syntax and APIs in this guide. For anything else (a module's functions, a constant), do NOT guess: give the user the exact `--doc-show` command (§12b) and wait for the output.
- Prefer the safe forms marked in this guide; avoid anything tagged [?].
- If the user pastes a compiler error, fix from the error text (the engine's messages are descriptive: they name the problem, file and line).
- Unimplemented features give a compile error, never a silent skip. The author fixes the compiler, not the code: if valid-looking code fails, don't contort it; give a minimal repro and say it looks like a compiler gap. Workarounds in this guide are temporary.
- Tell the user how to run what you wrote (§12b), including `--watch` for servers.

Tags: [ok] seen working · [test] probe-confirmed · [demo] ownership_demo.os · [author] stated by language author · [parser] from parser source, not run · [?] unverified (don't rely on it; prefer the safe form shown).

## 1. Layout
```
include "standard/1/Ui/Api.os";                    // textual paste, ';' optional, no dedup, order matters
import "standard/1/Console.os";                    // namespaced under inferred name, ';' required
module Console = import "standard/1/Console.os";   // alias, names stay under Console. [ok]
let LIMIT: int = 100;
function main() => int { return 0; }               // optional; runs after top-level statements. int|void return; params none or (argc:int, argv:char**) (`os file.os` gives argc=1, argv[0]=script path [test]; `os file.os a b` gives argc=3, argv[1]=a, argv[2]=b [test 2026-12-03, t09]). `main` runs automatically without being called [test 2026-12-03, p26]
```
- File-level statements run in order; a file with no `main()` just runs its top-level code [test 2026-12-03, t14]. **No hoisting**: declare types → functions → calling code.
- Block `module Name { ... }` must be last in file. Alias form `module X = import "..."` has no such limit.
- `include` is allowed in any block, and inside struct/class bodies.
- Comments `//` and nestable `/* /* */ */`. `///` = doc comment: shown by the `--doc*` tools; leading `///` lines at file top describe the module. Bare `{ }` is not a statement (use `if (true) { }`).
- Relative paths resolve from launch dir, not the .os file.
- Alias clashing modules: `HC` = Http (client), `HS` = HttpServer (both define `Response`).
- Nested functions allowed but do **not** capture enclosing locals [test 2026-12-01; test 2026-12-03, t04a]: exit 1, runtime error `Variable 'base' not found in scope`. Pass values as parameters (a nested fn with a parameter instead works [test 2026-12-03, t04b]). (Compiler gap or design: ask the author.)

## 2. Imports
```
import "x.os" as X;     import { foo, bar as baz } from "x.os";     import * from "x.os";   // * flattens
```
- `import "*.h"` alone silently becomes `include`; add `as`/list to force import.
- Dotted `import std.console;` = literal path "std.console"; **use string paths**.
- Inside `module {}` bodies use `module X = import "..."` (plain import [?]). Members may take `public`/`private`.
- Everything in `standard/1/std.os` works. Module list (§12).
- `module M = import "f.os";` then `M.COUNTER` reads **and writes** a global, and imported functions see the write [test 2026-12-01]. `include "f.os"` instead exposes globals/functions unqualified (`COUNTER`, `bump()`) over the same shared globals; no dedup, order matters.

## 3. Types
- Ints: `int`=`i32`, `i8 i16 i64 i128 i256 i512 i1024`, `bigint`; unsigned `uint`=`u32`, `u8 u16 u64 u128..u1024`, `usize`=`size_t`.
- Floats: `half f16`, `float f32`, `double f64`, `f80`, `f128`. Other: `bool void char char16 char32`.
- Strings: use `char*` and `Str.String`. `string/utf8/utf16/utf32` are scaffolding, avoid.
- Suffixes, source order: `T*` `T**` `T&` `T?` `T[N]` (**postfix only**; `[N]T` not valid). `char*[4]` = array of 4 ptrs; `char[4]*` = ptr to array. N>0. Parens `(fn(T)=>T)[8]` work, also as a global `let T: (fn(int) => int)[2];` (zero-initialised; `T[0] = f;`, `T[k](v)` call) [test 2026-12-03, `p14_fnptr_table.os`]; the parser also accepts `*`, `&`, `?` after the closing paren. The prefix form `[N]fn(..)` is accepted by `parseType` in source [?, not run]. Depth caps: 10 ptr, 10 ref, 5 optional.
- Fn pointer: `fn(int, char*) => void` (param names optional).
- Generics: `List<i64>`, `Map<string, List<i64*>>`. Mangling: `*`→ptr `&`→ref `?`→opt `[`→arr; `int`≡`i32` (`List<int>` is `List<i32>`).
- `unique_ptr/shared_ptr/weak_ptr` parse only; stdlib support planned.
- **`nullptr`** → any pointer/ref/fnptr. **`null`** → only `T?` (`let p: T* = null` is an error). `T?`: `.value`, `.valueOr(d)`, compare `== null` [demo].
- Implicit: int→wider int, int→float, float→wider float, `char` acts as small int, `T[N]`→`T*` [test: `return A;`, `A as char*`, `f(A)`, for globals and locals], `T`→`T?`. Local `i64`/`f64` from an `int` variable (incl. negative) works [test 2026-12-03, t01e]. Global initialisers widen too: `const BASE: int = 0x100; let G1: i64 = BASE + 4;` works, as do the cast form, a `u32` const and `f64` [test 2026-12-03, t01a–t01d].\n- Global initialisers: may call a function (`let GD: int = mk();`) and may be a top-level assignment [test 2026-12-03, t12]. Init runs in file order (`A`, `B = A*2`, `C = B*2` gives the right values at file level and in `main`) [test 2026-12-03, t13].
- Pointer arithmetic [test 2026-12-03, `p19`, `p6_ptr.os`, t03a–t03g]: `p + n`, `p - n`, `n + p` (literal left) scale by element size; `q - p` is an element count. `p[i]`, `*p`, `&B[3]`, `p = p + 1`, `u8*` as `u32*` work; `u32* + 1` scales by 4; with or without a type annotation, and the cast workaround also works.
- Integer semantics are C-like [test 2026-12-01]: `i32`/`u32` wrap; `as u8/i8/i16` truncate and sign-extend; `/` `%` truncate toward zero; `>>` arithmetic on signed, logical on unsigned; `u32` vs `int` compare is unsigned (`1 > -1` is false); `'0' + 5` = 53. Hex literals do not sign-extend against `i64` (`0x80000000` into `i64` = 2147483648; `v & 0xFF`, `| 0xE0` fine; `1 << 40` ok).
- Shifts [test 2026-12-03, `p18_shift_widen.os`]: a narrow non-literal left operand widens to a wider expected integer type (`let c: u32 = b << 24;` with `b: u8` keeps the byte; same for `u64`). With no expected type, 8/16-bit left operands promote to `i32`. A 32-bit shift into `u32` still wraps. Older engines shifted in the left operand's width. By the same rule `(u as int) << 24` assigned to `i64` should now shift in 64 bits (0x81 gives a positive value; before the patch -2130706432) [`p1_ints.os` reports ok, expected value not checked]. Inside a larger expression it is still a 32-bit shift: `i64 | ((u as int) << 24)` gives -2130706176 [test 2026-12-03], so write `(u as i64) << 24`. `(u8 as i64) << 24` and `i64 | ((u as i64) << 24)` are correct; an `int` shift stays 32-bit [test 2026-12-03, t08]. The p1 last line (want 2164261120) failing is by design, not a bug.
- Global arrays are zero-initialised (`let A: i64[4]; A[3] == 0`) [test 2026-12-01]. Out-of-bounds read/write is not guarded and does not corrupt an adjacent global: `A[4] = 99` reads back 99 with `Z[0]` untouched; `A[-1] = 77` likewise; a local `u8 L[4]` read-back also fine [test 2026-12-03, t07, t07b]. Informational only, not a bounds check.
- Literals: int literal starts `i8`, retyped by context (`let x: i8 = 200` silently = -56; use `int`). Bare int=`int`, float=`double`. Mixed arithmetic/bitwise between `int` and a narrower operand (a `u8` array element, a hex literal like `0xFE`) promotes to `int` [test]: `(tile & 0xFE) + (row >> 3)` is `int`. `0xFF`, `"a\nb"`, `r"raw"`, `'&'`.
- Interpolation: backticks only, `` `n = ${n}` ``. `"{n}"` does not interpolate; `"n=" + 5` is a compile error [test 2026-12-03, p22]; `` `n = ${n}` `` prints `n = 3` [test 2026-12-03, p17_interp]. `${n}`, `${i64var}`, `${n + 1}`, `${"str"}` work; the result works in `let s = ...` and `Console.println(s)`; `\${` prints a literal `${` [test 2026-12-01; test 2026-12-03, p7b].
- `"a" + "b"` concatenates, `==` compares contents. Casts `x as T`, `sizeof(T)`. No heterogeneous arrays.

## 4. Statements
`let x: int = 5;` `let y = 5;` (reassign keeps type). Ops: `+ - * / %` `== != < <= > >=` `&& || !` `& | ^ << >> ~` `?:` `+= -= *= /= %= |= &= ^= <<= >>= ++ --` `&x` `p.field` (**no `->`**) `p[i]`. Unary minus works (`-1`, `-b`, `3 - -4`); compound ops work on variables, array elements and struct fields; ints are truthy (`if (n)`, `!n`, `c ? a : b`, `n && m`) [test 2026-12-01].
**Precedence, high to low** (compiler fix 2026-12-01; `p1_ints.os` prec tests pass; table probe-confirmed [test 2026-12-03, p17, t11]: `1+2<<3`, `1|6^3&2`, `4|1<<2`, `(x&4)==4`, `a|b<<8`, and `(4 & 1 == 1)`): unary / `as`, `* / %`, `+ -`, `<< >>`, `&`, `^`, `|`, comparisons, `&&`, `||`, `??`, `?:`; all left-associative. Same as C **except** bitwise ops bind tighter than comparisons (`x & m == 0` is `(x & m) == 0`, as in Rust). Before the fix `* / % & | ^ << >>` shared one level (`1 + 2 << 3` = 17, `1 | 6 ^ 3 & 2` = 0), so old unparenthesised mixes change meaning on a rebuilt engine. Casting a logical expression works for bool and for int operands: `(true || false && false) as i64`, `(1 && 1) as i64` [test 2026-12-03, t10a, t10b].
`if/else while for(let i: int = 0; i < n; i = i + 1) do{}while switch/case/default break continue return`. `const N: int = 5;`
**Unsupported**: `for (n in list)`, ranges `0..3`, `match`, `try/catch` (tokens exist, not implemented: compile error [test 2026-12-03, p14]; use `bool` returns + `db.error()`). Switch on `int`, `i64` and `u8` with const (incl. hex up to 0x80010000) case labels and `break` works; stacked empty labels `case 3: case 4:` work; **no fall-through** (`case 1: r=r+1; case 2: r=r+10; break;` with x=1 gives 1, not 11); switch on an enum value works with qualified case labels and `default` [test 2026-12-03, `p20_enum_switch.os`, t02a]; `switch (o as int)` with enum case labels works [test 2026-12-03, t02b]; switch with const labels works [test 2026-12-03, t02d]; bare `case Run:` labels [?] (needs confirmation: bare enum case labels; t02a passes but its label form was not recorded). Switch on `char*` [?]. `const NAME: int = 0x80;` works as case labels and in bit expressions; `defer` runs after the body; a global `let D: SomeStruct;` default-constructs and its fields are assignable [test 2026-12-01].
Keywords are lowercase and case-sensitive: `FN`, `FZ`, `FH`, `FC` are valid names [author, fixed; the compiler once rejected `FN` because it matched `fn` case-insensitively].

## 5. Functions
```
function add(a: int, b: int) => int { return a + b; }
function f(a: char*, n: int = 2) => void { }       // default args; no `=> R` means void
let twice = function(x: int) => int { return x * 2; };   // lambda
function id<T>(v: T) => T { return v; }                  // call as id(x) (inferred) or id<i32>(x) (explicit) [test]
function pick<T>(a: T, b: T) => T { return a; }          // pick(a64, 5) -> T = i64 [test]
function first<T>(p: T*) => T { return p[0]; }           // first(&a64) -> T = i64 [test]
function add<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }  // eagerly emits add_i32, add_i64, add_f32
extern "C" fn printf(fmt: char*, ...) => int;
intrinsic fn rsqrt(x: f32) => f32 { }
```
- **Generic inference [test]**: a bare `f(x, y)` binds the type parameters from the arguments (works in `let r = f(..)`, nested arguments and statements; instances are created lazily). Rules:
  - Typed variables bind their declared type (`i8` variable stays `i8`); `T*` binds from `&x` / pointer args; `T[N]` decays; string literals bind `char*`.
  - A **bare numeric literal** defaults to `int` / `double` and never overrides a type another argument fixed: `pick(a64, 5)` and `pick(5, a64)` are both `i64`; `size_of(5)` is `i32`, `size_of(1.5)` is `f64`.
  - Two different types for one `T` (`pick(x32, y64)`) is a compile error: `Cannot infer the type arguments of 'pick': 'T' would be both Int32 and Int64`. Fix: cast one argument or write `pick<i64>(..)`.
  - A type parameter that no argument mentions (e.g. only in the return type) cannot be inferred: write `f<T>(..)`.
  - Positional arguments only; a call with named arguments is not inferred. Method calls (`obj.m(..)`) are not inferred.
  - Explicit `f<i32>(x)` always works and is the safe form when inference is in doubt.
- `<T extends ...>` goes **after** the function name. Multiple constrained params = cartesian product. If any param is unconstrained, constraints aren't enforced and instantiation is lazy.
- Named args: `f(name: "x", count: 3)`; no positional after named; variadics can't be named.
- Overloads: by param types [Call.cpp]. Tier 0 exact (canonical spelling: `int`≡`i32`, `int64`≡`i64`) > 1 compatible (widening, decay, nullptr, T→T?) > 2 coerced. Ties: caller's own module, then first-registered. A typed variable/const (`let n: int`) matches `int` exactly, so `show(int)` vs `show(i64)` works for typed args; only a **bare literal** (`show(5)`, type `i8`) ties both at tier 1. Ranking is skipped when any named argument is used. No return-type-only overloads [?].
- Function pointers: pass by name (target `fn` type picks the overload); call via `arr[i](v)`, `p.fn(v)`, `(*fp)(v)`. Fn-pointer tables work as global and local, as a struct field, and in paren form [test 2026-12-03, t06a–t06d]. **Module-qualified fn as HTTP handler fails: use a local wrapper.**
- Varargs: only extern C. Extra arguments to a user-defined variadic are a compile error [from `CallStatement.cpp`, not run]; pass a `List<T>`.
- `T&` params: `f(b)` works [test 2026-12-03, `p9_ref_arg.os`]; also `f(&b)` for a `T&` param, `T*` params, and writes through `T&` [test 2026-12-03, t05a–t05d].

## 6. Structs / classes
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
- Struct literals: `Pt { x: 1, y: 2 }`, `Pt { 1, 2 }`, `Pt(1, 2)`/`new Pt(1,2)`. With a constructor, args go to it; without, they init fields. Unset fields keep defaults.
- Default ctor/dtor auto-inserted independently. Dtors run on all exits (return/break/continue), reverse order, members after owner; `List<T>` destroys elements.
- Returning a local by value = move. Copying a struct that has a dtor needs `constructor(o: Buf&)`, else pass a pointer.
- `defer stmt;` runs at scope exit, LIFO. `arena a { let s: Str.String(a); let n: Res* = new(a) Res("x"); }` frees at block end.
- Raw: `CMem.malloc(sizeof(T)) as T*` (defaults don't run), `CMem.free(p as void*)`.
- `struct` members default **public**; `class` defaults **private**. Generic: `struct Box<T>`, `class Box<T> : Parent<T>`.
- Modifiers parse on fields/methods (not ctor/dtor): `public private protected static const constexpr mutable thread_local extern virtual override final inline noexcept explicit = delete = default`. Enforcement [?] (assume not enforced). Inheritance `: public Base` parses; the access qualifier is discarded, inherited behavior [?].
- Generic methods/ops: `name<F>(v: T, x: F) => F`, `X<int> can + (o: X<int>*) => X<int> {}`.

## 7. Operator overloading [demo]
`can <op> (params) => ret { }`, inside the struct or free-form (`Num can * (o: Num*) => int {}`; on generics spell `T` as declared).
Ops: `+ - * / %` `== != < > <= >=` `& | ^ << >>` `! ~` `++ --` `+= -= *= /= %=` `[]` `[]=`. `!=` derived from `==`. Unary vs binary = param count.
Pass operands as pointers: `a + &b`. `can [] (i: int)`, `can []= (i: int, v: int)` (`a[i] += v` works).

## 8. Enums
`enum Color { Red, Green }`, `enum class State { Idle }`. Qualify members (`Mode.Run`). Bare member names of a plain `enum` (not `enum class`) resolve and evaluate: `let x: int = Run;` [test 2026-12-03, p5b] (earlier: "could not be resolved" [test 2026-12-01]). If another symbol already has the name, the bare name is not exposed; qualify it. Two plain enums sharing a member name [?] (untested; Patch 1 skips the second). `switch` on an enum works [test 2026-12-03, `p20`]. Enum `==` and `!=`, `Op.Mul as int` and an explicit value (`Code.B`) work; `switch (o as int)` with enum labels and const labels work [test 2026-12-03, t02a–t02d]. An enum works as a function parameter type (`f(o: Op)`, `switch (o)`, `o == Op.Add`, `let o: Op = Op.Add`) [test 2026-12-03, `p5_enum.os`, 4/4]; an enum type is an alias of its int32. Enumerator values must be integer literals (`A = 5`; `1 << 2` or `-1` give "Enum values must be compile-time integers"); auto-increment continues from the last explicit value. Enumerators are int32. Methods [?].

## 9. Strings
```
module Str = import "standard/1/String.os";   let s: Str.String;
s.append("abc"); s.appendChar(c); s.appendInt(n); s.appendString(&o); s.appendN(p, len);
s.cstr(); s.len; s.set("x"); s.clear(); s.truncate(n); s.startsWith(..); s.endsWith(..); s.equalsC(..); s.free();
```
`s += "x"`, `s == "x"`, `s[i]` work. `StrView` (`standard/1/StrView.os`, no alloc): `SV.view(cstr)`, `.slice(a,b)`, `.trim()`, `.indexOf(..)`, `==`, `[]`.
`res.html/text/json(char*)` copy their arg: pass `s.cstr()`, then free your own String.

## 10. extern (FFI)
```
extern "C" fn _stricmp(a: char*, b: char*) => int;         // "C"/"C++" = linkage, not a lib
extern "libc.so" fn strlen(s: char*) => u64;
extern "libc.so" let errno: int;   extern "libc.so" const EOF: int = -1;
extern "kernel32.dll" { fn Sleep(ms: u32) => void; const MAX_PATH: int = 260; }   // ';' optional
extern "windows.h", "user32.dll" { }                       // header import: prototypes from .h, link the given lib; body ignored
```
Lib suffix: `.dll` Windows, `.so` Linux, `.dylib` macOS, `.a/.lib` static, none = platform heuristic. Header suffixes: `.h .hpp .hxx .h++ .hh .inl .ipp`.

## 10b. Console (`module Console = import "standard/1/Console.os"`)
```
Console.println(x)    // overloads: char*, i64, f64, bool, Str.String*   (pass &s for a String)
Console.print(char*)  Console.log(char* | i32 | f32)  Console.info/warn/error(char*)   // warn+error go to STDERR; tags [info] [warn] [error]
Console.printString / printlnString / infoString / warnString / errorString (s: Str.String*)
Console.readLine(out: Str.String*) => bool     // one line from stdin, newline stripped; false = EOF/fail
Console.flush()  Console.clear()  Console.setColor(on: bool)  Console.out() / err() => void*  // C FILE* for CFile/printf
```
No string formatting: build text with backtick interpolation or `Str.String`.

## 11. Library usage notes (APIs: ask the user, see §12b)
Signatures are NOT listed here. Behaviour that `--doc-show` can't tell you:
- Import pattern: `module X = import "standard/1/<File>.os";` then `X.Type`, `X.fn()`. Method-style calls on structs (`db.open(..)`, `srv.get(..)`).
- **HttpServer**: handler signature `fn(req: HS.Request*, res: HS.Response*) => void`, must be a local function. Register `serveStatic("/", dir)` LAST (catch-all GET /*). `listen(port)` blocks and returns false on bind failure: always check. One thread per connection, so guard shared globals with a Mutex. `res.html/text/json` take `char*` and copy it. Paths relative to launch dir.
- **Sqlite**: always `?` binds (1-based; columns 0-based), never build SQL from user text. `step()` returns `Sql.ROW`(100)/`Sql.DONE`(101)/error: check on writes. `colText` is valid only until next `step/reset/finalize`: copy it. Wrap a request's DB work in `db.lock()`/`db.unlock()`. Money = integer cents.
- **List<T>**: `free()` releases the buffer, not element contents.
- **Thread**: entry must be `fn(void*) => u32` (local function). `Mutex` needs `init()` before use and `free()` after.
- **Fs / String**: out-params are pointers (`&out`). Caller frees any `Str.String` it receives.

## 12. std.os modules (all work; import path `standard/1/<File>.os`)
- T0 raw C (`standard/1/c/*.os`): CMem CString CFile CConsole CMath CTime COs CStdioExtra CThread CNet CDl CGlfw CVulkan COpenGL COpenAL CCurl CSqlite CSsl CZlib CFfmpeg CImage CFont (file names can differ: `Canvas.os` imports `c/mem.os`, `c/glfw.os`, `c/opengl.os`, `c/vulkan.os`, `c/svg.os`)
- T1: Core Mem String StringView(StrView.os) Math Random Time Arena
- T2: List Collections Map Set Queue Stack Deque PriorityQueue Algo Iter
- T3: Text Regex Json Csv Toml Yaml Xml Binary
- T4: Console IO Sys Path Fs Process Log Cli
- T5: Thread Channel Tasks(Async.os) Net Http HttpServer Ws Tls
- T6: Crypto Compress Db Uuid DateTime Config
- T7: Window Input OpenGL Vk(Vulkan.os) Canvas Image Font Audio Video Gui
- T8: Ffi Reflect Test Bench Debug

Not yet: traits (untested), smart pointer library types, for-in, ranges.

## 12b. Running and discovering APIs
Engine: `.\bin\Release-windows-x86_64\Osengine.exe` (below: `os`). Run from the project root; paths are relative to the launch folder (a leading `/` means the drive root, not the project).
```
os file.os                      // run (JIT is the default)      os - < file.os    // read source from stdin
os file.os --watch              // restart on change (also watches imports); use for servers. --watch-interval <ms>, --watch-no-clear
os file.os --make -o out.exe    // AOT build.  --dry = compile only.  --entry <fn>.  -O 0..3.  --target windows|linux|macos|android|ios|wasm|uefi
os file.os --target uefi --make -o out.efi --run   // freestanding UEFI app, then boot it in QEMU (§12e)
os a.os b.os                    // extra files are processed too
os --help | --version | --list-targets
```
- Options go BEFORE the `.os` file; everything after the file is passed to the script.
- Parse errors stop everything ("nothing was compiled or executed"). Errors are descriptive: ask the user to paste the full message.
- Misspelled options get a "Did you mean" hint.

Docs tools (all exit after printing; `<module>` may be written like an import, `std/Console`, or as a path):
```
os --doc-show standard/1/Console.os [--kind method]          // everything in ONE file: signature, summary, line
os --doc-search standard/1/std.os mutex [--kind k] [--limit n]  // <ROOT file> then <query>: searches the whole library
os --doc-list standard/1/std.os [--kind function] [-o -]     // one-line-per-item index of the library
os --doc <module|file> [-o f.md] [--html]    os --doc-all standard/1/std.os [--split] [--html] [-o out]
```
- `--kind`: module function method struct class enum field constant variable type(=struct/class/enum) member(=method/field). `--all` widens output [?].
- Files without `///` comments print bare declarations; files with them also show a summary (Console does).
- Signatures may use the file's module aliases (`L.List`, `Str.String`). Paths are case-insensitive on Windows.
- **For the AI:** for any module not documented here, ask for `--doc-show standard/1/<File>.os`. To check a name exists, ask for `--doc-search standard/1/std.os <name>`.

## 12c. Dumping APIs to a text file
From the project root (PowerShell; script not yet run). `$mods` takes subpaths too, e.g. `'Canvas/Types'`.
```
$os = ".\bin\Release-windows-x86_64\Osengine.exe"
$mods = 'IO','Time'
$mods | ForEach-Object {
  "===== $_ ====="
  & $os --doc-show "standard/1/$_.os" *>&1
} | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' } | Set-Content -Encoding utf8 apis.txt
```
- Unknown module: `os --doc-search standard/1/std.os <name>`. Engine options: `os --help`.
- Check every block. `file not found` (labelled `parse error:`) = not dumped: list real names with `Get-ChildItem -Recurse -Filter *.os <library folder>`.
- `0 items` does not mean no API. Print the source (`Get-Content standard\1\<File>.os`); if it only has `include` lines (e.g. `Canvas.os`), dump those files.
- Dumps give signatures, not behaviour. For behaviour, send the function body (`:N` in the output is its line) or run a small probe.
- For the AI: send `apis.txt` and the full text of any error. Do not paste signatures into this guide.

## 12e. Bare-metal / UEFI (OS-dev) features
Tested on 2026-12-02 unless tagged [?]. Intended for kernels, firmware apps and drivers. x86 only where noted.

**Build and boot.** `os --target uefi --make -o out.efi file.os --run` builds a PE32+ EFI application (entry set with `--entry <fn>`, no C runtime, `/nodefaultlib`, no stack probes), writes `<folder of file.os>/esp/EFI/BOOT/BOOTX64.EFI`, and with `--run` boots it in QEMU (auto-finds `C:\Program Files\qemu` and the edk2 firmware; override with `--qemu <exe>` and `--ovmf <file.fd>`). `--target uefi` defaults to `-O 0`. Needs `lld-link` (`--toolchain <folder>`, `$OMNISCRIPT_TOOLCHAIN/bin`, `<exe dir>/toolchain/bin`, `C:/Program Files/LLVM/bin`, or PATH). [test: boots in QEMU]
**A function nobody calls is not compiled**, so a test file that only defines something shows no errors. Always call what you test.

**Layout checks** [test]
```
offsetof(Idtr, base)                       // int, compile-time
static_assert(sizeof(Idtr) == 10, "Idtr must be 10 bytes");   // message optional
packed struct Idtr { limit: u16; base: u64; }                 // no padding: sizeof 10 (plain struct = 16)
```
`packed` is a contextual keyword (only when `struct` follows). Not supported: generic `packed struct Box<T>`. Unaligned field access works.

**Variable alignment** [?: written 2026-12-02, not yet built or tested]
```
let PAGE: u8[4096] align(4096);        // global
function f() => int { let buf: u8[64] align(64); buf[0] = 1; return buf[0] as int; }
```
`align(N)` goes after the type and before any `=`; N is a power of two from 1 to 65536 (anything else is a syntax error). `align` is a contextual word, not a keyword. It can only raise the alignment. It is recorded by variable NAME, so every variable with that name gets it (over-aligned, never mis-aligned). Not for struct fields or struct types.

**Serial and port I/O**: `include "standard/1/Serial.os";` gives `outb/inb/outw/inw/outl/inl`, `ioWait`, and a 16550 driver: `serialInit(COM1[, divisor])` (false = no UART), `serialWrite/serialWriteln(port, char*)`, `serialWriteByte`, `serialWriteHex(port, u64)`, `serialWriteDec(port, u64)`, `serialReadByte`, `serialTryRead(port, u8*)`. x86 and privileged code only (use `--target uefi`); `docs/examples/serial_hello.os` is the smoke test [?: not yet run].

**Volatile** [?: compiles; `load volatile` / `store volatile` not yet checked in `--emit-ir -O 2`]
`volatile let x: u32 = 0;`  `let p: volatile u32* = ...;` (loads/stores through it are volatile)  intrinsics `volatile_load_u8/u16/u32/u64(p)` and `volatile_store_u8/..(p, v)`.

**Interrupt and naked functions** (x86 only) [?: compiles; `x86_intrcc` / `naked` not yet checked in IR]
```
interrupt function isr(frame: void*) { }            // x86_intrcc, byval frame, no red zone
interrupt function fault(frame: void*, code: u64) { }   // with an error code
naked function entry() { asm("hlt"); }
```
Attributes are tied to the function NAME: they apply to every overload of that name, and not to methods or generics. Taking an address (`isr as u64`) for an IDT entry is untested.

**Inline asm** [test: a1-a4, d1, n1-n4]. Intel syntax by default; `asm att(...)` selects AT&T (a literal `$` is written `$$`). On non-x86 targets AT&T is forced.
```
asm("cli");                                                         // statement, no operands
asm("out dx, al" : : "{al}"(val), "{dx}"(port));                    // template : outputs : inputs : clobbers
let v: u8 = asm("in al, dx" : "={al}"(u8) : "{dx}"(port));          // expression: the output carries its TYPE
asm att("movl $$5, %eax" : "={eax}"(int));
asm { code: "out dx, al"; in al: val; in dx: port; clobber memory; }   // structured block
let w: u64 = asm { code: "mov $0, cr3"; out r: u64; };
```
- Sections are `template : outputs : inputs : clobbers`; `::` is an empty section. **At most one output.** Both `let r: int = asm(..); return r;` and `return asm(..)` work.
- Block entries use a colon: `in dx: port;` `out al: u8;`. `in reg: expr` means `"{reg}"`, `out reg: type` means `"={reg}"`; a string instead of a register is a raw LLVM constraint (`"r"`, `"=&r"`). Clobbers are `memory`, `cc` or register names.
- Always has side effects and clobbers memory. Integer inputs are widened or truncated to the register width (zero-extended); pointers go to 64-bit registers. An unknown register, a struct input, a second output or a block without `code:` is a compile error.
- `asm` is a keyword only in the shapes `asm ( "..."`, `asm att|intel ( "..."` and `asm { code|in|out|clobber|dialect`; elsewhere it is an ordinary name.

**Compiler failures.** After a fatal error (target machine, linker, output file, module verification) the engine now prints one message and exits with code 1 instead of aborting with `terminate called after throwing an instance of 'std::runtime_error'` [?: code written, not yet rebuilt].

## 13. Quirks checklist
1. `[N]T` global with `char*` fields may fail: use a local. 2. Module-qualified fn as handler fails. 3. `try/catch` is unimplemented (compile error). 4. `Http.Response.finalUrl` leaks (small). 5. `listen` fails silently unless checked. 6. `nullptr` for `T*`, `null` for `T?`. 7. `new T(arg)` without a constructor inits fields. 8. `import "*.h"` = include. 9. `i8` literal truncation. 10. Block `module` last in file. 11. Prefer string import paths. 13. Bare-literal calls tie across `int`/`i64` overloads: type the argument. 14. User variadics are rejected. 15. Generic calls infer from arguments; conflicting types are a compile error, and a type parameter that no argument mentions needs `f<T>(..)`. 16. Postfix `T[N]` only. 17. `return` inside `while` / `for` / `do-while` bodies is accepted [author, 2026-11-29]. Use it directly (early exit from a search loop, `return i;` when found). The old flag + `break` workaround is no longer needed; existing code that uses it still works. If a return inside a loop fails to compile, report a minimal repro as a compiler bug.

20. [test 2026-12-02] Nothing is compiled unless it is called (see §12e); tests must call the code they check. In PowerShell test runners, "RemoteException" is just PowerShell wrapping stderr, not a crash.

19. Open gap [2026-12-03]: nested fn capture (`p8` / t04a: "Variable 'base' not found in scope"). Fixed and confirmed [test 2026-12-03]: bare enum names (p5b), enum as parameter (p5), fn-ptr array global (p14), global-init widening int→i64/f64 and from a u32 const (t01a–t01e), global init calling a function (t12), global-init order correct A/B/C in file order and in `main` (t13), file-level code with no `main` (t14), `main` args (t09). Fixed and confirmed [test 2026-12-03, `p4_init.os`]: `const TWICE: int = BASE * 2;` is 512 (was 0; a runtime-initialised global was emitted as an LLVM constant). A `const` initialised from another global works. Module-qualified fn as handler: still failing, not rerun. By design (not bugs): p1 `i64 | ((u8 as int) << 24)` is a 32-bit shift (write `(u as i64) << 24`); no switch fall-through (p16). Probes that print need `module Console = import "standard/1/Console.os";`.

18. Fixed in the compiler, no workaround needed: `T[N]`→`T*` decay, `int & literal` typing, case-insensitive keyword matching. If old code or notes use `&A[0]`, `FLAG_N` or int temporaries only for these reasons, they can go back to the plain form.

## 13b. Proven working [test]
`docs/examples/gb/gb.os` (Game Boy core) compiles and `test_gb.os` passes (loadRom, LD/LDH/ADD/CALL/RET, serial capture, frame loop reaching VBlank). Constructs it relies on:
- Global fixed storage `let ROM: u8[2097152];` (no initializer; globals are zero-initialised [test 2026-12-01]) and a global `let HEXD: char* = "...";`.
- One struct with ~70 scalar fields (defaults) and ~70 methods, calling each other as `this.m(..)`; `let gb: Mod.GameBoy;` default-constructs it from another file.
- `switch (int)` with hex cases + `break`; ternary inside bit expressions; `x as u8`; `!(a && b)`; `~`; `i64` field; `char*` `==`; flag variable plus `break`-free `while` (written before returns in loops were accepted; plain `return` in a loop is fine now, see §13 item 17).
- Module import of a sibling file from the test file, run from the project root (file under `docs/examples/gb/`). Whether `import "gb.os"` resolves from the launch dir or from the importing file was not recorded: if it fails, use the project-root path.

round3 and the syntax_probe suite are green apart from the by-design failures listed in §13 item 19 and the nested-capture gap [test 2026-12-03].

## 14. Open probes [?]
Prefix `[N]T` (`--doc-show` prints library array fields as `[512]u8`; t06a/t06b are named prefix, source not inspected: confirm before changing §3's "postfix only"); plain `import` inside module body; return-only overloads; modifier enforcement (`private` access error, `static`, `virtual`, `= delete`); constrained `add(5,6)` (inference through `T extends ...`; unconstrained inference is confirmed working); leading `<Number extends ...>` form (parser expects it after the name); backtick result type; two plain enums sharing a member name (Patch 1 skips the second; untested); bare enum case labels (needs confirmation).

Bare-metal [?]: `volatile` IR output; `interrupt`/`naked` IR and `isr as u64`; plain `u32*` passed to a `volatile u32*` parameter; `align(N)` (build, IR, parser edge cases); `Serial.os` on QEMU; `packed` generics; interrupt/naked on overloads, methods and generics.