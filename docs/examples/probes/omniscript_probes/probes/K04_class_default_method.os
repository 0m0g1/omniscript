// PROBE: K04_class_default_method
// WHAT: class field default read inside a method
// EXPECT: K04=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class C04 { public n: int = 7; public get() => int { return this.n; } }

function main() => int {
    let c: C04;
    let v: i64 = c.get();
    R("K04", v);
    return 0;
}
