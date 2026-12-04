// PROBE: S07_u32_4e9
// WHAT: u32 4000000000 widened to i64
// EXPECT: S07=4000000000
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
    let v: i64 = x;
    R("S07", v);
    return 0;
}
