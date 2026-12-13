// standard/1/Console.os

//! Printing to the terminal and reading from it.
//!
//! Output goes to stdout (`print`, `println`, `log`, `info`) or stderr (`warn`, `error`).
//! Every function also has a `String` version (`printString`, `printlnString`, ...)
//! that takes a `Str.String*` instead of a `char*`.
//!
//! All text goes through `c/sink.os`, which the platform overlay replaces: on desktop it
//! writes to stdout/stderr, on Android it writes lines to logcat (`adb logcat -s omniscript`).
//!
//! ## Printing
//!
//! ```
//! module Console = import "standard/1/Console.os";
//!
//! Console.println("hello");           // text
//! Console.println(42);                // any integer type
//! Console.println(3.5);               // numbers print with up to 10 digits: 3.5, 0.3333333333
//! Console.println(2.0 / 3.0, 2);      // exactly 2 decimals: 0.67
//! Console.println('A');               // a single char prints as a letter, not as 65
//! Console.println(true);              // true
//! Console.println();                  // empty line
//! ```
//!
//! ## Reading typed input (no parsing, no error handling needed)
//!
//! The `read...` functions print the prompt, wait for a line, and keep asking until the
//! user types something valid. If the input ends (Ctrl+Z / Ctrl+D, or piped input runs out)
//! they stop asking and return 0 (`readChar` returns a 0 char, `readYesNo` returns false).
//!
//! ```
//! let age: int    = Console.readInt("Age: ");
//! let pick: int   = Console.readInt("Choose 1-4: ", 1, 4);   // only accepts 1..4
//! let big: i64    = Console.readLong("Population: ");
//! let price: f64  = Console.readDouble("Price: ");
//! let op: char    = Console.readChar("Operator: ");          // first non-space character
//! let more: bool  = Console.readYesNo("Again? (y/n) ");      // y, yes, n, no in any case
//! Console.pause();                                           // "Press Enter to continue..."
//! ```
//!
//! ## Reading text
//!
//! ```
//! let name = Console.input("Name: ");     // prints the prompt, reads one line
//! Console.println(name.cstr());           // (or Console.println(&name))
//! // freed automatically at the end of the scope; name.free() is optional
//!
//! let line = Console.readLine();          // no prompt
//! ```
//!
//! When you need full control (for example to tell "typed 0" from "not a number"), read a
//! line yourself and parse it: `Console.input("n? ", &s); s.trim(); if (s.parseInt(&v)) { ... }`.
//!
//! Formatted output: variadic forwarding is not possible yet. Build the text with
//! a backtick template (`` `x = ${x}` ``, copy it if you keep it), `String.append` / `appendInt`,
//! and print it with `printlnString`.

// ASSUMPTION: `Str.String` is how a type from an imported module is named.

module Str = import "standard/1/String.os";
module C = import "standard/1/c/console.os";
module Sink = import "standard/1/c/sink.os";

extern "C" fn snprintf(buf: char*, size: u64, fmt: char*, ...) => int;

// ---- output switch and capture ----
// A normal app prints nothing. setLogging(false) silences every print / println / info / warn / error (and, on Android,
// the runtime's own logcat lines). setCapture(true) also keeps the last 256 lines in memory (160 bytes each) so a program can
// show them in its own debug screen: logCount, logLine, logSerial, logClear. Capture is off by default and costs nothing then.
let logOn: bool = true;
let logKeep: bool = false;
let logBuf: u8[40960];          // 256 lines x 160 bytes, a ring
let logCur: u8[160];            // the line being built (print can send half a line)
let logCurLen: int = 0;
let logHead: int = 0;           // ring slot the next finished line goes to
let logTotal: int = 0;          // lines finished since the last logClear (counts past 256)

function setLogging(on: bool) => void { logOn = on; Sink.sinkEnable(on); }
function isLogging() => bool { return logOn; }
function setCapture(on: bool) => void { logKeep = on; }

/// Lines currently kept (at most 256).
function logCount() => int {
    if (logTotal > 256) return 256;
    return logTotal;
}

/// Goes up by one for every finished line: a cheap way to ask "did the log change?".
function logSerial() => int { return logTotal; }

/// Kept line `i`, 0 = the oldest kept line, logCount() - 1 = the newest.
function logLine(i: int) => char* {
    let first: int = 0;
    if (logTotal > 256) first = logTotal - 256;
    let slot: int = (first + i) % 256;
    return (&logBuf[slot * 160]) as char*;
}

function logClear() => void {
    logTotal = 0;
    logHead = 0;
    logCurLen = 0;
}

function logCapture(s: char*) => void {
    let i: int = 0;
    let c: int = s[i] as int;
    while (c != 0) {
        if (c == 10) {
            let off: int = logHead * 160;
            let k: int = 0;
            while (k < logCurLen) {
                logBuf[off + k] = logCur[k];
                k = k + 1;
            }
            logBuf[off + k] = 0 as u8;
            logHead = (logHead + 1) % 256;
            logTotal = logTotal + 1;
            logCurLen = 0;
        } else if (c != 13 && c != 27 && logCurLen < 159) {
            logCur[logCurLen] = c as u8;
            logCurLen = logCurLen + 1;
        }
        i = i + 1;
        c = s[i] as int;
    }
}

