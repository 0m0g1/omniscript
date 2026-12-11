// PROBE: W16_u32_div
// WHAT: u32 4e9 / 2 into i64 (2000000000)
// EXPECT: W16=2000000000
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
    let c: i64 = x / 2;
    R("W16", c);
    return 0;
}
