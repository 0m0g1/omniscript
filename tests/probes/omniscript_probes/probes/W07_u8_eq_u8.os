// PROBE: W07_u8_eq_u8
// WHAT: control: u8 200 == u8 200
// EXPECT: W07=1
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
    let y: u8 = 200;
    let r: i64 = 0;
    if (x == y) { r = 1; }
    R("W07", r);
    return 0;
}