function emit(level: int, s: char*) => void {
    if (logOn) {
        if (logKeep) { logCapture(s); }
        Sink.sinkWrite(level, s);
    }
}

// Bounds of `int` (i32), used by `readInt`.
const MAX_INT: i64 = 2147483647;
const MIN_INT: i64 = -2147483647 - 1;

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
function print(s: char*) => void { emit(0, s); }

/// Writes `s` to stdout, followed by a newline.
///
/// ```
/// Console.println("hello");   // hello
/// ```
function println(s: char*) => void { emit(0, s); emit(0, "\n"); }

/// Prints an empty line.
function println() => void { emit(0, "\n"); }

/// Prints an integer followed by a newline.
function println(v: i64) => void {
    let s: Str.String;
    s.appendInt(v);
    printlnString(&s);
    s.free();
}

/// Prints a floating-point number followed by a newline.
/// Up to 10 significant digits, no trailing zeros: `3`, `2.5`, `0.3333333333`, `1234567`.
function println(v: f64) => void {
    let b: char[64];
    snprintf(b, 64, "%.10g", v);
    println(b);
}

/// Prints a floating-point number with exactly `decimals` digits after the point
/// (0 to 30), followed by a newline: `println(2.0 / 3.0, 2)` prints `0.67`.
function println(v: f64, decimals: int) => void {
    let s: Str.String;
    s.appendDouble(v, decimals);
    printlnString(&s);
}

/// Prints `true` or `false` followed by a newline.
function println(v: bool) => void {
    if (v) println("true"); else println("false");
}

/// Prints a `String` followed by a newline.
function println(v: Str.String*) => void { printlnString(v); }

/// Prints a `String` value (such as the result of `"Hello " + name`) followed by a newline.
function println(v: Str.String) => void { println(v.cstr()); }

/// 32-bit and unsigned integers, so `Console.println(someInt)` needs no cast.
function println(v: i32) => void { println(v as i64); }
function println(v: u32) => void { println(v as i64); }
function println(v: u64) => void { println(v as i64); }

/// 32-bit float.
function println(v: f32) => void { println(v as f64); }

/// Prints one character followed by a newline. `println('A')` prints `A`, not `65`.
function println(c: char) => void {
    let b: char[2];
    b[0] = c;
    b[1] = 0 as char;
    println(b);
}

// ---- print (no newline) for non-string values ----

/// Prints an integer without a trailing newline.
function print(v: i64) => void {
    let s: Str.String;
    s.appendInt(v);
    printString(&s);
    s.free();
}

/// Prints a floating-point number without a trailing newline (up to 10 significant digits).
function print(v: f64) => void {
    let b: char[64];
    snprintf(b, 64, "%.10g", v);
    print(b);
}

/// Prints a floating-point number with exactly `decimals` digits after the point
/// (0 to 30), without a trailing newline.
function print(v: f64, decimals: int) => void {
    let s: Str.String;
    s.appendDouble(v, decimals);
    printString(&s);
}

/// Prints `true` or `false` without a trailing newline.
function print(v: bool) => void {
    if (v) print("true"); else print("false");
}

/// Prints a `String` without a trailing newline.
function print(v: Str.String*) => void { printString(v); }

/// Prints a `String` value without a trailing newline.
function print(v: Str.String) => void { print(v.cstr()); }

/// 32-bit and unsigned integers, so `Console.print(someInt)` needs no cast.
function print(v: i32) => void { print(v as i64); }
function print(v: u32) => void { print(v as i64); }
function print(v: u64) => void { print(v as i64); }

/// 32-bit float.
function print(v: f32) => void { print(v as f64); }

/// Prints one character without a trailing newline. `print('A')` prints `A`, not `65`.
function print(c: char) => void {
    let b: char[2];
    b[0] = c;
    b[1] = 0 as char;
    print(b);
}

function log(v: i64) => void { println(v); }
function log(v: f64) => void { println(v); }
function log(v: bool) => void { println(v); }
function log(v: Str.String*) => void { println(v); }
/// Prints a `String` value (such as `"Hello " + name`) followed by a newline.
function log(v: Str.String) => void { println(v.cstr()); }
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
    if (wantColor()) emit(1, "\x1b[36m[info]\x1b[0m "); else emit(1, "[info] ");
    emit(1, s);
    emit(1, "\n");
}

/// Writes `s` to **stderr**, starting with a `[warn]` tag (yellow when color is on).
/// stdout is flushed first, so output from `println` and `warn` appears in the right order.
function warn(s: char*) => void {
    if (wantColor()) emit(2, "\x1b[33m[warn]\x1b[0m "); else emit(2, "[warn] ");
    emit(2, s);
    emit(2, "\n");
}

