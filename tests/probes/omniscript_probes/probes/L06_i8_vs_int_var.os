// PROBE: L06_i8_vs_int_var
// WHAT: i8 -56 == int variable 200 (should be false)
// EXPECT: L06=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let y: i8 = -56;
    let k: int = 200;
    let r: i64 = 0;
    if (y == k) { r = 1; }
    R("L06", r);
    return 0;
}
