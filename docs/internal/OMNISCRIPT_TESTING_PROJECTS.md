<!-- docs/internal/OMNISCRIPT_TESTING_PROJECTS.md -->
# OmniScript testing projects: write real code, find the gaps

The fastest way to find language gaps is to write the programs people actually write, by hand, without helper tricks. Each project below lists what it exercises and the questions to ask while writing it. When something feels awkward, missing or surprising, that is a gap: log it (see the end).

Work in order. Do not skip ahead when a project fails; the failure is the result.

Rule of thumb: if you wanted to write something and had to stop and think "how do I do that here?", write that down even if you found a workaround.

---

## Level 1: Beginner (basics, standard library, first impressions)

These should feel effortless. Any friction here matters most, because every new user hits it first.

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 1 | **Hello, name** (ask a name, greet) | Console input/output, `char*`/String, `main` | `Console.input` returns a `String`: can you greet with `"Hello " + name` and `` `Hello ${name}` `` without `.cstr()` or a buffer? (Worked on 2026-12-10.) Does input end cleanly with Ctrl+Z / Ctrl+D? |
| 2 | **Calculator** (read two numbers and an operator) | parsing text to numbers, `switch`/`match`, `int`/`f64` | Does `Console.readInt/readDouble/readChar` make parsing unnecessary? What if the user types `abc` or hits Ctrl+Z? Is `readInt` in a `while` loop safe when input ends? |
| 3 | **Guess the number** | loops, random, comparisons, `break` | Is there a random number API? Seeding? Time? |
| 4 | **FizzBuzz and times tables** | `for`, ranges, `%`, formatting | Are ranges, `for-in` and string building comfortable? Backtick templates? |
| 5 | **Temperature / unit converter** | `f32`/`f64`, functions, casts | Float printing: precision control? Rounding functions? |
| 6 | **Word counter** (read a text file) | `Fs`, strings, split/trim, `List<T>` | Reading a whole file, splitting on whitespace, case-folding. Who frees what? |
| 7 | **To-do list in a file** | structs, arrays/`List<T>`, file write, enums | Saving and loading your own structs. Any serialization help? |
| 8 | **Tic-tac-toe in the console** | 2D arrays, functions, game loop | 2D fixed arrays, passing arrays to functions, printing boards |
| 9 | **Simple bank account** | `class`, methods, `public`/`private`, constructors | Defaults, `this`, destructors, copying a class value |
| 10 | **Temperature log statistics** (min, max, mean, median) | arrays, sorting, generics | Is there a sort? Comparator closures? |

Beginner checklist (tick as you hit them):

- [ ] Read a line from the keyboard
- [ ] Read a number with `readInt` / `readDouble` without writing any parsing code
- [ ] Join text with a string variable, with a number and with a char, in one expression
- [ ] Type bad input (`abc`, blank line, Ctrl+Z) and the program still behaves
- [ ] Make one typing mistake and get ONE clear error, not dozens
- [ ] Convert text to a number and back, with error handling
- [ ] Format a float with a fixed number of decimals
- [ ] Get the current time and a random number
- [ ] Read and write a text file
- [ ] Split a string, trim, find, replace, compare, change case
- [ ] Sort an array or list
- [ ] Print a struct or enum value in a readable way
- [ ] Every compile error you caused was understandable (note the confusing ones)

---

## Level 2: Intermediate (real structure, libraries, FFI, packages)

