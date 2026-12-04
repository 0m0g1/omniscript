// PROBE: T30_u32_to_int
// WHAT: int = u32 variable (same width, sign change)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let u: u32 = 4000000000;
    let n: int = u;
    let v: i64 = n;
    R("T30", v);
    return 0;
}
