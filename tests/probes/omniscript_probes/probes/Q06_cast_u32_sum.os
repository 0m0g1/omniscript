// PROBE: Q06_cast_u32_sum
// WHAT: (a as i64) + (b as i64) with u32 3e9 + 3e9
// EXPECT: Q06=6000000000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u32 = 3000000000;
    let b: u32 = 3000000000;
    let c: i64 = (a as i64) + (b as i64);
    R("Q06", c);
    return 0;
}