These test how the language holds together across files and types.

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 11 | **Multi-file project** (`main.os` + `utils.os` + a subfolder) | `import`, `module X = import`, `include`, paths | Imports from a subfolder, a module importing another module, name clashes (P4, P5) |
| 12 | **Stack, queue and linked list** (your own generic types) | generics, pointers, `defer`, destructors | Generic structs, generic functions across modules, memory freed correctly? |
| 13 | **Hash map from scratch** | generics, hashing strings, operator overloading? | Can you write a generic `Map<K, V>`? Which constraints can you express? |
| 14 | **JSON parser and printer** | recursive structs/enums, `match`, strings, errors | Tagged unions, recursion, error returns (`try/catch` vs result values) |
| 15 | **INI/CSV reader** into structs | file I/O, parsing, `List<T>`, conversions | Conversions between types (the `can as` area): which ones are missing? |
| 16 | **Text-adventure state machine** | enums, `match` exhaustiveness, interfaces | Enum with data? Exhaustive `match` messages? |
| 17 | **Shapes with interfaces** (`area()`, `draw()`) | interfaces, `can as`, upcasts/downcasts | Interface inheritance, generic interfaces, default bodies are known to be missing (§7): how painful? |
| 18 | **SQLite notes app** | `Sqlite`, `?` binds, structs from rows | Row to struct mapping, copying `colText`, error handling on `step()` |
| 19 | **HTTP client: fetch and print a URL** | `Http`/`libcurl` module | Status, headers, redirects, timeouts, response body freeing |
| 20 | **Tiny web server** (routes, JSON, static files) | `HttpServer`, closures/local handlers, `--watch` | Query/path params, JSON body, handler as a closure, graceful errors |
| 21 | **Wrap a small C library** by header (zlib, a math lib, a single-header lib) | `extern "x.h", "x.dll" { }` | Macros, enums, struct returns, callbacks, out-pointers, strings |
| 22 | **Command-line tool** (`mytool --flag value file`) | `main(argc, argv)`, parsing, exit codes | Arg parsing helper? Exit code from `main` under JIT vs AOT |
| 23 | **Your first package**: a `--lib` published to GitHub, used from another project | `os pkg init --lib`, `publish`, `os i`, `omni.lock.json` | Clean-machine run, version update, `--locked`, name clash with `"owner/repo"` (P26) |
| 24 | **Closures workout**: counters, callbacks, `map`/`filter` helpers | `closure(T) => R`, capture by reference | Escaping closures are not allowed: how often do you hit that? |
| 25 | **Text-mode game** (snake or Tetris with the TUI module) | TUI, timing, input, `List<T>` | Non-blocking key input, frame timing, clearing the screen |

Intermediate checklist:

- [ ] A project spread over 3+ files, one in a subfolder
- [ ] A generic container used from two different files
- [ ] A bug caused by something you could not see (memory, ownership) and how you found it
- [ ] An error message that told you the wrong file or line
- [ ] A C library wrapped without retyping any prototypes
- [ ] AOT build of a project that works under the JIT, same output both ways

---

## Level 3: Advanced (performance, concurrency, systems, targets)

These find the deep gaps: codegen, ABI, threading and platform behaviour.

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 26 | **Benchmark set** (nbody, fannkuch, spectral, binary trees, fib, mandelbrot) | AOT/JIT speed, `-O 0..3`, memory | Record the setup with every number; compare against C |
| 27 | **Multithreaded job queue** (worker pool, results back) | `Thread`, `Mutex`, `List<T>`, `try` in threads | Data races, thread-local data, `try` in threads (P18) |
| 28 | **Chat server** (many TCP clients) | sockets, threads or event loop, strings | Partial reads, buffers, disconnect handling |
| 29 | **Memory allocator or arena demo** | `arena`, `defer`, raw pointers, `packed`/`align` | Leak detection, alignment, pointer-to-local escape (known gap) |
| 30 | **Interpreter for a tiny language** (lexer, parser, VM) | enums, recursion, `match`, strings, generics | The program that most resembles "a real compiler project" |
| 31 | **Emulator or VM** (CHIP-8 or similar; you already have a Game Boy core) | big structs, bit ops, `u8`/`u16` arithmetic, tables | Narrowing and wraparound (known warnings), `switch` on hex cases |
| 32 | **Image tool** (read, resize, write PNG/JPEG via stb) | FFI to stb, byte buffers, loops | Pointer arithmetic outside `safe`, performance of tight loops |
| 33 | **Window with Canvas** (draw shapes, handle mouse and keys) | Canvas/Ui/GLFW modules, callbacks | Callbacks into OmniScript from C, event loop shape |
| 34 | **Vulkan triangle / OpenGL spinning cube** | `CVulkan`/`COpenGL`, shaders (shaderc), structs by value | Huge struct initialisation, ABI of struct passing, `[bug]`s |
| 35 | **Audio player** (OpenAL or miniaudio) | `COpenAL`, buffers, streaming | Callbacks from audio threads |
| 36 | **Cross-compile**: the same program to windows, linux, wasm | `--target`, AOT, `--list-targets` | Which stdlib modules fail on which target; platform-specific symbols |
| 37 | **UEFI hello and a framebuffer demo** | `--target uefi`, inline `asm`, `volatile`, `interrupt` | Freestanding rules, no stdlib, QEMU run |
| 38 | **`safe` torture test** | `safe` functions/blocks, constant index, pointer rules | Write the unsafe thing in five different spellings; does `safe` catch each? (never claim "memory safe") |
| 39 | **Port a known program** (e.g. a small C program, 300+ lines) | C-like semantics, headers, macros | Translation friction: what C idiom has no direct equivalent? |
| 40 | **Self-hosting experiment**: a formatter or doc tool written in OmniScript | strings, files, recursion, big programs | Compile times, big-file behaviour, import caching, the editor tooling on a large codebase |

