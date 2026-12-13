//! Owned, growable, always NUL-terminated byte string (UTF-8 safe, byte-indexed).
//!
//! ## Ownership rules
//!
//! - A `String` owns its buffer and frees it in its destructor when it goes out of scope.
//! - A `String` made with an `Arena` (`Str.String(a)`) takes its memory from the arena and never frees it;
//!   the arena releases everything at once.
//! - Passing a `String` by value runs the copy constructor (a deep copy into the same arena, or the heap).
//!   Never assign one `String` to another with `=`: that copies the pointer. Use `a.clone(&b)` or `let b = a.copy();`.
//! - Methods that can fail return `bool`.
//!
//! ## Usage
//!
//! ```
//! module Str = import "standard/1/String.os";
//!
//! let s = Str.String("hello");        // made from a C string
//! s.append(", world");
//! s += "!";                           // same as append
//! s.toUpper();
//! // freed automatically at the end of the scope
//! ```
//!
//! ## Text to numbers
//!
//! ```
//! let line = Str.String("  42 ");
//! let n = line.toInt();               // 42   (surrounding spaces are fine)
//! let bad = Str.String("abc");
//! let m = bad.toInt(-1);              // -1   (the fallback, because "abc" is not a number)
//!
//! let v: i64 = 0;
//! if (line.parseInt(&v)) { }          // when you must tell "0" apart from "not a number"
//!
//! let x = line as i32?;               // `int?`: null if the text is not a whole number that fits
//! if (x == null) { }                  // check before `.value`; or use x.valueOr(0)
//! ```

module A = import "standard/1/Arena.os";

// ASSUMPTIONS (patch if the compiler rejects them): i64/u64 exist; pointer <-> u64 casts work;
// `&x` on a `char*` gives `char**`; `&arr` on a [N]char array decays to `char*` via `as`.

extern "C" fn malloc(size: u64) => void*;
extern "C" fn realloc(p: void*, size: u64) => void*;
extern "C" fn free(p: void*) => void;
extern "C" fn memcpy(dst: void*, src: void*, n: u64) => void*;
extern "C" fn memmove(dst: void*, src: void*, n: u64) => void*;
extern "C" fn memcmp(a: void*, b: void*, n: u64) => int;
extern "C" fn strlen(s: char*) => u64;
extern "C" fn strcmp(a: char*, b: char*) => int;
extern "C" fn strstr(hay: char*, needle: char*) => char*;
extern "C" fn strtoll(s: char*, end: char**, base: int) => i64;
extern "C" fn strtod(s: char*, end: char**) => f64;
extern "C" fn snprintf(buf: char*, size: u64, fmt: char*, ...) => int;
extern "C" fn toupper(c: int) => int;
extern "C" fn tolower(c: int) => int;

// strtoll clamps to these two values when the text is too big, so they are treated as "out of range".
const I64_MAX: i64 = 9223372036854775807;
const I64_MIN: i64 = -9223372036854775807 - 1;
// Bounds of `int` (i32), used by `toInt`.
const I32_MAX: i64 = 2147483647;
const I32_MIN: i64 = -2147483647 - 1;

/// `true` if `c` is a space, tab, newline or carriage return.
function isSpaceChar(c: int) => bool {
    return c == 32 || c == 9 || c == 10 || c == 13;
}

/// The byte `c` as 0..255, so the C `toupper`/`tolower` never see a negative value.
function byteOf(c: char) => int {
    return (c as int) & 255;
}

/// An owned, growable, NUL-terminated byte string. See the ownership rules at the top of this page.
struct String {
    /// The buffer, or `nullptr` before the first allocation. Always NUL-terminated once allocated.
    data: char* = nullptr;
    /// Length in bytes, not counting the terminator.
    len: u64 = 0;
    /// Allocated size in bytes, including room for the terminator.
    cap: u64 = 0;
    /// The arena this string allocates from, or `nullptr` for the heap.
    arena: A.Arena* = nullptr;

    /// Makes an empty string that allocates from `a`.
    constructor(a: A.Arena*) {
        this.data = nullptr;
        this.len = 0;
        this.cap = 0;
        this.arena = a;
    }

