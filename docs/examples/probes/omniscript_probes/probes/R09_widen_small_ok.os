// PROBE: R09_widen_small_ok
// WHAT: control: u8 100 -> i64 (top bit clear) must stay 100
// EXPECT: R09=100
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let x: u8 = 100;
    let v: i64 = x;
    R("R09", v);
    return 0;
}
