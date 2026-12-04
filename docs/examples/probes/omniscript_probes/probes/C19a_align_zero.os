// PROBE: C19a_align_zero
// WHAT: align(0) should be one syntax error
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

let G19a: u8[16] align(0);

function main() => int {
    let p: u8* = &G19a[0];
    R("C19a", 0);
    return 0;
}
