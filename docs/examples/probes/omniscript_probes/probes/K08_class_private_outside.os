// PROBE: K08_class_private_outside
// WHAT: explicit `private` field read from outside (enforced?)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class P08 { private x: int = 1; public get() => int { return this.x; } }

function main() => int {
    let p: P08;
    let v: i64 = p.x;
    R("K08", v);
    return 0;
}
