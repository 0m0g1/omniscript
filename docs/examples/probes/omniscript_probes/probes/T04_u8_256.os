// PROBE: T04_u8_256
// WHAT: u8 = 256, predicted 0
// EXPECT: T04=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 256;
    let v: i64 = x;
    R("T04", v);
    return 0;
}
