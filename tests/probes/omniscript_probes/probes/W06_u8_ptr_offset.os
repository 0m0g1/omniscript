// PROBE: W06_u8_ptr_offset
// WHAT: *(p + i) with i: u8 = 200
// EXPECT: W06=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let A: u8[256];
    A[200] = 7;
    let p: u8* = &A[0];
    let i: u8 = 200;
    let v: i64 = *(p + i);
    R("W06", v);
    return 0;
}
