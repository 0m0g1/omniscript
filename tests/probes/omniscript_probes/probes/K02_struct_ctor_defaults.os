// PROBE: K02_struct_ctor_defaults
// WHAT: struct with ctor: default kept, ctor sets m
// EXPECT: K02a=7,K02b=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S02 { n: int = 7; m: int = 0; constructor(v: int) { this.m = v; } }

function main() => int {
    let s = S02(5);
    let a: i64 = s.n;
    let c: i64 = s.m;
    R("K02a", a);
    R("K02b", c);
    return 0;
}
