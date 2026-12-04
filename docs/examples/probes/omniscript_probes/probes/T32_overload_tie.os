// PROBE: T32_overload_tie
// WHAT: show(int) vs show(i64): literal ties, typed args do not
// EXPECT: T32a=1,T32b=1,T32c=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function show32(a: int) => i64 { return 1; }
function show32(a: i64) => i64 { return 2; }

function main() => int {
    let n: int = 5;
    let m: i64 = 5;
    R("T32a", show32(5));
    R("T32b", show32(n));
    R("T32c", show32(m));
    return 0;
}