Advanced checklist:

- [ ] A race condition you triggered on purpose and what the tools told you
- [ ] A crash that gave no source line (note the exact output)
- [ ] A cross-platform program that behaves differently on two targets
- [ ] A 2000-line program: compile time, editor responsiveness, debugger
- [ ] Anything where the JIT result and the AOT result differ

---

## More projects (batch 2)

Numbering continues. Same rules: write by hand, log every stumble.

### More beginner (41-55)

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 41 | **Greeter v2**: ask name and age, print a sentence | input, number parsing, templates | Does "read text, build a sentence" take 3 lines (`input`, `readInt`, one `"..." + x + "..."` or template)? Does a number join the text (`"age: " + age`)? |
| 42 | **Rock, paper, scissors** | enums, random, `match` | Enum to text, random in a range, replay loop |
| 43 | **Multiplication quiz with a score** | loops, random, counters | Timing, reading numbers repeatedly, bad input |
| 44 | **Palindrome / anagram checker** | strings, indexing, sorting chars | `s[i]`, reversing, lowercasing, comparing |
| 45 | **Vowel and letter frequency counter** | arrays as counters, `char` arithmetic | `char` to `int` conversions, printing a histogram |
| 46 | **Prime sieve and prime factors** | arrays, loops, `u64` | Big numbers, overflow, `u64` printing |
| 47 | **Fibonacci three ways** (recursive, loop, memoised) | recursion, arrays, `u64` | Stack depth, speed, overflow behaviour |
| 48 | **Roman numerals both ways** | tables, strings, loops | String building, lookup tables of structs |
| 49 | **Caesar and Vigenere cipher** | `char`, `%`, strings, in-place edits | Mutating strings, ASCII vs UTF-8 |
| 50 | **Binary / hex / decimal converter** | bit ops, parsing, formatting | Printing hex and binary, parsing with a base |
| 51 | **Hangman** | arrays, strings, file of words | Loading a word list, random pick, masking |
| 52 | **Number base calculator with history** | `List<T>`, strings, structs | A growing list of results, printing a table |
| 53 | **Mad Libs** (fill blanks in a template) | templates, string building | Many inputs into one output, buffer limits (512-byte template buffers) |
| 54 | **Contacts docs/compiler/api in memory** | structs, `List<T>`, search | Find by name, delete, sort by field |
| 55 | **Date helper** (days between two dates, weekday) | integer math, structs, validation | Is there a date/time API? Leap years, negative results |

