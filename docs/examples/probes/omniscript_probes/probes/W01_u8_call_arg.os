// PROBE: W01_u8_call_arg
// WHAT: u8 200 passed to an i64 parameter
// EXPECT: W01=200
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
    R("W01", x);
    return 0;
}
