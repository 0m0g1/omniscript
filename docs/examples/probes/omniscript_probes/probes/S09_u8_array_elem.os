// PROBE: S09_u8_array_elem
// WHAT: u8 array element 200 widened
// EXPECT: S09=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let A: u8[2];
    A[0] = 200;
    let v: i64 = A[0];
    R("S09", v);
    return 0;
}
