// PROBE: T02_i8_128
// WHAT: i8 = 128, predicted wrap to -128
// EXPECT: T02=-128
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 128;
    let v: i64 = x;
    R("T02", v);
    return 0;
}
