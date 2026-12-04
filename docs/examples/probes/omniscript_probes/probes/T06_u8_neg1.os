// PROBE: T06_u8_neg1
// WHAT: u8 = -1, predicted 255
// EXPECT: T06=255
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = -1;
    let v: i64 = x;
    R("T06", v);
    return 0;
}
