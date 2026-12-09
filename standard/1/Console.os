// standard/1/Console.os

//! Printing to the terminal and reading a line from it.
//!
//! Output goes to stdout (`print`, `println`, `log`, `info`) or stderr (`warn`, `error`).
//! Every function also has a `String` version (`printString`, `printlnString`, ...)
//! that takes a `Str.String*` instead of a `char*`.
//!
//! All text goes through `c/sink.os`, which the platform overlay replaces: on desktop it
//! writes to stdout/stderr, on Android it writes lines to logcat (`adb logcat -s omniscript`).
//!
//! ```
//! import "std/Console";
//!
//! Console.println("hello");
//! Console.warn("disk is almost full");
//!
//! let name = Console.input("name? ");   // prints the prompt, reads one line
//! Console.println(name.cstr());
//! name.free();
//! ```
//!
//! Formatted output: variadic forwarding is not possible yet. Build the text with
//! `String.append` / `appendInt` and print it with `printlnString`.

// ASSUMPTION: `Str.String` is how a type from an imported module is named.

module Str = import "standard/1/String.os";
module C = import "standard/1/c/console.os";
module Sink = import "standard/1/c/sink.os";

extern "C" fn snprintf(buf: char*, size: u64, fmt: char*, ...) => int;

let colorSet: bool = false;
let useColor: bool = true;

/// Turns the colored tags of `info`, `warn` and `error` on or off.
/// The default is on for desktop and off on Android.
function setColor(on: bool) => void { colorSet = true; useColor = on; }

function wantColor() => bool {
    if (colorSet) return useColor;
    return Sink.defaultColor;
}

/// The C `stdout` stream, for use with the raw C functions.
/// Not visible on Android (use `print` / `println` there).
function out() => void* { return C.stdout(); }

/// The C `stderr` stream, for use with the raw C functions.
function err() => void* { return C.stderr(); }

// ---- char* ----

/// Writes `s` to stdout without a trailing newline.
function print(s: char*) => void { Sink.sinkWrite(0, s); }

/// Writes `s` to stdout, followed by a newline.
///
/// ```
/// Console.println("hello");   // hello
/// ```
function println(s: char*) => void { Sink.sinkWrite(0, s); Sink.sinkWrite(0, "\n"); }

/// Prints an integer followed by a newline.
function println(v: i64) => void {
    let s: Str.String;
    s.appendInt(v);
    printlnString(&s);
    s.free();
}

/// Prints a floating-point number followed by a newline.
function println(v: f64) => void {
    let b: char[64];
    snprintf(b, 64, "%g", v);
    println(b);
}

/// Prints `true` or `false` followed by a newline.
function println(v: bool) => void {
    if (v) println("true"); else println("false");
}

/// Prints a `String` followed by a newline.
function println(v: Str.String*) => void { printlnString(v); }

// ---- print (no newline) for non-string values ----

/// Prints an integer without a trailing newline.
function print(v: i64) => void {
    let s: Str.String;
    s.appendInt(v);
    printString(&s);
    s.free();
}

/// Prints a floating-point number without a trailing newline.
function print(v: f64) => void {
    let b: char[64];
    snprintf(b, 64, "%g", v);
    print(b);
}

/// Prints `true` or `false` without a trailing newline.
function print(v: bool) => void {
    if (v) print("true"); else print("false");
}

/// Prints a `String` without a trailing newline.
function print(v: Str.String*) => void { printString(v); }

/// 32-bit and unsigned integers, so `Console.print(someInt)` needs no cast.
function print(v: i32) => void { print(v as i64); }
function print(v: u32) => void { print(v as i64); }
function print(v: u64) => void { print(v as i64); }

/// 32-bit float.
function print(v: f32) => void { print(v as f64); }

function log(v: i64) => void { println(v); }
function log(v: f64) => void { println(v); }
function log(v: bool) => void { println(v); }
function log(v: Str.String*) => void { println(v); }
/// Prints a C string followed by a newline.
function log(s: char*) => void { println(s); }

/// 32-bit and unsigned integers, so `Console.log(someInt)` and `Console.log(someU32)` need no cast.
function log(v: i32) => void { println(v as i64); }
function log(v: u32) => void { println(v as i64); }
function log(v: u64) => void { println(v as i64); }

/// 32-bit float.
function log(v: f32) => void { println(v as f64); }

