// PROBE: I06_inherit_method
// WHAT: struct D : Base inherits a method
// EXPECT: I06=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct Base06 { get() => int { return 7; } }
struct D06 : Base06 { }

function main() => int {
    let d: D06;
    let v: i64 = d.get();
    R("I06", v);
    return 0;
}
