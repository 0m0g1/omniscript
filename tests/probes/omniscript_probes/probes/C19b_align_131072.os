// PROBE: C19b_align_131072
// WHAT: align(131072) is above the 65536 cap
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

let G19b: u8[16] align(131072);

function main() => int {
    let p: u8* = &G19b[0];
    R("C19b", 0);
    return 0;
}
