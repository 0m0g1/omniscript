// PROBE: T22_u8_promote
// WHAT: u8 + u8 stored into int (promotes, 260)
// EXPECT: T22=260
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
    let c: int = a + b;
    let v: i64 = c;
    R("T22", v);
    return 0;
}
