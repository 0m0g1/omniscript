// PROBE: W04_u8_compound
// WHAT: i64 1000 += u8 200
// EXPECT: W04=1200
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
    let v: i64 = 1000;
    v += x;
    R("W04", v);
    return 0;
}
