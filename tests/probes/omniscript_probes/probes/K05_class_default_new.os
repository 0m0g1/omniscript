// PROBE: K05_class_default_new
// WHAT: class field default via `new`
// EXPECT: K05=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class C05 { public n: int = 7; public get() => int { return this.n; } }

function main() => int {
    let c: C05* = new C05();
    let v: i64 = c.get();
    delete c;
    R("K05", v);
    return 0;
}
