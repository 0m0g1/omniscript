// PROBE: C04_private_field
// WHAT: private field read from outside (guide: enforcement unknown, assume none)
// EXPECT: C04=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S04 { private x: int = 1; }

function main() => int {
    let s: S04;
    let v: i64 = s.x;
    R("C04", v);
    return 0;
}