/// Writes `s` to **stderr**, starting with an `[error]` tag (red when color is on).
/// stdout is flushed first, so output from `println` and `error` appears in the right order.
function error(s: char*) => void {
    if (wantColor()) emit(3, "\x1b[31m[error]\x1b[0m "); else emit(3, "[error] ");
    emit(3, s);
    emit(3, "\n");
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

/// Reads one line (no prompt) and returns it as a new `String`. At end of file the result is
/// empty. The `String` frees itself at the end of its scope.
function readLine() => Str.String {
    let s: Str.String;
    readLine(&s);
    return s;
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

// ---- typed input for beginners ----
// Each of these prints the prompt, reads a line, and asks again until the line is valid.
// Spaces around the answer are ignored. At end of input they stop asking and return 0.

/// Asks for a whole number between `lo` and `hi` (both included) and returns it.
/// Keeps asking until the answer is a whole number in that range.
/// At end of input it returns 0 when 0 is in range, otherwise `lo`.
///
/// ```
/// let choice = Console.readInt("Choose 1-4: ", 1, 4);
/// ```
function readInt(prompt: char*, lo: int, hi: int) => int {
    let line: Str.String;
    while (true) {
        if (!input(prompt, &line)) {
            if (lo <= 0 && hi >= 0) return 0;
            return lo;
        }
        line.trim();
        let v: i64 = 0;
        if (!line.parseInt(&v)) {
            println("That is not a whole number. Please try again.");
        } else if (v < lo || v > hi) {
            let msg: char* = `Please enter a number from ${lo} to ${hi}.`;
            println(msg);
        } else {
            return v as int;
        }
    }
    return 0;
}

/// Asks for a whole number that fits in an `int` and returns it.
/// Keeps asking until the answer is valid; returns 0 at end of input.
///
/// ```
/// let age: int = Console.readInt("Age: ");
/// ```
function readInt(prompt: char*) => int {
    return readInt(prompt, MIN_INT as int, MAX_INT as int);
}

/// Like `readInt(prompt)` with no prompt text.
function readInt() => int { return readInt(""); }

/// Asks for a whole number as a 64-bit `i64`. Keeps asking until valid; returns 0 at end of input.
function readLong(prompt: char*) => i64 {
    let line: Str.String;
    while (true) {
        if (!input(prompt, &line)) return 0;
        line.trim();
        let v: i64 = 0;
        if (line.parseInt(&v)) return v;
        println("That is not a whole number. Please try again.");
    }
    return 0;
}

/// Like `readLong(prompt)` with no prompt text.
function readLong() => i64 { return readLong(""); }

/// Asks for a number (`3`, `-2.5`, `.5`, `1e3`) and returns it as an `f64`.
/// Keeps asking until valid; returns 0 at end of input.
///
/// ```
/// let price: f64 = Console.readDouble("Price: ");
/// ```
function readDouble(prompt: char*) => f64 {
    let line: Str.String;
    while (true) {
        if (!input(prompt, &line)) return 0.0;
        line.trim();
        let v: f64 = 0.0;
        if (line.parseDouble(&v)) return v;
        println("That is not a number. Please try again.");
    }
    return 0.0;
}

/// Like `readDouble(prompt)` with no prompt text.
function readDouble() => f64 { return readDouble(""); }

/// Asks for a line and returns its first non-space character (handy for menu keys and
/// calculator operators). Keeps asking while the line is blank; returns a 0 char at end of input.
function readChar(prompt: char*) => char {
    let line: Str.String;
    while (true) {
        if (!input(prompt, &line)) return 0 as char;
        line.trim();
        if (!line.isEmpty()) return line[0];
        println("Please type something.");
    }
    return 0 as char;
}

/// Like `readChar(prompt)` with no prompt text.
function readChar() => char { return readChar(""); }

/// Asks a yes/no question. Accepts `y`, `yes`, `n`, `no` in any letter case and keeps
/// asking otherwise. Returns `true` for yes. At end of input it returns `false`.
///
/// ```
/// if (Console.readYesNo("Play again? (y/n) ")) { }
/// ```
function readYesNo(prompt: char*) => bool {
    let line: Str.String;
    while (true) {
        if (!input(prompt, &line)) return false;
        line.trim();
        if (line.equalsIgnoreCase("y") || line.equalsIgnoreCase("yes")) return true;
        if (line.equalsIgnoreCase("n") || line.equalsIgnoreCase("no")) return false;
        println("Please answer y or n.");
    }
    return false;
}

/// Prints `Press Enter to continue...` and waits for Enter. Useful at the end of a program
/// that is started by double-clicking, so the window does not close at once.
function pause() => void {
    let line: Str.String;
    input("Press Enter to continue...", &line);
}

/// Clears the terminal and moves the cursor to the top-left corner.
/// Uses ANSI escape codes, so Windows 10 or later needs virtual terminal mode enabled.
function clear() => void { emit(0, "\x1b[2J\x1b[H"); }
