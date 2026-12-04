// PROBE: K12_class_virtual_dispatch
// WHAT: virtual call through a base pointer
// EXPECT: K12=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class V12 { public virtual f() => int { return 1; } }
class W12 : V12 { public override f() => int { return 2; } }

function main() => int {
    let w: W12;
    let p: V12* = &w;
    let v: i64 = p.f();
    R("K12", v);
    return 0;
}