### More intermediate (56-72)

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 56 | **Matrix library** (add, multiply, transpose, determinant) | generics or `f64`, 2D data, operator overloading | Can `a * b` work on your own types? Memory for matrices |
| 57 | **Big integer** (add, multiply, print 100!) | arrays, carries, `u32`/`u64` | Fixed-width arithmetic, overflow, performance |
| 58 | **Expression evaluator** (`1 + 2 * (3 - 4)`) | tokenizer, recursion, enums, stacks | Parsing numbers from text, error reporting |
| 59 | **Markdown to HTML converter** | strings, line splitting, state, files | String-heavy code ergonomics, buffer ownership |
| 60 | **Log file analyser** (count by level, top N errors) | file reading, split, map, sort | Hash maps, sorting by a key, big files (100 MB) |
| 61 | **Priority queue and Dijkstra** | generics, heaps, arrays, structs | Generic heap with a comparator closure |
| 62 | **Maze generator and solver** | 2D arrays, recursion, BFS/DFS, random | Stack depth, printing grids |
| 63 | **Game of Life** (console, then Canvas) | arrays, loops, timing | Double buffering, screen clearing, frame pacing |
| 64 | **Text diff tool** (LCS) | 2D tables, strings, files | Memory for big inputs, output formatting |
| 65 | **Regex-lite matcher** (`.`, `*`, `?`) | recursion, strings | Pointer-style string walking vs indexing |
| 66 | **Tokenizer + pretty-printer for OmniScript itself** | enums, strings, files | A real-world input that stresses everything |
| 67 | **Unit-test mini framework** (`assert`, `run_tests`) | function pointers, closures, `defer`, exit codes | How do you register tests? Exit code on failure under JIT vs AOT |
| 68 | **Argument parser library** (`--flag`, `--key value`, help text) | strings, `List<T>`, structs | Publish it as a package; use it from another project |
| 69 | **Config loader with defaults and validation** | structs, enums, errors | Error style: `try/catch` vs error return values |
| 70 | **Event system** (subscribe, emit) | closures, `List<T>`, interfaces | Storing closures in a list; closures cannot escape (guide) |
| 71 | **Observer / state machine with interfaces** | interfaces, `can as` | Missing interface features (inheritance, generics) in a real design |
| 72 | **REST API with SQLite** (CRUD, JSON in and out) | `HttpServer`, `Sqlite`, JSON, `--watch` | Whole-stack friction: request parsing, DB errors, JSON building |

### More advanced (73-88)

| # | Project | Exercises | Gap-hunting questions |
|---|---|---|---|
| 73 | **Ray tracer** (spheres, shadows, PPM output) | `f64` math, structs by value, loops, files | Speed vs C, struct copying cost, math library coverage |
| 74 | **Mandelbrot with threads** | `Thread`, `Mutex`, shared buffers | Speed-up with N threads, data sharing |
| 75 | **Lock-free or lock-based queue** | atomics (if any), `Mutex`, threads | Do atomics exist? Memory ordering |
| 76 | **Garbage collector toy** (mark and sweep) | pointers, structs, arenas | Pointer casts, `void*`, alignment |
| 77 | **Bytecode VM with a JIT-style dispatch** | `switch`, function-pointer tables, `u8` streams | Computed dispatch speed, big switches, table of function pointers |
| 78 | **Compiler for a toy language to C** | strings, recursion, files, big programs | Emitting text efficiently, symbol tables with maps |
| 79 | **Compress / decompress** (RLE, then Huffman or LZ77, then zlib via FFI) | bit manipulation, `u8` buffers, FFI | Bit-level code, buffers, FFI with out-parameters |
| 80 | **Hash functions** (CRC32, SHA-256, FNV) | `u32`/`u64` wrap, rotates, tables | Unsigned wraparound, shifts of exactly the word width, speed |
| 81 | **TCP/HTTP server from raw sockets** | `CNet`, threads, parsing | Partial reads, blocking, cleanup on exit |
| 82 | **Embedded-style code**: ring buffer + fixed arrays, no heap | `packed`, `align`, `volatile`, no stdlib | What compiles freestanding? |
| 83 | **UEFI shell tool** (print memory map or read a key) | `--target uefi`, `asm`, QEMU | Calling firmware tables, struct layouts |
| 84 | **WebAssembly build**: a function called from JavaScript | `--target wasm` | What runs in a browser? What fails to link? |
| 85 | **Audio synth** (sine/square, WAV file, then live output) | `f32` math, buffers, OpenAL/miniaudio | Real-time constraints, callback from C |
| 86 | **3D viewer** (OBJ loader, OpenGL, camera) | glad/OpenGL, matrices, files, shaders | Struct layouts matching GPU buffers |
| 87 | **Database engine toy** (B-tree on disk) | files, structs, `packed`, binary I/O | Seek/read/write APIs, endianness, big files |
| 88 | **Port a real open-source C program** (e.g. `cJSON`, `lua`-sized) | everything C-like | The best single predictor of "can people use this for real". Your `cJSON`/`lua` engine outputs are a start |

