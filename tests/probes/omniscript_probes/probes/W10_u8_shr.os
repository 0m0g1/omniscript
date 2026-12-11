// PROBE: W10_u8_shr
// WHAT: u8 200 >> 1 into int (logical)
// EXPECT: W10=100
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
    let c: int = x >> 1;
    let v: i64 = c;
    R("W10", v);
    return 0;
}
