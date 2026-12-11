// PROBE: T17_field_u8
// WHAT: struct literal P { x: 300 } with u8 field
// EXPECT: T17=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct P17 { x: u8; }

function main() => int {
    let p = P17 { x: 300 };
    let v: i64 = p.x;
    R("T17", v);
    return 0;
}
