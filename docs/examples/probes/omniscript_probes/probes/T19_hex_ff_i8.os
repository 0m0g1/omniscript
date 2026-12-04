// PROBE: T19_hex_ff_i8
// WHAT: i8 = 0xFF
// EXPECT: T19=-1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 0xFF;
    let v: i64 = x;
    R("T19", v);
    return 0;
}
