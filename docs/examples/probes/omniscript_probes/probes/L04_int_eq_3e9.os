// PROBE: L04_int_eq_3e9
// WHAT: int 100 == literal 3000000000 (should be false)
// EXPECT: L04=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let n: int = 100;
    let r: i64 = 0;
    if (n == 3000000000) { r = 1; }
    R("L04", r);
    return 0;
}
