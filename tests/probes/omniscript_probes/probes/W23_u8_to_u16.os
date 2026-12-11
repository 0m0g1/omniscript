// PROBE: W23_u8_to_u16
// WHAT: u8 200 -> u16 variable
// EXPECT: W23=200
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
    let y: u16 = x;
    let v: i64 = y as i64;
    R("W23", v);
    return 0;
}
