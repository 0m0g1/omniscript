// PROBE: T36_shift_i64_cast
// WHAT: i64 | ((u as i64) << 24): documented correct form
// EXPECT: T36=2164261120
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
    let r: i64 = a | ((u as i64) << 24);
    R("T36", r);
    return 0;
}
