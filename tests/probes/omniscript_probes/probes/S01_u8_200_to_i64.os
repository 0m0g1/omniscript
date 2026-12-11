// PROBE: S01_u8_200_to_i64
// WHAT: u8 200 widened to i64 (round 1: 255 came back as -1)
// EXPECT: S01=200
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
    let v: i64 = x;
    R("S01", v);
    return 0;
}
