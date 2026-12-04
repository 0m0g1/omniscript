// PROBE: W13_u8_ge_200
// WHAT: u8 200 >= 200
// EXPECT: W13=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 200;
    let r: i64 = 0;
    if (x >= 200) { r = 1; }
    R("W13", r);
    return 0;
}
