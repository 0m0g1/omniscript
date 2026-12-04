// PROBE: C06_inheritance
// WHAT: class D : B inherits field and method
// EXPECT: C06a=7,C06b=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B06 { public n: int = 7; public get() => int { return this.n; } }
class D06 : B06 { }

function main() => int {
    let d: D06;
    let a: i64 = d.n;
    let c: i64 = d.get();
    R("C06a", a);
    R("C06b", c);
    return 0;
}
