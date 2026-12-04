// PROBE: T35_shift_in_expr
// WHAT: i64 | ((u as int) << 24): documented 32-bit shift
// EXPECT: T35=-2130706176
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let u: u8 = 0x81;
    let a: i64 = 256;
    let r: i64 = a | ((u as int) << 24);
    R("T35", r);
    return 0;
}
