// PROBE: W17_u32_shr
// WHAT: u32 4e9 >> 1 into i64 (logical)
// EXPECT: W17=2000000000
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
    let c: i64 = x >> 1;
    R("W17", c);
    return 0;
}
