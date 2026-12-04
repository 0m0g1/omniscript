// PROBE: W12_u8_mod
// WHAT: u8 200 % 7 into int
// EXPECT: W12=4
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
    let c: int = x % 7;
    let v: i64 = c;
    R("W12", v);
    return 0;
}
