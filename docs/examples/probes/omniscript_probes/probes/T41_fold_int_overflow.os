// PROBE: T41_fold_int_overflow
// WHAT: let z: i64 = 2147483647 + 1 (int overflow before widening?)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let z: i64 = 2147483647 + 1;
    R("T41", z);
    return 0;
}
