module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";
module SV = import "standard/1/StrView.os";

let PASS_COUNT: int = 0;
let FAIL_COUNT: int = 0;

function check(cond: bool, label: char*) => void {
    if (cond) {
        PASS_COUNT = PASS_COUNT + 1;
    } else {
        FAIL_COUNT = FAIL_COUNT + 1;
        Console.error("FAIL: ");
        Console.println(label);
    }
}

function testRegularStrings() => void {
    let a: char* = "hello";
    let b: char* = " world";
    let joined: char* = a + b;
    check(joined == "hello world", "regular string + and ==");

    // Double-quoted strings must not interpolate
    let n: int = 42;
    let noInterp: char* = "{n} ${n}";
    check(noInterp == "{n} ${n}", "double quotes do not interpolate");

    // Multi-line double-quoted string collapses whitespace/newlines
    let collapsed: char* = "SELECT id, name
                            FROM users
                            WHERE active = 1";
    check(collapsed == "SELECT id, name FROM users WHERE active = 1", "multi-line regular string collapses whitespace");
}

function testTemplateStrings() => void {
    let user: char* = "Alice";
    let count: int = 3;

    let basic = `Hello, ${user}! Next: ${count + 1}, tag: ${"ok"}`;
    check(basic == "Hello, Alice! Next: 4, tag: ok", "backtick interpolation");

    let escaped = `Literal \${user}`;
    check(escaped == "Literal ${user}", "escaped dollar-brace in backticks");

    // Multi-line preservation + leading indentation stripping
    let block = `line 1: ${user}
        line 2: ${count}`;
    check(block == "line 1: Alice\nline 2: 3", "backtick multiline + dedent");
}

function testRawAndCharLiterals() => void {
    let winPath: char* = r"C:\Program Files\OmniScript\bin\os.exe";
    let regex: char* = r"^[a-z]+\d+\n$";
    check(winPath == "C:\\Program Files\\OmniScript\\bin\\os.exe", "raw string preserves backslashes");
    check(regex == "^[a-z]+\\d+\\n$", "raw string preserves \\n literally");

    // ASCII char literals (0..127)
    let zero: char = '0';
    let amp: char = '&';
    check(zero + 5 == 53, "char arithmetic '0' + 5 == 53");
    check(amp == 38, "char literal '&' == 38");
}

function testOwnedString() => void {
    let s: Str.String;
    s.set("omni");
    check(s.len == 4, "Str.String set & len");
    check(s == "omni", "Str.String == cstr");
    check(s.equalsC("omni"), "Str.String equalsC");
    check(s[0] == 'o', "Str.String indexing");

    s.append("Script");
    check(s == "omniScript", "Str.String append");

    s.appendChar('!');
    s.appendInt(1);
    check(s == "omniScript!1", "Str.String appendChar & appendInt");

    s += " ok";
    check(s.startsWith("omni"), "Str.String startsWith");
    check(s.endsWith("ok"), "Str.String endsWith");

    let extra: Str.String;
    extra.set("_tail_ignored");
    s.appendString(&extra);
    s.truncate(15);
    check(s == "omniScript!1 ok", "Str.String appendString & truncate");

    s.clear();
    check(s.len == 0, "Str.String clear");

    s.appendN("abcdef", 3);
    check(s == "abc", "Str.String appendN");
    check(SV.view(s.cstr()) == "abc", "Str.String cstr()");

    extra.free();
    s.free();
}

function testStrViewAndSwitch() => void {
    let raw: char* = "   hello, world!   ";
    let v = SV.view(raw);
    let trimmed = v.trim();
    check(trimmed == "hello, world!", "StrView trim");
    check(trimmed[0] == 'h', "StrView indexing");
    check(trimmed.indexOf("world") == 7, "StrView indexOf");

    let sub = trimmed.slice(0, 5);
    check(sub == "hello", "StrView slice");

    // String switch statement
    let cmd: char* = "build";
    let matched: int = 0;
    switch (cmd) {
        case "run":
            matched = 1;
        case "build":
            matched = 2;
        default:
            matched = -1;
    }
    check(matched == 2, "switch on char*");
}

function main() => int {
    testRegularStrings();
    testTemplateStrings();
    testRawAndCharLiterals();
    testOwnedString();
    testStrViewAndSwitch();

    Console.println(`String tests finished — Passed: ${PASS_COUNT}, Failed: ${FAIL_COUNT}`);
    if (FAIL_COUNT > 0) {
        return 1;
    }
    return 0;
}