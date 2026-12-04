// PROBE: I05_class_inherit_public_base
// WHAT: class D : public B inherits a field
// EXPECT: I05=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B05 { public n: int = 7; }
class D05 : public B05 { }

function main() => int {
    let d: D05;
    let v: i64 = d.n;
    R("I05", v);
    return 0;
}
