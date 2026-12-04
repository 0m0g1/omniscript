// PROBE: S04_u8_to_int_implicit
// WHAT: u8 200 implicit to int
// EXPECT: S04=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 200;
    let c: int = x;
    let v: i64 = c;
    R("S04", v);
    return 0;
}
