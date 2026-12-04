// PROBE: C25a_no_hoisting
// WHAT: call a function defined later in the file (guide: no hoisting)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function a25() => int { return b25(); }
function b25() => int { return 1; }

function main() => int {
    let v: i64 = a25();
    R("C25a", v);
    return 0;
}
