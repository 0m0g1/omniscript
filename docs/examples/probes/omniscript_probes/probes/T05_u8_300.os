// PROBE: T05_u8_300
// WHAT: u8 = 300, predicted 44
// EXPECT: T05=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 300;
    let v: i64 = x;
    R("T05", v);
    return 0;
}
