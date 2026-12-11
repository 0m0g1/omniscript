// PROBE: I09_field_public_struct
// WHAT: `public` before a field in a struct
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S09 { public n: int = 1; }

function main() => int {
    let s: S09;
    let v: i64 = s.n;
    R("I09", v);
    return 0;
}
