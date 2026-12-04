// PROBE: Q02_cast_u8_eq_356
// WHAT: (x as int) == 356 with u8 100
// EXPECT: Q02=0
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
    if ((x as int) == 356) { r = 1; }
    R("Q02", r);
    return 0;
}
