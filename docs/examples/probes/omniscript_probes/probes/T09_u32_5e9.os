// PROBE: T09_u32_5e9
// WHAT: u32 = 5000000000, predicted 705032704
// EXPECT: T09=705032704
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = 5000000000;
    let v: i64 = x;
    R("T09", v);
    return 0;
}
