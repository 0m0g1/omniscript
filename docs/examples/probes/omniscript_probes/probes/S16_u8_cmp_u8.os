// PROBE: S16_u8_cmp_u8
// WHAT: u8 200 > u8 100
// EXPECT: S16=1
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
    let y: u8 = 100;
    let r: i64 = 0;
    if (x > y) { r = 1; }
    R("S16", r);
    return 0;
}
