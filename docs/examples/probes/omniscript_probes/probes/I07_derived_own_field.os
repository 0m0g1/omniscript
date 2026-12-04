// PROBE: I07_derived_own_field
// WHAT: control: derived struct's own field
// EXPECT: I07=3
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct Base07 { n: int = 7; }
struct D07 : Base07 { m: int = 3; }

function main() => int {
    let d: D07;
    let v: i64 = d.m;
    R("I07", v);
    return 0;
}
