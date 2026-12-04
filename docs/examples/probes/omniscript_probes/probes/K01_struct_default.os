// PROBE: K01_struct_default
// WHAT: struct field default on default construction
// EXPECT: K01=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S01 { n: int = 7; }

function main() => int {
    let s: S01;
    let v: i64 = s.n;
    R("K01", v);
    return 0;
}
