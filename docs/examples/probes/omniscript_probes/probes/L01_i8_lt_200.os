// PROBE: L01_i8_lt_200
// WHAT: i8 100 < literal 200 (should be true)
// EXPECT: L01=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 100;
    let r: i64 = 0;
    if (x < 200) { r = 1; }
    R("L01", r);
    return 0;
}