    /// Makes a heap string that starts as a copy of `src`: `let s = Str.String("hello");`
    constructor(src: char*) {
        this.data = nullptr;
        this.len = 0;
        this.cap = 0;
        this.arena = nullptr;
        if (src != nullptr) this.append(src);
    }

    /// Copy constructor: a deep copy into the same arena (or the heap when `o` is a heap string).
    constructor(o: String&) {
        this.data = nullptr;
        this.len = 0;
        this.cap = 0;
        this.arena = o.arena;
        // fields, not o.cstr(): a `String&` cannot be passed where a method expects `this: String*`
        if (o.data != nullptr) this.appendN(o.data, o.len);
    }

    /// Frees the buffer. Arena strings own nothing, so there is nothing to free.
    ~destructor() {
        this.free();
    }

    /// Makes room for `n` bytes plus the terminator, keeping the existing contents.
    /// Returns `false` if the allocation fails.
    reserve(n: u64) => bool {
        let need: u64 = n + 1;
        if (need <= this.cap) return true;
        let newCap: u64 = this.cap;
        if (newCap == 0) newCap = 16;
        while (newCap < need) newCap = newCap * 2;
        let p: void* = nullptr;
        if (this.arena != nullptr) {
            // A bump allocator cannot grow in place: take a new block and copy.
            p = this.arena.alloc(newCap);
            if (p != nullptr && this.data != nullptr) memcpy(p, this.data as void*, this.len + 1);
        } else {
            p = realloc(this.data as void*, newCap);
        }
        if (p == nullptr) return false;
        this.data = p as char*;
        this.cap = newCap;
        this.data[this.len] = 0 as char;
        return true;
    }

    /// Releases the buffer and resets the string to empty. Call this when you are done with it.
    free() => void {
        if (this.arena == nullptr && this.data != nullptr) free(this.data as void*);
        this.data = nullptr;
        this.len = 0;
        this.cap = 0;
    }

    /// Empties the string but keeps the allocated buffer for reuse.
    clear() => void {
        this.len = 0;
        if (this.data != nullptr) this.data[0] = 0 as char;
    }

    /// Shortens the string to `n` bytes. Does nothing if it is already `n` bytes or shorter.
    truncate(n: u64) => void {
        if (n < this.len) {
            this.len = n;
            this.data[n] = 0 as char;
        }
    }

    /// Returns the length in bytes.
    length() => u64 { return this.len; }

    /// `true` if the string has no bytes.
    isEmpty() => bool { return this.len == 0; }

    /// `true` if the string is empty or holds only spaces, tabs and line breaks.
    isBlank() => bool {
        for (i in 0..<this.len) {
            if (!isSpaceChar(this.data[i] as int)) return false;
        }
        return true;
    }

    /// Returns the contents as a C string. Always valid, even for an empty or unallocated `String`.
    cstr() => char* {
        if (this.data == nullptr) return "";
        return this.data;
    }

    // ---- operators ----

    /// `s == "text"`: `true` if the string equals the C string. (`!=` follows automatically.)
    can == (other: char*) => bool { return strcmp(this.cstr(), other) == 0; }

    /// `a == b` for two Strings (also what `List<String>` uses in `remove`, `-` and `-=`).
    can == (other: String) => bool { return strcmp(this.cstr(), other.cstr()) == 0; }
    can == (other: String*) => bool { return this.equals(other); }

    /// `s[i]`: the byte at `i`, or 0 when `i` is past the end.
    can [] (i: u64) => char {
        if (i >= this.len) return 0 as char;
        return this.data[i];
    }

    /// `s[i] = c`: replaces the byte at `i`. Returns `false` (and changes nothing) when `i` is past the end.
    can []= (i: u64, c: char) => bool {
        if (i >= this.len) return false;
        this.data[i] = c;
        return true;
    }

    /// `s += "text"`: appends the C string, in place.
    can += (src: char*) => void { this.append(src); }

    /// `s + "text"`: a new String holding both; `s` is unchanged.
    can + (other: char*) => String {
        let out: String;
        out.arena = this.arena;
        out.appendN(this.cstr(), this.len);
        out.append(other);
        return out;
    }

    /// `s + t`: a new String holding both (the right side is passed by value, so no `&` is needed).
    can + (other: String) => String {
        let out: String;
        out.arena = this.arena;
        out.appendN(this.cstr(), this.len);
        out.appendN(other.cstr(), other.len);
        return out;
    }

