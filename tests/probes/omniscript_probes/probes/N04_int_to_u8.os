// PROBE: N04_int_to_u8
// WHAT: int 300 -> u8 variable (no cast)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let n: int = 300;
    let c: u8 = n;
    let v: i64 = c;
    R("N04", v);
    return 0;
}
