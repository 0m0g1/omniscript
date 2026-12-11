// try_test.os: exercises try / catch / throw.
// Run:  .\bin\Release-windows-x86_64\Osengine.exe try_test.os
// Each test prints a header, then the lines listed after "expect:".
// If a test prints the "WRONG" line, or nothing, note which test number and send me the output.

module Console = import "standard/1/Console.os";

struct Err {
    code: int = 0;
}

struct Guard {
    name: char*;
    constructor(n: char*) { this.name = n; }
    ~destructor() { Console.println(this.name); }
}

function thrower() => void {
    throw "from thrower";
}

function maybe(n: int) => int {
    if (n < 0) {
        throw "negative";
    }
    return n * 2;
}

function guarded() => void {
    let g = Guard("guard-destroyed");
    defer Console.println("defer-ran");
    throw "after guard";
}

function deep() => void {
    thrower();
}

let code: int = 42;

// 1. string payload, caught as char*.   expect: boom
Console.println("-- 1 string");
try { throw "boom"; } catch (e: char*) { Console.println(e); }

// 2. int payload.   expect: 42
Console.println("-- 2 int");
try { throw code; } catch (e: int) { Console.println(e as i64); }

// 3. throw from a called function.   expect: from thrower
Console.println("-- 3 callee");
try { thrower(); } catch (e: char*) { Console.println(e); }

// 4. throw two calls deep.   expect: from thrower
Console.println("-- 4 two calls deep");
try { deep(); } catch (e: char*) { Console.println(e); }

// 5. clauses are tried in order; the first type match wins.   expect: int matched
Console.println("-- 5 clause order");
try { throw code; }
catch (e: char*) { Console.println("WRONG"); }
catch (e: int) { Console.println("int matched"); }

// 6. catch-all.   expect: catch-all
Console.println("-- 6 catch-all");
try { throw code; } catch { Console.println("catch-all"); }

// 7. typed clause misses, catch-all takes it.   expect: fell to catch-all
Console.println("-- 7 miss then catch-all");
try { throw code; }
catch (e: char*) { Console.println("WRONG"); }
catch { Console.println("fell to catch-all"); }

// 8. no throw: the catch must not run.   expect: body ran, then after 8
Console.println("-- 8 no throw");
try { Console.println("body ran"); } catch { Console.println("WRONG"); }
Console.println("after 8");

// 9. inner try does not match, outer try does.   expect: outer got int
Console.println("-- 9 propagate to outer try");
try {
    try { throw code; }
    catch (e: char*) { Console.println("WRONG"); }
} catch (e: int) {
    Console.println("outer got int");
}

// 10. throw from inside a catch block goes to the outer try.   expect: inner, then rethrown int
Console.println("-- 10 rethrow");
try {
    try { throw "inner"; }
    catch (e: char*) { Console.println(e); throw code; }
} catch (e: int) {
    Console.println("rethrown int");
}

// 11. struct payload.   expect: 7
Console.println("-- 11 struct payload");
try { throw Err { code: 7 }; } catch (e: Err) { Console.println(e.code as i64); }

// 12. non-void function, throw skips its return.   expect: 10, then negative
Console.println("-- 12 value function");
try {
    let r = maybe(5);
    Console.println(r as i64);
    r = maybe(-1);
    Console.println("WRONG");
} catch (e: char*) {
    Console.println(e);
}

// 13. the error flag is cleared after a catch, so later calls work.   expect: 6
Console.println("-- 13 flag cleared");
Console.println(maybe(3) as i64);

// 14. defer and destructors run on the way out, in order.   expect: defer-ran, guard-destroyed, after guard
Console.println("-- 14 cleanup on throw");
try { guarded(); } catch (e: char*) { Console.println(e); }

// 15. a loop that throws and catches on every pass.   expect: caught, caught, caught
Console.println("-- 15 loop");
for (let i: int = 0; i < 3; i = i + 1) {
    try { maybe(0 - 1); } catch (e: char*) { Console.println("caught"); }
}

Console.println("-- done");
