// PROBE: L07_i16_lt_40000
// WHAT: i16 1000 < literal 40000 (should be true)
// EXPECT: L07=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let y: i16 = 1000;
    let r: i64 = 0;
    if (y < 40000) { r = 1; }
    R("L07", r);
    return 0;
}
