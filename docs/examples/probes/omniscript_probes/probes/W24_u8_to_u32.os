// PROBE: W24_u8_to_u32
// WHAT: u8 200 -> u32 variable
// EXPECT: W24=200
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
    let y: u32 = x;
    let v: i64 = y as i64;
    R("W24", v);
    return 0;
}
