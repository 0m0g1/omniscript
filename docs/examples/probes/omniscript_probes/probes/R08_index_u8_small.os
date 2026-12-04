// PROBE: R08_index_u8_small
// WHAT: control: A[i] with i: u8 = 100 (top bit clear)
// EXPECT: R08=7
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
    A[100] = 7;
    let i: u8 = 100;
    let v: i64 = A[i];
    R("R08", v);
    return 0;
}
