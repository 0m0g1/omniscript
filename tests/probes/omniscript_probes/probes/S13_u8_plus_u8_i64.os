// PROBE: S13_u8_plus_u8_i64
// WHAT: u8 250 + u8 10 into i64 (C promotes: 260; round 1 gave 4 into int)
// EXPECT: S13=260
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u8 = 250;
    let b: u8 = 10;
    let c: i64 = a + b;
    R("S13", c);
    return 0;
}
