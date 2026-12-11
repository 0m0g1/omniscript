// PROBE: I03_struct_inherit
// WHAT: struct D : Base inherits a field
// EXPECT: I03=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct Base03 { n: int = 7; }
struct D03 : Base03 { }

function main() => int {
    let d: D03;
    let v: i64 = d.n;
    R("I03", v);
    return 0;
}
