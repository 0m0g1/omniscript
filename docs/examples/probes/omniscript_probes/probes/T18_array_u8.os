// PROBE: T18_array_u8
// WHAT: A[0] = 300 on a local u8[4]
// EXPECT: T18=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let A: u8[4];
    A[0] = 300;
    let v: i64 = A[0];
    R("T18", v);
    return 0;
}
