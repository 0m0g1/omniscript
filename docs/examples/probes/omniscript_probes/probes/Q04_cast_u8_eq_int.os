// PROBE: Q04_cast_u8_eq_int
// WHAT: (x as int) == y with u8 255, int 255 (BUG-002 workaround)
// EXPECT: Q04=1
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
    if ((x as int) == y) { r = 1; }
    R("Q04", r);
    return 0;
}