    /// `s + &t`: a new String holding both. Operands are passed as pointers.
    can + (other: String*) => String {
        let out: String;
        out.arena = this.arena;
        out.appendN(this.cstr(), this.len);
        out.appendN(other.cstr(), other.len);
        return out;
    }

    /// Backs `"text" + s`: the compiler turns it into `s.concatLeft("text")`.
    concatLeft(prefix: char*) => String {
        let out: String;
        out.arena = this.arena;
        out.append(prefix);
        out.appendN(this.cstr(), this.len);
        return out;
    }

    // ---- building ----

    /// Replaces the contents with the C string `src`.
    set(src: char*) => bool {
        this.clear();
        return this.append(src);
    }

    /// Appends the first `n` bytes of `src`.
    appendN(src: char*, n: u64) => bool {
        if (!this.reserve(this.len + n)) return false;
        // FIX: parenthesize & before cast
        memcpy((&this.data[this.len]) as void*, src as void*, n);
        this.len = this.len + n;
        this.data[this.len] = 0 as char;
        return true;
    }

    /// Appends the C string `src`.
    append(src: char*) => bool { return this.appendN(src, strlen(src)); }

    /// Appends another `String`.
    appendString(other: String*) => bool { return this.appendN(other.cstr(), other.len); }

    /// Appends one byte.
    appendChar(c: char) => bool {
        if (!this.reserve(this.len + 1)) return false;
        this.data[this.len] = c;
        this.len = this.len + 1;
        this.data[this.len] = 0 as char;
        return true;
    }

    /// Appends the decimal text of `v`.
    appendInt(v: i64) => bool {
        let tmp: [32]char;
        // FIX: parenthesize & before cast
        snprintf((&tmp) as char*, 32, "%lld", v);
        return this.append((&tmp) as char*);
    }

    /// Appends `v` as text with up to 10 significant digits (`3`, `0.5`, `1234567`, never `3.000000`).
    appendDouble(v: f64) => bool {
        let tmp: [64]char;
        snprintf((&tmp) as char*, 64, "%.10g", v);
        return this.append((&tmp) as char*);
    }

    /// Appends `v` with exactly `decimals` digits after the point (0 to 30): `appendDouble(2.5, 2)` gives `2.50`.
    appendDouble(v: f64, decimals: int) => bool {
        let d: int = decimals;
        if (d < 0) d = 0;
        if (d > 30) d = 30;
        let tmp: [128]char;
        snprintf((&tmp) as char*, 128, "%.*f", d, v);
        return this.append((&tmp) as char*);
    }

    /// Appends `true` or `false`.
    appendBool(v: bool) => bool {
        if (v) return this.append("true");
        return this.append("false");
    }

    /// Copies this string into `out`, replacing its contents. Use this instead of `=`.
    clone(out: String*) => bool {
        out.clear();
        return out.appendN(this.cstr(), this.len);
    }

    /// Returns a new, independent copy: `let b = a.copy();`. Use this instead of `=`.
    copy() => String {
        let out: String;
        out.arena = this.arena;
        if (this.data != nullptr) out.appendN(this.data, this.len);
        return out;
    }

    // ---- querying ----

    /// `true` if both strings have the same bytes.
    equals(other: String*) => bool {
        if (this.len != other.len) return false;
        return memcmp(this.cstr() as void*, other.cstr() as void*, this.len) == 0;
    }

    /// `true` if the string equals the C string `s`.
    equalsC(s: char*) => bool { return strcmp(this.cstr(), s) == 0; }

    /// Like `equalsC`, but `A` and `a` count as the same letter (ASCII).
    /// `answer.equalsIgnoreCase("yes")` accepts `yes`, `YES` and `Yes`.
    equalsIgnoreCase(s: char*) => bool {
        if (strlen(s) != this.len) return false;
        for (i in 0..<this.len) {
            if (tolower(byteOf(this.data[i])) != tolower(byteOf(s[i]))) return false;
        }
        return true;
    }

    /// `true` if the string begins with `prefix`.
    startsWith(prefix: char*) => bool {
        let n = strlen(prefix);
        if (n > this.len) return false;
        return memcmp(this.cstr() as void*, prefix as void*, n) == 0;
    }