---

## Diagnostics tests: write the wrong code on purpose

New users meet your error messages before anything else, so test them like a feature.
For each case below, write the broken program, then rate the message:
**1** = tells me what to change, **2** = names the problem but not the fix, **3** = confusing or wrong.

| Mistake | Look for |
|---|---|
| Misspell a variable, function, type, module member | "Did you mean ..." suggestion? |
| Forget a semicolon, brace, or closing quote or backtick | Error points at the right line, not 40 lines later |
| Call a function with too many or too few arguments | Shows the expected signature |
| Wrong argument type (`int` where `char*` expected) | Says what it got and what it wanted, in OmniScript spelling (not `* Char`) |
| `"a" + name` (string concatenation) | Works for `Str.String`; if it fails, the error must name `Str.String` or a template, not `Int64` |
| `"n = " + 5`, `"x" + 1.5`, `"ok: " + true` | Works, or says to use a template; never a pointer cast error |
| `a + b + c` with three `String` variables (no literal) | Works or says why not; today `Cannot take a reference to expression: Call` |
| Call a function that is declared further down the file | Says "declare it above or add a prototype", not just `Callable 'b' not found` (no hoisting, §3) |
| Divide by a variable that is zero; index an array with a variable past the end; use a null pointer | Any message at all? Today: hardware trap with no text (about 6 s, exit `0xC0000094`), or silent wrong reads (§4) |
| Declare `let x: string = "Bo"` | Tells the beginner to use `char*` or `Str.String` |
| Use a variable before declaring it / use after scope end | Says "not declared" vs "not found" clearly |
| Missing return in a non-void function | Detected at all? |
| Wrong module path in `import`, or a missing file | Names the path that was tried |
| Import a package that is not installed | Suggests `os i ...` or `os pkg install` |
| Assign to a `const`, call a private method, access a private field | Says which rule was broken |
| Non-exhaustive `match` | Lists the missing cases |
| Divide by a literal zero, index out of range with a literal | Warning or error, and does `safe` change it? |
| Unterminated `/* */` comment, stray `}` at the end | Doesn't produce 30 follow-on errors |
| Infinite recursion | Crash with a useful message, or silent stack overflow? |
| One bad line causing many follow-on errors | Only the first error matters: how many extras appear? (the `Argument count mismatch` cascade is an example) |

Also test the **tools** with wrong input: `os` with no arguments, a missing file, a misspelled flag, a bad `--target`, `os pkg` with unknown commands.

---

## Beginner friction probes (B1-B12): 5-line programs

Each program is something a beginner writes in the first week. Write it, run it, record what happened next to "Expected". Items marked `[known]` already failed or are documented as sharp edges.

