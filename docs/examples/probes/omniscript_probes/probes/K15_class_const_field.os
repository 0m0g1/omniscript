// PROBE: K15_class_const_field
// WHAT: `public const` field read
// EXPECT: K15=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class C15 { public const n: int = 5; }

function main() => int {
    let c: C15;
    let v: i64 = c.n;
    R("K15", v);
    return 0;
}
