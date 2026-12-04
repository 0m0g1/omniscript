// PROBE: L05_i64_eq_3e9
// WHAT: i64 3000000000 == literal 3000000000
// EXPECT: L05=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i64 = 3000000000;
    let r: i64 = 0;
    if (x == 3000000000) { r = 1; }
    R("L05", r);
    return 0;
}
