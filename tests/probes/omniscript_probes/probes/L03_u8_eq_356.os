// PROBE: L03_u8_eq_356
// WHAT: u8 100 == literal 356 (should be false)
// EXPECT: L03=0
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
    let r: i64 = 0;
    if (x == 356) { r = 1; }
    R("L03", r);
    return 0;
}
