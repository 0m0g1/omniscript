// PROBE: S06_u16_40000
// WHAT: u16 40000 widened to i64
// EXPECT: S06=40000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u16 = 40000;
    let v: i64 = x;
    R("S06", v);
    return 0;
}
