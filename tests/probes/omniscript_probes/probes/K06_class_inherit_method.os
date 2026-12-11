// PROBE: K06_class_inherit_method
// WHAT: derived class calls an inherited method
// EXPECT: K06=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B06 { public get() => int { return 7; } }
class D06 : B06 { }

function main() => int {
    let d: D06;
    let v: i64 = d.get();
    R("K06", v);
    return 0;
}
