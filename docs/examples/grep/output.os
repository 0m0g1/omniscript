/// grep output: buffered stdout, stderr messages, optional ANSI color.
/// One reusable Str.String builds each line, then a single write goes to the C stdio buffer.
/// NOTE: --color emits ANSI escapes; Windows Terminal handles them, the legacy console may need VT enabled.
/// Extras: -T (initial tab), --line-buffered, --group-separator / --no-group-separator.
/// Colors: GREP_COLORS (ms/mt, fn, ln, bn, se) and the old GREP_COLOR are honoured.
/// Output uses writeBytes, so -Z can emit NUL bytes.
/// NEXT STEPS: -z (NUL-separated input records), a bigger explicit output buffer.

module IO = import "standard/1/IO.os";
module Str = import "standard/1/String.os";
module Sys = import "standard/1/Sys.os";

struct Out {
    f: IO.File;                      // stdout
    e: IO.File;                      // stderr
    buf: Str.String;                 // the line being built
    color: bool = false;
    eol: int = 10;                   // record terminator for selected / context lines (0 with -z)
    nullName: bool = false;          // -Z: file names end with NUL instead of ':' / newline
    lineBuf: bool = false;           // --line-buffered: flush after every line
    initialTab: bool = false;        // -T: tab after the prefix
    noGsep: bool = false;            // --no-group-separator
    gsep: Str.String;                // text printed between context groups (default "--")
    ms: Str.String;                  // SGR codes: matched text
    fnc: Str.String;                 // file name
    lnc: Str.String;                 // line number
    bnc: Str.String;                 // byte offset
    sec: Str.String;                 // separators
}

function init(o: Out*, color: bool) => void {
    o.f.attach(1);
    o.e.attach(2);
    o.color = color;
    o.gsep.set("--");
    o.ms.set("01;31");
    o.fnc.set("35");
    o.lnc.set("32");
    o.bnc.set("32");
    o.sec.set("36");
}

function ceq(a: char*, b: char*) => bool {
    let i: u64 = 0;
    while ((a[i] as int) != 0 && (a[i] as int) == (b[i] as int)) { i = i + 1; }
    return (a[i] as int) == (b[i] as int);
}

// "ms=01;32:fn=34:..." (GREP_COLORS syntax). Unknown keys (sl, cx, mc, rv, ne) are ignored.
function setColors(o: Out*, spec: char*) => void {
    let key: Str.String;
    let val: Str.String;
    let i: u64 = 0;
    let go: bool = true;
    while (go) {
        key.clear();
        val.clear();
        while ((spec[i] as int) != 0 && (spec[i] as int) != 58 && (spec[i] as int) != 61) { key.appendChar(spec[i]); i = i + 1; }
        if ((spec[i] as int) == 61) {
            i = i + 1;
            while ((spec[i] as int) != 0 && (spec[i] as int) != 58) { val.appendChar(spec[i]); i = i + 1; }
        }
        let k: char* = key.cstr();
        if (ceq(k, "ms") || ceq(k, "mt")) o.ms.set(val.cstr());
        else if (ceq(k, "fn")) o.fnc.set(val.cstr());
        else if (ceq(k, "ln")) o.lnc.set(val.cstr());
        else if (ceq(k, "bn")) o.bnc.set(val.cstr());
        else if (ceq(k, "se")) o.sec.set(val.cstr());
        if ((spec[i] as int) == 58) i = i + 1; else go = false;
    }
    key.free();
    val.free();
}

// Reads GREP_COLOR (deprecated, match color) then GREP_COLORS.
function loadEnvColors(o: Out*) => void {
    let v: Str.String;
    if (Sys.env("GREP_COLOR", &v) && v.len > 0) o.ms.set(v.cstr());
    v.clear();
    if (Sys.env("GREP_COLORS", &v) && v.len > 0) setColors(o, v.cstr());
    v.free();
}

function destroy(o: Out*) => void { o.buf.free(); o.gsep.free(); o.ms.free(); o.fnc.free(); o.lnc.free(); o.bnc.free(); o.sec.free(); }

function flush(o: Out*) => void { o.f.flush(); }

