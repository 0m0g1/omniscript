// PROBE: Y05_class_new_field
// WHAT: `new` on a class, then read a public field
// EXPECT: Y05=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C05 { public n: int = 7; }
function main() => int {
    let c: C05* = new C05();
    let v: i64 = c.n;
    delete c;
    R("Y05", v);
    return 0;
}
