// PROBE: K07_class_derived_own
// WHAT: derived class's own field and method
// EXPECT: K07=3
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B07 { public a: int = 1; }
class D07 : B07 { public m: int = 3; public gm() => int { return this.m; } }

function main() => int {
    let d: D07;
    let v: i64 = d.gm();
    R("K07", v);
    return 0;
}
