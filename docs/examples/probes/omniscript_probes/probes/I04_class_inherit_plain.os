// PROBE: I04_class_inherit_plain
// WHAT: class D : B inherits a field (no modifiers)
// EXPECT: I04=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B04 { n: int = 7; }
class D04 : B04 { }

function main() => int {
    let d: D04;
    let v: i64 = d.n;
    R("I04", v);
    return 0;
}
