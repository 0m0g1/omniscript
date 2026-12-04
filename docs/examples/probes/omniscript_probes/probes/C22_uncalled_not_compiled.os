// PROBE: C22_uncalled_not_compiled
// WHAT: a function with a type error that is never called must NOT fail the run
// EXPECT: C22=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function bad22() => int { let x: int = "str"; return x; }

function main() => int {
    R("C22", 1);
    return 0;
}
