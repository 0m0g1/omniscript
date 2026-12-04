// PROBE: C25b_prototype
// WHAT: bodiless prototype `function b() => int;` before use: does it exist?
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function b25b() => int;
function a25b() => int { return b25b(); }
function b25b() => int { return 1; }

function main() => int {
    let v: i64 = a25b();
    R("C25b", v);
    return 0;
}
