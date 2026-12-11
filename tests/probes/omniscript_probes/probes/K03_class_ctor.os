// PROBE: K03_class_ctor
// WHAT: class ctor sets a public field
// EXPECT: K03=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class C03 { public n: int = 0; constructor(v: int) { this.n = v; } }

function main() => int {
    let c = C03(5);
    let v: i64 = c.n;
    R("K03", v);
    return 0;
}