    /// `true` if the string ends with `suffix`.
    endsWith(suffix: char*) => bool {
        let n = strlen(suffix);
        if (n > this.len) return false;
        // FIX: parenthesize & before cast
        return memcmp((&this.data[this.len - n]) as void*, suffix as void*, n) == 0;
    }

    /// Returns the byte index of the first match of `needle`, or `-1` if there is none.
    indexOf(needle: char*) => i64 {
        let p = strstr(this.cstr(), needle);
        if (p == nullptr) return -1;
        return ((p as u64) - (this.cstr() as u64)) as i64;
    }

    /// `true` if `needle` occurs anywhere in the string.
    contains(needle: char*) => bool { return this.indexOf(needle) >= 0; }

    /// Copies the bytes from `start` to `start + count` (clamped to the end) into `out`,
    /// replacing its contents. Returns `false` if `start` is past the end.
    substring(start: u64, count: u64, out: String*) => bool {
        if (start > this.len) return false;
        let n: u64 = count;
        if (start + n > this.len) n = this.len - start;
        out.clear();
        return out.appendN(&this.data[start], n);
    }

    /// Like `substring`, but returns the piece as a new `String`: `let first3 = s.substr(0, 3);`.
    /// A `start` past the end gives an empty string.
    substr(start: u64, count: u64) => String {
        let out: String;
        out.arena = this.arena;
        this.substring(start, count, &out);
        return out;
    }

    // ---- text to numbers ----

    /// Parses the whole string as a base-10 whole number into `out[0]`.
    /// Spaces around the number are allowed (`" 42 "` is 42); anything else is not (`"4 2"`, `"4.5"`, `"abc"`).
    /// Returns `false` if the string is empty, is not a whole number, or is too big for `i64`
    /// (the two extreme `i64` values are also refused). `out[0]` is only written on success.
    parseInt(out: i64*) => bool {
        if (this.len == 0) return false;
        let end: char* = nullptr;
        let v: i64 = strtoll(this.cstr(), &end, 10);
        if (end == this.cstr()) return false;
        while (isSpaceChar(*end as int)) end = end + 1;
        if ((*end as int) != 0) return false;
        if (v == I64_MAX || v == I64_MIN) return false;
        out[0] = v;
        return true;
    }

    /// Parses the whole string as a decimal number (`3`, `-2.5`, `.5`, `1e3`) into `out[0]`.
    /// Spaces around it are allowed. Returns `false` for empty text, junk, hex (`0x10`),
    /// `nan`, `inf` and values too big for `f64`. `out[0]` is only written on success.
    parseDouble(out: f64*) => bool {
        if (this.len == 0) return false;
        if (this.contains("x") || this.contains("X")) return false;
        let end: char* = nullptr;
        let v: f64 = strtod(this.cstr(), &end);
        if (end == this.cstr()) return false;
        while (isSpaceChar(*end as int)) end = end + 1;
        if ((*end as int) != 0) return false;
        if (v - v != 0.0) return false;    // nan and infinity: v - v is not 0
        out[0] = v;
        return true;
    }

    /// `true` if the whole string is a whole number that `parseInt` accepts.
    isInt() => bool {
        let v: i64 = 0;
        return this.parseInt(&v);
    }

    /// `true` if the whole string is a number that `parseDouble` accepts.
    isNumber() => bool {
        let v: f64 = 0.0;
        return this.parseDouble(&v);
    }

    /// The text as an `i64`, or 0 if it is not a whole number.
    toLong() => i64 { return this.toLong(0); }

    /// The text as an `i64`, or `fallback` if it is not a whole number.
    toLong(fallback: i64) => i64 {
        let v: i64 = fallback;
        this.parseInt(&v);        // leaves v alone on failure
        return v;
    }

    /// The text as an `int`, or 0 if it is not a whole number that fits in an `int`.
    toInt() => int { return this.toInt(0); }

    /// The text as an `int`, or `fallback` if it is not a whole number that fits in an `int`.
    toInt(fallback: int) => int {
        let v: i64 = 0;
        if (!this.parseInt(&v)) return fallback;
        if (v < I32_MIN || v > I32_MAX) return fallback;
        return v as int;
    }

