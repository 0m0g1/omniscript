// Each line prints PASS or FAIL. Run: os docs/examples/try_probe_main.os
module Console = import "standard/1/Console.os";

struct Err { code: int = 0; }

function thrower() => void { throw "boom"; }
function deep() => void { thrower(); }
function throwErr(c: int) => void { let e: Err; e.code = c; throw e; }
function throwInt(n: int) => void { let v: int = n; throw v; }

function check(name: char*, ok: bool) => void {
    if (ok) { Console.print("PASS "); } else { Console.print("FAIL "); }
    Console.println(name);
}

function main() => int {
    let got: bool = false;

    try { deep(); } catch (e: char*) { got = true; }
    check("string thrown 2 calls deep, caught as char*", got);

    got = false;
    try { throwErr(7); } catch (e: Err) { got = (e.code == 7); }
    check("struct thrown and caught with payload", got);

    got = false;
    try { throwInt(5); } catch (e: int) { got = (e == 5); }
    check("int variable thrown and caught", got);

    got = false;
    try { throwErr(1); } catch (e: int) { } catch (e: Err) { got = true; }
    check("clauses tried in order, exact type wins", got);

    got = false;
    try { throwErr(1); } catch { got = true; }
    check("catch-all", got);

    got = false;
    try {
        try { thrower(); } catch (e: int) { }          // no match: propagates out
    } catch (e: char*) { got = true; }
    check("unmatched inner clause propagates to outer try", got);

    got = false;
    try {
        try { thrower(); } catch (e: char*) { throw "again"; }
    } catch (e: char*) { got = true; }
    check("throw inside catch reaches next try out", got);

    Console.println("-- defer order (expect: inner, outer, then PASS)");
    got = false;
    try {
        defer Console.println("outer");
        {
            defer Console.println("inner");
            thrower();
        }
    } catch (e: char*) { got = true; }
    check("defer runs on unwind", got);

    got = true;
    try { let x: int = 1; } catch { got = false; }
    check("no throw means no catch", got);
    return 0;
}
