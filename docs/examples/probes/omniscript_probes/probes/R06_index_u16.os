// PROBE: R06_index_u16
// WHAT: A[i] with i: u16 = 40000
// EXPECT: R06=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let A: u8[65536];
    A[40000] = 7;
    let i: u16 = 40000;
    let v: i64 = A[i];
    R("R06", v);
    return 0;
}
