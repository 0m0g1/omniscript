// PROBE: W11_u8_div
// WHAT: u8 200 / 3 into int
// EXPECT: W11=66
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
    let c: int = x / 3;
    let v: i64 = c;
    R("W11", v);
    return 0;
}