/// Writes `s` as an informational line, starting with an `[info]` tag.
/// The tag is colored cyan when color is on (see `setColor`).
function info(s: char*) => void {
    if (wantColor()) Sink.sinkWrite(1, "\x1b[36m[info]\x1b[0m "); else Sink.sinkWrite(1, "[info] ");
    Sink.sinkWrite(1, s);
    Sink.sinkWrite(1, "\n");
}

/// Writes `s` to **stderr**, starting with a `[warn]` tag (yellow when color is on).
/// stdout is flushed first, so output from `println` and `warn` appears in the right order.
function warn(s: char*) => void {
    if (wantColor()) Sink.sinkWrite(2, "\x1b[33m[warn]\x1b[0m "); else Sink.sinkWrite(2, "[warn] ");
    Sink.sinkWrite(2, s);
    Sink.sinkWrite(2, "\n");
}

/// Writes `s` to **stderr**, starting with an `[error]` tag (red when color is on).
/// stdout is flushed first, so output from `println` and `error` appears in the right order.
function error(s: char*) => void {
    if (wantColor()) Sink.sinkWrite(3, "\x1b[31m[error]\x1b[0m "); else Sink.sinkWrite(3, "[error] ");
    Sink.sinkWrite(3, s);
    Sink.sinkWrite(3, "\n");
}

// ---- String* ----

/// Like `print`, but takes a `String`.
function printString(s: Str.String*) => void { print(s.cstr()); }

/// Like `println`, but takes a `String`.
function printlnString(s: Str.String*) => void { println(s.cstr()); }

/// Like `info`, but takes a `String`.
function infoString(s: Str.String*) => void { info(s.cstr()); }

/// Like `warn`, but takes a `String`.
function warnString(s: Str.String*) => void { warn(s.cstr()); }

/// Like `error`, but takes a `String`.
function errorString(s: Str.String*) => void { error(s.cstr()); }

/// Forces everything written to stdout so far to appear now.
/// On Android it sends any unfinished line to logcat.
function flush() => void { Sink.sinkFlush(); }

/// Reads one line from stdin into `out`, without the trailing `\n` or `\r\n`.
/// Anything already in `out` is cleared first.
/// Returns `false` when stdin is at end of file and nothing was read.
/// On Android there is no stdin, so this always returns `false`.
///
/// ```
/// let name: Str.String;
/// Console.print("name? ");
/// Console.flush();
/// if (Console.readLine(&name)) Console.println(name.cstr());
/// name.free();
/// ```
function readLine(out: Str.String*) => bool {
    out.clear();
    let gotAny: bool = false;
    let done: bool = false;
    while (!done) {
        let c: int = Sink.sinkReadChar();
        if (c < 0) {
            done = true;
        } else {
            gotAny = true;
            if (c == 10) done = true; else out.appendChar(c as char);
        }
    }
    if (!gotAny) return false;
    if (out.len > 0 && (out.data[out.len - 1] as int) == 13) out.truncate(out.len - 1);
    return true;
}

/// Prints `prompt`, flushes stdout so the prompt is visible before the program waits,
/// then reads one line into `out` exactly as `readLine` does.
/// Returns `false` at end of file with nothing read; use this form when you must tell
/// "no more input" apart from "the user typed an empty line".
///
/// ```
/// let answer: Str.String;
/// if (Console.input("continue? ", &answer)) Console.println(answer.cstr());
/// answer.free();
/// ```
function input(prompt: char*, out: Str.String*) => bool {
    print(prompt);
    flush();
    return readLine(out);
}

/// Prints `prompt`, reads one line and returns it as a new `String`
/// (without the trailing newline). At end of file the result is empty, which looks the
/// same as an empty line: use the two-argument `input` if that matters.
/// The caller frees the returned `String`.
///
/// ```
/// let name = Console.input("name? ");
/// Console.println(name.cstr());
/// name.free();
/// ```
function input(prompt: char*) => Str.String {
    let s: Str.String;
    input(prompt, &s);
    return s;
}

/// Like `input`, but the prompt is a `String`.
function inputString(prompt: Str.String*, out: Str.String*) => bool { return input(prompt.cstr(), out); }

/// Clears the terminal and moves the cursor to the top-left corner.
/// Uses ANSI escape codes, so Windows 10 or later needs virtual terminal mode enabled.
function clear() => void { Sink.sinkWrite(0, "\x1b[2J\x1b[H"); }
