// PROBE: C12_volatile_prefix_let
// WHAT: `volatile let x` (guide: untested)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    volatile let x: u32 = 0;
    R("C12", 0);
    return 0;
}
