// PROBE: T21_u8_wrap_add
// WHAT: u8 250 += 10 wraps to 4
// EXPECT: T21=4
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 250;
    x += 10;
    let v: i64 = x;
    R("T21", v);
    return 0;
}
