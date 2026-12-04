// PROBE: Q09_mask_workaround
// WHAT: u8 200 & 0xFF into i64 (does masking fix widening?)
// EXPECT: Q09=200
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
    let v: i64 = x & 0xFF;
    R("Q09", v);
    return 0;
}