| # | Program | Expected | Why it limits beginners |
|---|---|---|---|
| B1 | `main` first, helper function below it, `main` calls the helper | Works, or a clear "declare above" message [known: `Callable 'b' not found`, §3] | Beginners put `main` first. Fix idea: hoist function declarations in a pre-pass |
| B2 | ``let a = `x${1}`;`` then build 9 more templates, then print `a` | `x1` [known footgun: overwritten after 8 templates, §4, §16] | Silent wrong output. Fix idea: a stored template becomes an owned `String` |
| B3 | A 600-character message built with a template | The whole text [known: cut at 512 bytes] | Same buffer, silent truncation |
| B4 | `let z = 0; Console.println(10 / z);` | A message with file and line [known: hardware trap, no text] | A crash with no explanation is the worst first impression |
| B5 | An array of 3, loop to 5 with a variable index | A bounds message, or at least a warning [known: silent reads/writes, §4] | Beginners overrun arrays constantly |
| B6 | One call with a wrong argument type, count the errors printed | 1 or 2 [known: 107 errors from three lines on 2026-12-10] | Follow-on errors bury the real one. Fix idea: do not report `Argument count mismatch` for an argument that already failed |
| B7 | Any type error; read the text | Types spelled as written in source (`char*`, `i64`) and no invented methods [known: `* Char`, `Int64`, ``value.to_* Char()``] | Messages must match what the beginner typed |
| B8 | `Console.readInt` in a loop, run with empty piped input (an empty `.txt` file as stdin) | Program ends [risk: `readInt` returns 0 forever if the loop waits for non-zero] | Hangs look like crashes |
| B9 | `import "utils.os";` from a file in a subfolder | Resolves next to the importing file [code: tries the launch folder first, then the importing file's folder and its parents, §3] | Beginners reorganise folders and imports break |
| B10 | `let x: string = "hi";` | Helpful message [known: fails; `string` is scaffolding, §4] | `string` is the first type beginners try |
| B11 | `let b: i8 = 200;` then print `b` | A warning with a caret [known: wraps to -56 with a warning] | Fine if the warning is clear; check the wording |
| B12 | `Console.println(someStruct)` and `Console.println(someEnum)` | A readable error or output | Beginners print everything they declare |

### Regression programs for the string and console work

Run each with the inputs shown; expected output is in the comments. R1 and the string cases of R2 passed in an author run on 2026-12-10; `"n = " + 5` is not run yet.

```
// R1 [test]: input "Davis"
module Console = import "standard/1/Console.os";
function main() {
    let name = Console.input("What is your name? ");
    Console.log("Hello " + name);        // Hello Davis
    Console.log(`Hello ${name}`);        // Hello Davis
    let c = name + "!";                  // String + text
    Console.log(c);                      // Davis!
}
```
```
// R2: inputs "x" then "y"
module Console = import "standard/1/Console.os";
function main() {
    let a = Console.input("First: ");
    let b = Console.input("Second: ");
    Console.log(a + b);                      // xy            (String + String, by value)
    Console.log("[" + a + "] [" + b + "]");  // [x] [y]       (chain with literals, one template)
    Console.log(`${a} and ${b}`);            // x and y       (two Strings in one template)
    Console.log("Hello " + a);               // Hello x
    Console.log("n = " + 5);                 // n = 5         (text + int)
}
```
Not supported or unprobed (expect an error, log the message): `char*` variable `+` a `String`, `a + b + c` of three Strings, `"x" + 1.5` and `"ok: " + true` (extend the template path if they fail).

## Standard library tour: one program per module

For every file in `standard/1/`, write one small program that uses its main functions. Use `os --doc-show standard/1/<File>.os` to find them. Then check each of these:

- Can I find the function I need from the docs alone?
- Does the name follow the same style as the other modules (`open`/`close`, `length`/`len`, `free` conventions)?
- Who owns the returned memory, and is it written down?
- Does every function that can fail tell me, and how (error code, `null`, throw)?
- Is there a missing "obvious" function (trim, join, replace, `startsWith`, `now`, `random`, `sleep`, `env`)?

Keep a table: **module | functions tried | missing | confusing | ownership unclear**. Gaps in the table become either new functions or doc fixes.

---

## Ecosystem projects: write libraries and publish them as packages

These test the package manager and double as the first things other people can use. Each should be a separate `--lib` published to GitHub, then used from a fresh project on a clean folder.

| Package idea | What it checks |
|---|---|
| `json` (parse, build, pretty-print) | A realistic library API; recursive types across a module boundary |
| `argparse` | Strings, `List<T>`, usage text |
| `test` (assert, runner, report) | Closures, function lists, exit codes |
| `datetime` (format, parse, add days) | Number formatting, structs |
| `csv` | Files, strings, quotes and escapes |
| `log` (levels, timestamps, files) | Globals, file handles, threading safety |
| `ini` / `toml` | Text parsing with errors that point at the line |
| `semver` (parse, compare, ranges) | Your own package manager uses this logic: compare with its behaviour |
| `uuid`, `base64`, `sha256` | Bit work, tables, speed |
| A **C library wrapper package** with `native/` binaries | `extern` paths inside a package, binaries, platform folders (win64/linux64) |

Per package, check: version bump and `os pkg update`, a breaking change (`publish major`), two packages with the same name (`"owner/repo"` imports), and `install --locked` in a fresh folder. A package that depends on another package will show how far "a package sees only its own direct dependencies" goes.

---

## Differential tests: compare answers, not just "it runs"

Pick any project above and run it in as many ways as you can, then compare:

- **JIT vs AOT** (`os file.os` vs `--make`): same output? same exit code?
- **`-O 0` vs `-O 3`**: any change in output (a sign of undefined behaviour or a codegen bug)?
- **Windows vs Linux** (WSL is enough): any difference?
- **Against C or another language** on the same input: numbers, rounding, overflow, sorting order.
- **Debug vs release** engine builds.
- **`--watch` restarts**: does state leak between runs?
- **Large inputs**: 10x, 100x the data. Does memory grow, does time stay linear?

Any difference you did not intend goes straight into the bug list with the repro. These are the highest-value finds, since they point at compiler defects rather than missing features.

---

## Cross-cutting probes (run these against every level)

Small "does this work" questions that expose gaps quickly. Write each as a 5-line program.

**Types and conversions** (the area where `string can as int` appeared)
- Conversions between every pair of: `int` types, `f32`/`f64`, `bool`, `char`, `char*`, `String`, enums, structs.
- Which ones are implicit, which need `as`, which need `can as`, which are errors? Make a table, find the holes.
- Number literals: hex, binary, underscores, suffixes, huge values, negatives.

**Strings**
- Unicode text (accents, emoji), length vs bytes, slicing, comparing, sorting, case, formatting with templates, escaping.

**Control flow and errors**
- `match` on ints, strings, enums, ranges; nested `try/catch`; `defer` order on early `return`; labelled `break`/`continue` if present.

**Functions**
- Overloads, default args, named args, recursion depth (stack size), function pointers vs closures, returning structs, many parameters.

**Memory**
- Structs by value vs pointer, arrays of structs, struct with arrays, copying classes, destructors on scope exit, double free.

**Modules and packages**
- Circular imports, same name in two modules, importing from a package and from a path in the same file, `include` order.

**Tooling**
- Hover, completion, rename and go-to-definition on each project above; do `--doc-show` and `--doc-search` give you what you needed?

---

## How to log a gap

Keep one running file (or an issue per gap). Use this template so every gap is reproducible:

```
Title:     <short name, e.g. "string can as int missing">
Project:   <which project / level you were writing>
Wanted:    <the code you wanted to write>
Got:       <exact error or wrong behaviour; paste the full engine output>
Workaround:<what you did instead, if anything>
Repro:     <smallest complete .os file that shows it>
Command:   <exact `os ...` command, JIT or AOT, build version>
Kind:      bug | missing feature | confusing error | docs gap | perf
Impact:    blocks beginners / annoying / rare
```

Then sort it:
- **Bug** (compiler does the wrong thing): add to `OMNISCRIPT_BUGS_AND_LIMITATIONS.md` as `BUG-nnn`.
- **Unverified behaviour** you can't yet explain: `OMNISCRIPT_OPEN_PROBES.md` as `P<n>`.
- **Missing feature**: decide to build, defer, or document as "not yet built" in the syntax guide (section 16).
- **Confusing error or docs gap**: fix the message or the guide. These are the cheapest wins and matter most for first impressions.

Review the log after every three or four projects. Patterns (for example "five gaps are all conversions") tell you what to build next.

---

## Suggested order for the first release

If you only do some of this before 0.1.0: projects **1, 2, 4, 6, 9, 11, 12, 15, 21, 22, 23, 41, 58, 67, 68** , the **diagnostics tests**, the **JIT vs AOT** comparison and the **string/number conversion** probe table, the **beginner friction probes B1-B12** and regression programs R1-R2. They cover what a newcomer does in their first week, and they hit the import, conversion and C-wrapping paths the guide marks as risky.