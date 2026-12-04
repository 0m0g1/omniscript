// PROBE: K17_struct_literal_defaults
// WHAT: struct literal keeps unset field defaults
// EXPECT: K17a=1,K17b=9
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S17 { n: int = 7; m: int = 9; }

function main() => int {
    let s = S17 { n: 1 };
    let a: i64 = s.n;
    let c: i64 = s.m;
    R("K17a", a);
    R("K17b", c);
    return 0;
}
