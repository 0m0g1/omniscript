// PROBE: S11_u8_field
// WHAT: u8 struct field 200 widened
// EXPECT: S11=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct P11 { x: u8; }

function main() => int {
    let p = P11 { x: 200 };
    let v: i64 = p.x;
    R("S11", v);
    return 0;
}
