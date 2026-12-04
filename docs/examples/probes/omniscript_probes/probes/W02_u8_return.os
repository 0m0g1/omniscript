// PROBE: W02_u8_return
// WHAT: u8 param returned as i64
// EXPECT: W02=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function w02(a: u8) => i64 { return a; }

function main() => int {
    let v: i64 = w02(200);
    R("W02", v);
    return 0;
}
