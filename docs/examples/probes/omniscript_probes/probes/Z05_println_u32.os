// PROBE: Z05_println_u32
// WHAT: Console.println(u32 4000000000) overload choice
// EXPECT: TEXT 4000000000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = 4000000000;
    Console.println(x);
    return 0;
}