    /// The text as an `f64`, or 0 if it is not a number.
    toDouble() => f64 { return this.toDouble(0.0); }

    /// The text as an `f64`, or `fallback` if it is not a number.
    toDouble(fallback: f64) => f64 {
        let v: f64 = fallback;
        this.parseDouble(&v);     // leaves v alone on failure
        return v;
    }

    // ---- conversions that can fail: `T?` is `null` when the text is not valid ----

    /// The text as an `i64?`: `null` if it is not a whole number.
    tryLong() => i64? {
        let v: i64 = 0;
        if (!this.parseInt(&v)) return null;
        return v;
    }

    /// The text as an `int?`: `null` if it is not a whole number that fits in an `int`.
    tryInt() => int? {
        let v: i64 = 0;
        if (!this.parseInt(&v)) return null;
        if (v < I32_MIN || v > I32_MAX) return null;
        return v as int;
    }

    /// The text as an `f64?`: `null` if it is not a number.
    tryDouble() => f64? {
        let v: f64 = 0.0;
        if (!this.parseDouble(&v)) return null;
        return v;
    }

    /// The first character that is not whitespace, or `null` if there is none.
    tryChar() => char? {
        for (i in 0..<this.len) {
            if (!isSpaceChar(byteOf(this.data[i]))) return this.data[i];
        }
        return null;
    }

    // ---- editing in place ----

    /// Removes leading and trailing whitespace, in place.
    trim() => void {
        let start: u64 = 0;
        while (start < this.len && isSpaceChar(this.data[start] as int)) start = start + 1;
        let end: u64 = this.len;
        while (end > start && isSpaceChar(this.data[end - 1] as int)) end = end - 1;
        let n: u64 = end - start;
        // FIX: parenthesize & before cast
        if (start > 0 && n > 0) memmove(this.data as void*, (&this.data[start]) as void*, n);
        if (this.data != nullptr) {
            this.len = n;
            this.data[n] = 0 as char;
        }
    }

    /// Converts every byte to uppercase, in place (ASCII).
    toUpper() => void {
        for (i in 0..<this.len) this.data[i] = toupper(byteOf(this.data[i])) as char;
    }

    /// Converts every byte to lowercase, in place (ASCII).
    toLower() => void {
        for (i in 0..<this.len) this.data[i] = tolower(byteOf(this.data[i])) as char;
    }

    /// Replaces every occurrence of `find` with `with`, in place.
    /// Returns `false` if `find` is empty or memory runs out (the string is left unchanged).
    replace(find: char*, with: char*) => bool {
        let flen = strlen(find);
        if (flen == 0) return false;
        let result: String;
        result.arena = this.arena;
        let ok: bool = true;
        let cur: char* = this.cstr();
        let done: bool = false;
        while (!done && ok) {
            let p = strstr(cur, find);
            if (p == nullptr) {
                ok = result.append(cur);
                done = true;
            } else {
                ok = result.appendN(cur, (p as u64) - (cur as u64));
                if (ok) ok = result.append(with);
                cur = &p[flen];
            }
        }
        if (!ok) return false;   // `result` frees itself at scope exit
        if (this.arena == nullptr && this.data != nullptr) free(this.data as void*);
        this.data = result.data;
        this.len = result.len;
        this.cap = result.cap;
        result.data = nullptr;   // ownership moved: stop `result` from freeing the buffer
        result.len = 0;
        result.cap = 0;
        return true;
    }

    // ---- conversions: `x as i32?`, `x as i64?`, `x as f64?`, `x as char?` (user-defined `can as`) ----
    // The text may not be a number, so the result is optional: `null` means "not valid".
    // Check `== null` before `.value`, or use `.valueOr(fallback)`. For a plain number with a
    // default use `toInt(fallback)`, `toLong(fallback)`, `toDouble(fallback)`.

    /// `s as i64?` is `s.tryLong()`.
    can as i64? { return this.tryLong(); }

    /// `s as i32?` (or `s as int?`) is `s.tryInt()`.
    can as i32? { return this.tryInt(); }

    /// `s as f64?` is `s.tryDouble()`.
    can as f64? { return this.tryDouble(); }

    /// `s as char?` is `s.tryChar()`.
    can as char? { return this.tryChar(); }
}
