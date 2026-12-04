// PROBE: Q07_cast_u32_i64
// WHAT: u32 4000000000 as i64
// EXPECT: Q07=4000000000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = 4000000000;
    let v: i64 = x as i64;
    R("Q07", v);
    return 0;
}
