// PROBE: C05_const_field_assign
// WHAT: assign to a `const` struct field
// EXPECT: C05=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S05 { const x: int = 1; }

function main() => int {
    let s: S05;
    s.x = 2;
    let v: i64 = s.x;
    R("C05", v);
    return 0;
}
