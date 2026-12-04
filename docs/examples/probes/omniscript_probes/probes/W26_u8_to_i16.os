// PROBE: W26_u8_to_i16
// WHAT: u8 200 -> i16 variable
// EXPECT: W26=200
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
    let y: i16 = x;
    let v: i64 = y;
    R("W26", v);
    return 0;
}
