// PROBE: S18_u8_mul
// WHAT: u8 20 * u8 20 into int (C: 400; u8 arithmetic: 144)
// EXPECT: S18=400
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u8 = 20;
    let b: u8 = 20;
    let c: int = a * b;
    let v: i64 = c;
    R("S18", v);
    return 0;
}
