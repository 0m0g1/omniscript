// PROBE: K18_class_literal
// WHAT: class literal `C { n: 1 }`
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class C18 { public n: int = 7; public m: int = 9; }

function main() => int {
    let c = C18 { n: 1 };
    let v: i64 = c.n;
    R("K18", v);
    return 0;
}