function colorStart(o: Out*, code: char*) => void {
    if (!o.color || (code[0] as int) == 0) return;           // empty code = no coloring for that part
    o.buf.appendChar(27 as char);
    o.buf.append("[");
    o.buf.append(code);
    o.buf.append("m");
}

function colorEnd(o: Out*, code: char*) => void {
    if (!o.color || (code[0] as int) == 0) return;
    o.buf.appendChar(27 as char);
    o.buf.append("[0m");
}

// The separator after a file name / line number: ':' for selected lines, '-' for context lines.
function sepCh(o: Out*, ch: char) => void {
    colorStart(o, o.sec.cstr());
    o.buf.appendChar(ch);
    colorEnd(o, o.sec.cstr());
}

function sep(o: Out*) => void { sepCh(o, ':'); }

// Appends "name:", "lineNo:" and/or "byteOffset:" (in that order, like GNU grep) to the line being built.
// `ch` is the separator (':' for selected lines, '-' for context lines).
function prefixCore(o: Out*, name: char*, showName: bool, lineNo: i64, showNum: bool, off: i64, showOff: bool, ch: char) => void {
    if (showName) {
        colorStart(o, o.fnc.cstr()); o.buf.append(name); colorEnd(o, o.fnc.cstr());
        if (o.nullName) o.buf.appendChar(0 as char); else sepCh(o, ch);
    }
    if (showNum) { colorStart(o, o.lnc.cstr()); o.buf.appendInt(lineNo); colorEnd(o, o.lnc.cstr()); sepCh(o, ch); }
    if (showOff) { colorStart(o, o.bnc.cstr()); o.buf.appendInt(off); colorEnd(o, o.bnc.cstr()); sepCh(o, ch); }
}

// Line prefix plus the -T tab (only when something was actually printed before the text).
function prefixFull(o: Out*, name: char*, showName: bool, lineNo: i64, showNum: bool, off: i64, showOff: bool, ch: char) => void {
    prefixCore(o, name, showName, lineNo, showNum, off, showOff, ch);
    if (o.initialTab && (showName || showNum || showOff)) o.buf.appendChar(9 as char);
}

// Same without the byte offset (used by -c, no tab).
function prefixSep(o: Out*, name: char*, showName: bool, lineNo: i64, showNum: bool, ch: char) => void {
    prefixCore(o, name, showName, lineNo, showNum, 0, false, ch);
}

function prefix(o: Out*, name: char*, showName: bool, lineNo: i64, showNum: bool) => void {
    prefixSep(o, name, showName, lineNo, showNum, ':');
}

// Terminates the line, writes it, and resets the buffer.
function endLine(o: Out*) => void {
    o.buf.append("\n");
    o.f.writeBytes(o.buf.data as void*, o.buf.len);      // length-based: the line may hold NUL bytes (-Z)
    o.buf.clear();
    if (o.lineBuf) o.f.flush();
}

// Ends a selected / context line: newline, or NUL with -z.
function endRec(o: Out*) => void {
    o.buf.appendChar(o.eol as char);
    o.f.writeBytes(o.buf.data as void*, o.buf.len);
    o.buf.clear();
    if (o.lineBuf) o.f.flush();
}

// Ends a bare file-name line (-l / -L): NUL with -Z, newline otherwise.
function endName(o: Out*) => void {
    if (o.nullName) {
        o.buf.appendChar(0 as char);
        o.f.writeBytes(o.buf.data as void*, o.buf.len);
        o.buf.clear();
        if (o.lineBuf) o.f.flush();
    } else {
        endLine(o);
    }
}

// The "--" line printed between groups of context lines.
function groupSep(o: Out*) => void {
    if (o.noGsep) return;
    colorStart(o, o.sec.cstr());
    o.buf.append(o.gsep.cstr());
    colorEnd(o, o.sec.cstr());
    endLine(o);
}

// "grep: name: message" on stderr.
function error(o: Out*, name: char*, msg: char*) => void {
    o.f.flush();                                         // keep stdout/stderr ordering sane
    o.e.write("grep: ");
    if (name != nullptr) { o.e.write(name); o.e.write(": "); }
    o.e.write(msg);
    o.e.write("\n");
}
