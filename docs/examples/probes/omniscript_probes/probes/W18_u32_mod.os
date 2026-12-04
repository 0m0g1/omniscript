// PROBE: W18_u32_mod
// WHAT: u32 4e9 % 7 into i64 (3)
// EXPECT: W18=3
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = 4000000000;
    let c: i64 = x % 7;
    R("W18", c);
    return 0;
}
