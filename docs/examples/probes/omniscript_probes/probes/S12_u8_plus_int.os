// PROBE: S12_u8_plus_int
// WHAT: u8 200 + int literal 100 into int
// EXPECT: S12=300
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
    let c: int = x + 100;
    let v: i64 = c;
    R("S12", v);
    return 0;
}
