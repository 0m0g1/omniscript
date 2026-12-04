// PROBE: T34_shift_i64_expected
// WHAT: (u as int) << 24 assigned straight to i64 (v14 says 64-bit shift)
// EXPECT: T34=2164260864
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
    let a: i64 = (u as int) << 24;
    R("T34", a);
    return 0;
}
