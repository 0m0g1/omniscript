// PROBE: W25_u8_to_u64
// WHAT: u8 200 -> u64 variable
// EXPECT: W25=200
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
    let y: u64 = x;
    let v: i64 = y as i64;
    R("W25", v);
    return 0;
}
