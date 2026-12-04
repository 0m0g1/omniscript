// PROBE: U01_uncalled_undefined_call
// WHAT: uncalled fn calls an undefined function
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function u01() => int { return nothere01(); }

function main() => int {
    R("U01", 1);
    return 0;
}
