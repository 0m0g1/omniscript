// PROBE: Y04_class_new_only
// WHAT: `new` on a class, no member access, then delete
// EXPECT: Y04=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C04 { public n: int = 7; }
function main() => int {
    let c: C04* = new C04();
    delete c;
    R("Y04", 1);
    return 0;
}
