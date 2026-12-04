// PROBE: R07_index_u8_cast
// WHAT: A[i as int] with i: u8 = 200 (BUG-018 workaround)
// EXPECT: R07=7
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
    let i: u8 = 200;
    let v: i64 = A[i as int];
    R("R07", v);
    return 0;
}
