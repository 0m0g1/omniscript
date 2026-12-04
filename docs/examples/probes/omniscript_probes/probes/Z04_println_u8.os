// PROBE: Z04_println_u8
// WHAT: Console.println(u8 200) overload choice
// EXPECT: TEXT 200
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
    Console.println(x);
    return 0;
}
