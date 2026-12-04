// PROBE: S17_u8_eq_int_var
// WHAT: u8 255 == int 255
// EXPECT: S17=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 255;
    let y: int = 255;
    let r: i64 = 0;
    if (x == y) { r = 1; }
    R("S17", r);
    return 0;
}
