// PROBE: T20_hex_1ff_u8
// WHAT: u8 = 0x1FF, predicted 255
// EXPECT: T20=255
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 0x1FF;
    let v: i64 = x;
    R("T20", v);
    return 0;
}
